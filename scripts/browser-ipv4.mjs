// Run from the package root after scripts/prepare-rtc.sh and --browser.
// Offer and answer travel over private pipes only. Never log raw SDP.
import { execFileSync, spawn } from 'node:child_process'
import { createSocket } from 'node:dgram'
import { once } from 'node:events'
import { createRequire } from 'node:module'
import { networkInterfaces } from 'node:os'
import { resolve } from 'node:path'
import { createInterface } from 'node:readline'
import { createHmac, randomUUID } from 'node:crypto'
import { crc32 } from 'node:zlib'

const tools = resolve('.blood/rtc-tools')
process.env.PLAYWRIGHT_BROWSERS_PATH = resolve(tools, 'browsers')
const { chromium } = createRequire(import.meta.url)(resolve(tools, 'node_modules/playwright'))
const exe = resolve('.blood/probe')
execFileSync('blood', ['build', 'bloodrtc.probe.main', '-o', exe], { stdio: 'pipe' })

function frame(color) {
  return execFileSync(resolve(tools, 'ffmpeg'), [
    '-v', 'error', '-f', 'lavfi', '-i', 'color=c=' + color + ':s=320x240:r=30',
    '-frames:v', '1', '-c:v', 'libx264', '-profile:v', 'baseline', '-level', '3.1',
    '-preset', 'ultrafast', '-tune', 'zerolatency', '-f', 'h264', '-'
  ]).toString('hex')
}

const a = frame('red'), b = frame('blue')
function check(ok, reason) {
  if (!ok) throw new Error(reason)
}

async function offer(page, app, large) {
  return page.evaluate(async ({app, large}) => {
    const pc = new RTCPeerConnection({iceServers: []})
    const video = document.createElement('video')
    video.muted = true
    video.autoplay = true
    document.body.append(video)
    const canvas = document.createElement('canvas')
    const ctx = canvas.getContext('2d', {willReadFrequently: true})
    const observed = { pixels: [], opens: 0, messages: 0, reply: false }
    window.rtc = {pc, observed}
    function sample() {
      requestAnimationFrame(sample)
      if (video.readyState < 2 || !video.videoWidth) return
      ctx.drawImage(video, 0, 0, 1, 1)
      const [r, g, b] = ctx.getImageData(0, 0, 1, 1).data
      const color = r > 200 && g < 50 && b < 50 ? 'A' : b > 200 && r < 50 && g < 50 ? 'B' : null
      if (color && observed.pixels.at(-1) !== color) observed.pixels.push(color)
    }
    requestAnimationFrame(sample)
    pc.ontrack = event => { video.srcObject = new MediaStream([event.track]) }
    const t = pc.addTransceiver('video', {direction: 'recvonly'})
    const codec = RTCRtpReceiver.getCapabilities('video').codecs.find(c =>
      c.mimeType === 'video/H264' && c.sdpFmtpLine.includes('packetization-mode=1') &&
      c.sdpFmtpLine.includes('profile-level-id=42e01f'))
    if (!codec) throw new Error('H.264 baseline unavailable')
    t.setCodecPreferences([codec])
    if (app) {
      const input = pc.createDataChannel('input')
      const expected = large ? ['pong:' + large, 'pong:17'] : ['pong:17']
      input.onopen = () => {
        observed.opens++
        if (large) {
          input.send('0123456789abcdef'.repeat(large / 16))
          setTimeout(() => input.send('ping:17'), 250)
        } else input.send('ping:17')
      }
      input.onmessage = e => {
        observed.reply = (!observed.messages || observed.reply) && e.data === expected[observed.messages]
        observed.messages++
      }
      window.rtc.input = input
    }
    const desc = await pc.createOffer()
    const pt = desc.sdp.match(/a=rtpmap:(\d+) H264\/90000/i)[1]
    desc.sdp = desc.sdp.replace(/^(m=video \d+ UDP\/TLS\/RTP\/SAVPF )\d+/m, '$196')
      .replace(new RegExp('^(a=(?:rtpmap|rtcp-fb|fmtp):)' + pt + ' ', 'gm'), '$196 ')
    await pc.setLocalDescription(desc)
    return desc.sdp
  }, {app, large})
}

async function rebind(port, child) {
  const socket = createSocket('udp4')
  try {
    socket.bind({port, address: '0.0.0.0', exclusive: true})
    await once(socket, 'listening')
    check(socket.address().port === port && child.exitCode === null, 'port released only on process exit')
  } finally {
    socket.close()
  }
}

// Use the live transaction ID and the browser's short term ICE credential.
function forbidden(success, password) {
  const packet = Buffer.alloc(60)
  success.copy(packet, 0, 0, 20)
  packet.writeUInt16BE(0x0111, 0)
  packet.writeUInt16BE(32, 2) // length through MESSAGE-INTEGRITY
  packet.writeUInt32BE(0x00090004, 20)
  packet.writeUInt32BE(0x00000403, 24)
  packet.writeUInt32BE(0x00080014, 28)
  createHmac('sha1', password).update(packet.subarray(0, 28)).digest().copy(packet, 32)
  packet.writeUInt16BE(40, 2)
  packet.writeUInt32BE(0x80280004, 52)
  packet.writeUInt32BE((crc32(packet.subarray(0, 52)) ^ 0x5354554e) >>> 0, 56)
  return packet
}

// AC-2. Forward DTLS and inbound checks throughout. Delay initial consent,
// then optionally withhold renewals or replace one with a signed 403.
async function observeConsent(senderPort, mode, password) {
  const mismatch = mode === 'mismatch'
  const socket = createSocket('udp4')
  const ip = '127.0.0.1'
  socket.bind(0, ip)
  await once(socket, 'listening')
  let receiver, withheld = 0, handshake = false, consent = false, early = 0, media = 0
  let grantedAt, stoppedAt, renewals = 0, late = 0, revoked = false
  socket.on('message', (datagram, source) => {
    if (source.port !== senderPort) {
      receiver ??= source.port
      if (receiver !== source.port) return
      if (datagram.length >= 20 && datagram.readUInt16BE() === 0x0101) {
        if (!mismatch && withheld < 3) {
          withheld++
          return
        }
        if (consent && (mode === 'expire' || mode === 'revoke')) {
          renewals++
          if (mode === 'revoke' && !revoked) {
            revoked = true
            socket.send(forbidden(datagram, password), senderPort, ip)
          }
          return
        }
        consent = true
        grantedAt = performance.now()
      }
      socket.send(datagram, senderPort, ip)
      return
    }
    const rtp = datagram[0] >= 128 && datagram[0] <= 191
    if (rtp) media++
    let application = rtp
    // A single datagram can hold multiple DTLS 1.2 records.
    for (let at = 0; at + 13 <= datagram.length && datagram[at] >= 20 && datagram[at] <= 63;) {
      if (datagram[at] === 22) handshake = true
      if (datagram[at] === 23) application = true
      at += 13 + datagram.readUInt16BE(at + 11)
    }
    if (application && (!consent || mismatch)) early++
    if (application && (revoked || (mode === 'expire' && performance.now() - grantedAt >= 30000))) late++
    if (receiver) socket.send(datagram, receiver, ip)
  })
  return {
    port: socket.address().port,
    stopped() { stoppedAt = performance.now() },
    close: () => socket.close(),
    verify() {
      check(handshake && early === 0, 'application output before consent and identity')
      check(mismatch ? media === 0 : withheld === 3 && consent && media > 0, 'consent probe incomplete')
      if (mode === 'expire') {
        const elapsed = stoppedAt - grantedAt
        check(renewals > 0 && elapsed >= 29999 && elapsed < 32000, 'wrong consent lifetime ' + elapsed)
      }
      if (mode === 'revoke') check(revoked && renewals === 1, '403 did not terminate the active path')
      check(late === 0, 'application output after consent loss')
      console.log('wire withheld=' + withheld, 'early=' + early, 'media=' + media, 'renewals=' + renewals, 'late=' + late)
    }
  }
}

async function scenario(browser, network, address, mode, inspect = false) {
  const page = await browser.newPage()
  const app = mode !== 'video'
  const bad = mode === 'mismatch'
  const large = mode === 'partial' ? 245760 : mode === 'limit' ? 262144 : 0
  const consentLoss = mode === 'expire' || mode === 'revoke'
  const label = network + '/' + mode
  let child, wire
  try {
    let sdp = await offer(page, app, large)
    // The browser allows either DTLS role. Narrow the offer sent to Blood
    // to force coverage of the local client role as well as the default server.
    if (mode === 'active') sdp = sdp.replaceAll('a=setup:actpass', 'a=setup:passive')
    if (bad) {
      sdp = sdp.replace(/(a=fingerprint:sha-256 )([A-F\d]{2})/gi,
        (_, prefix, octet) => prefix + (octet === '00' ? '01' : '00'))
    }
    child = spawn(exe, [], {stdio: ['pipe', 'pipe', 'inherit']})
    const done = once(child, 'exit')
    const timeout = setTimeout(() => child.kill(), consentLoss ? 44000 : 18000)
    child.once('exit', () => clearTimeout(timeout))
    child.stdin.write(JSON.stringify({address, offer: sdp, a, b, close_on_connect: mode === 'callback', large, consent_loss: consentLoss}) + '\n')
    const lines = createInterface({input: child.stdout})
    let port, rebound = false
    const events = []
    for await (const line of lines) {
      if (line.startsWith('BOUND ')) port = Number(line.slice(6))
      else if (line.startsWith('SDP ')) {
        const answer = Buffer.from(line.slice(4), 'hex').toString()
        check(port > 0 && answer.includes('m=video ' + port + ' UDP/TLS/RTP/SAVPF 96\r\n') &&
          answer.includes(mode === 'active' ? 'a=setup:active' : 'a=setup:passive') &&
          answer.includes('a=rtpmap:96 H264/90000') && answer.includes('packetization-mode=1') &&
          answer.includes(' ' + address + ' ' + port + ' typ host') &&
          answer.includes('m=application ' + port + ' UDP/DTLS/SCTP') === app, 'incorrect negotiated transport')
        if (app) check(answer.includes('a=max-message-size:262144\r\n'), 'incorrect receive limit')
        if (inspect) wire = await observeConsent(port, mode, sdp.match(/^a=ice-pwd:(\S+)/m)[1])
        const remote = wire ? answer.replaceAll(' ' + port + ' ', ' ' + wire.port + ' ') : answer
        await page.evaluate(sdp => window.rtc.pc.setRemoteDescription({type: 'answer', sdp}), remote)
      } else {
        events.push(line)
        if (line === 'STOPPED') wire.stopped()
        if (line.startsWith('CLOSED ')) {
          await rebind(port, child)
          rebound = true
          child.stdin.end('ok\n')
        }
      }
    }
    const [status] = await done
    const result = await page.evaluate(async () => {
      const {pc, observed} = window.rtc
      const stats = [...(await pc.getStats()).values()]
      const pair = stats.find(x => x.type === 'candidate-pair' && x.nominated)
      const remote = stats.find(x => x.type === 'remote-candidate' && x.id === pair?.remoteCandidateId)
      return {...observed, state: pc.connectionState, remote: remote?.address,
        port: remote?.port, reverse: pair?.requestsReceived > 0, decoded: stats.find(x => x.type === 'inbound-rtp')?.framesDecoded ?? 0}
    })
    const diagnostics = label + ' events=' + events.join(',') + ' pixels=' + result.pixels.join('') +
      ' state=' + result.state + ' decoded=' + result.decoded + ' reverse=' + result.reverse
    wire?.verify()
    check(status === 0 && rebound, 'probe or port failure ' + diagnostics)
    check(events.includes('EARLY Bound Checking'), 'invalid pre-ICE gate ' + diagnostics)
    if (mode === 'callback') {
      check(events.includes('DEFERRED') && events.includes('CLOSED 0 0'), 'callback release failed ' + diagnostics)
      console.log('PASS', diagnostics, 'port-rebound=true')
      return
    }
    check(events.includes('EARLY Securing') && events.includes('STATE Phase.Securing'), 'missing identity gate ' + diagnostics)
    if (bad) {
      check(events.includes('DISCONNECTED DisconnectReason.IdentityMismatch') &&
        !events.includes('CONNECTED') && events.includes('CLOSED 0 0') &&
        !result.decoded && !result.messages && !result.opens, 'wrong fingerprint accepted ' + diagnostics)
    } else {
      check(events.includes('EARLY BeforeOpen') && events.filter(x => x === 'CONNECTED').length === 1 && result.reverse &&
        result.remote === address && result.port === (wire?.port ?? port), 'wrong candidate or consent ' + diagnostics)
      check(result.pixels.join('') === 'AB' && result.decoded >= 2, 'missing frames ' + diagnostics)
      if (consentLoss) {
        const reason = mode === 'expire' ? 'ConsentExpired' : 'ConsentRevoked'
        check(events.includes('STOPPED') && events.filter(x => x.startsWith('DISCONNECTED ')).length === 1 &&
          events.includes('DISCONNECTED DisconnectReason.' + reason), 'wrong termination ' + diagnostics)
      }
      const messages = large ? 2 : Number(app)
      check(events.filter(x => x === 'OPEN').length === Number(app) &&
        events.includes('CLOSED 2 ' + messages) && result.opens === Number(app) &&
        result.messages === messages && result.reply === app, 'data channel mismatch ' + diagnostics)
    }
    console.log('PASS', diagnostics, 'port-rebound=true')
  } finally {
    if (child && child.exitCode === null) child.kill()
    wire?.close()
    await page.close()
  }
}

const lan = Object.entries(networkInterfaces()).flatMap(([name, entries]) =>
  /^(en|eth|wlan)/.test(name) ? entries.filter(x => !x.internal && x.family === 'IPv4') : [])[0]?.address
check(lan, 'A LAN IPv4 interface is required for this test')
const browser = await chromium.launch({channel: 'chromium', headless: true, args: ['--allow-loopback-in-peer-connection']})
try {
  console.log('run_id', randomUUID(), 'Chromium', browser.version())
  for (const mode of ['partial', 'limit']) await scenario(browser, 'loopback', '127.0.0.1', mode)
  for (const [network, address] of [['loopback', '127.0.0.1'], ['LAN', lan]]) {
    for (const mode of ['callback', 'input', 'video', 'mismatch', 'active']) await scenario(browser, network, address, mode)
  }
  await scenario(browser, 'delayed-consent', '127.0.0.1', 'input', true)
  await scenario(browser, 'wire', '127.0.0.1', 'mismatch', true)
  for (const mode of ['revoke', 'expire']) await scenario(browser, 'wire', '127.0.0.1', mode, true)
} finally {
  await browser.close()
}

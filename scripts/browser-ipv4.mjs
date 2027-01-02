// Run from the repository root after scripts/prepare-rtc.sh and --browser.
// Offer and answer travel over private pipes only. Never log raw SDP.
import { execFileSync, spawn } from 'node:child_process'
import { readdirSync } from 'node:fs'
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
const release = process.argv.includes('--release')
const suffix = process.platform === 'win32' ? '.exe' : ''
const host = process.argv.includes('--host')
const exe = resolve('.blood/' + (host ? 'streamlyhost' : 'probe') + (release ? '-release' : '') + suffix)
execFileSync('blood', ['build', ...(release ? ['--release'] : []), host ? 'streamlyhost.main' : 'streamlyrtc.probe.main', '-o', exe], { stdio: 'pipe' })

function frame(color) {
  return execFileSync(resolve(tools, 'ffmpeg' + suffix), [
    '-v', 'error', '-f', 'lavfi', '-i', 'color=c=' + color + ':s=' + (color === 'red' ? '320x240' : '1280x720') + ':r=30',
    '-frames:v', '1', '-c:v', 'libx264', '-profile:v', 'baseline', '-level', '3.1',
    '-threads', '1', '-preset', 'ultrafast', '-tune', 'zerolatency', '-f', 'h264', '-'
  ]).toString('hex')
}

// Red uses in-band Annex B. Blue must decode from STAP-A and FU-A alone.
const a = frame('red')
const blue = Buffer.from(frame('blue'), 'hex').toString('latin1')
  .split(/\x00\x00(?:\x00)?\x01/).slice(1).map(unit => Buffer.from(unit, 'latin1'))
const parameter = type => blue.find(unit => (unit[0] & 31) === type).toString('hex')
const sps = parameter(7), pps = parameter(8)
const idr = blue.filter(unit => (unit[0] & 31) === 5)
check(idr.length === 1 && idr[0].length > 1180, 'expected one fragmented blue IDR')
const size = Buffer.alloc(4)
size.writeUInt32BE(idr[0].length)
const b = Buffer.concat([size, idr[0]]).toString('hex')
function check(ok, reason) {
  if (!ok) throw new Error(reason)
}

// SDP advertised to the sender, expected outbound limit, accepted messages.
const bursts = {
  absent: [null, 65536, 6],
  small: [1024, 1024, 6],
  unlimited: [0, 262144, 7],
  capped: [300000, 262144, 7],
  descriptors: [1024, 1024, 32],
  bytes: [0, 262144, 2]
}

// Repeating a steady 20 ms packet preserves the phase of a 1 kHz sine.
// At 64 kbit/s CBR each Opus packet is exactly 160 bytes. Skip encoder startup.
function tonePacket() {
  const frames = execFileSync(resolve(tools, 'ffmpeg' + suffix), [
    '-v', 'error', '-f', 'lavfi', '-i', 'sine=frequency=1000:sample_rate=48000:duration=0.2',
    '-map', '0:a', '-c:a', 'libopus', '-b:a', '64000', '-vbr', 'off', '-frame_duration', '20', '-f', 'data', '-'
  ])
  check(frames.length >= 960 && frames.length % 160 === 0, 'unexpected Opus packet size')
  return frames.subarray(800, 960).toString('hex')
}

function descriptors(pid) {
  if (process.platform === 'linux') return readdirSync('/proc/' + pid + '/fd').length
  if (process.platform === 'darwin') {
    const rows = execFileSync('lsof', ['-nP', '-a', '-p', String(pid), '-Ff'], {encoding: 'utf8'})
    return rows.split('\n').filter(row => /^f\d+$/.test(row)).length
  }
  if (process.platform === 'win32') {
    return Number(execFileSync('powershell.exe', ['-NoProfile', '-Command', '(Get-Process -Id ' + pid + ').HandleCount']))
  }
  throw new Error('missing handle counter')
}

async function offer(page, app, large, mode, limit, listen) {
  return page.evaluate(async ({app, large, mode, limit, listen}) => {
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
    // Chromium starts WebRTC audio playout when a media element consumes the track.
    const stream = new MediaStream()
    pc.ontrack = event => {
      if (listen || event.track.kind === 'video') stream.addTrack(event.track)
      if (event.track.kind === 'video') video.srcObject = stream
      if (listen && event.track.kind === 'audio') {
        const context = new AudioContext({sampleRate: 48000})
        const source = context.createMediaStreamSource(stream)
        const analyser = context.createAnalyser()
        const mute = context.createGain()
        mute.gain.value = 0
        source.connect(analyser).connect(mute).connect(context.destination)
        context.resume()
        const bins = new Float32Array(analyser.frequencyBinCount)
        observed.toneSamples = 0
        const timer = setInterval(() => {
          analyser.getFloatFrequencyData(bins)
          const peak = Math.max(...bins)
          const hz = bins.indexOf(peak) * context.sampleRate / analyser.fftSize
          if (peak > (observed.peak ?? -200)) Object.assign(observed, {peak, hz})
          observed.audioState = context.state
          if (peak > -50 && Math.abs(hz - 1000) < 25) observed.toneSamples++
        }, 40)
        window.rtc.audio = {context, source, analyser, timer}
      }
    }
    const bundle = mode === 'bundle' || mode === 'activeBundle'
    const multi = bundle || mode === 'extra'
    if (multi) pc.addTransceiver('audio', {direction: 'recvonly'})
    const t = pc.addTransceiver('video', {direction: mode === 'inactive' ? 'sendonly' : 'recvonly'})
    const codec = RTCRtpReceiver.getCapabilities('video').codecs.find(c =>
      c.mimeType === 'video/H264' && c.sdpFmtpLine.includes('packetization-mode=1') &&
      c.sdpFmtpLine.includes('profile-level-id=42e01f'))
    if (!codec) throw new Error('H.264 baseline unavailable')
    t.setCodecPreferences([codec])
    if (mode === 'extra') pc.addTransceiver('video', {direction: 'recvonly'}).setCodecPreferences([codec])
    if (mode === 'channels' || mode === 'activeChannels') {
      // Advance on observed delivery, so a slow DTLS handshake cannot reorder OPENs.
      observed.replies = []
      window.rtc.open = (label, id) => {
        const mouse = label === 'mouse'
        const channel = pc.createDataChannel(label, mouse ? {ordered: false, maxRetransmits: 0} : {id})
        if (label === 'input') {
          window.rtc.selected = channel
          channel.onclose = () => window.rtc.chat.send('after-reset')
        }
        if (label === 'chat') window.rtc.chat = channel
        channel.onopen = () => {
          observed.opens++
          channel.send(mouse ? 'move' : 'ping:17')
        }
        channel.onmessage = event => {
          observed.replies.push(label + '/' + event.data)
          if (observed.replies.length === 1) window.rtc.open('input')
          if (observed.replies.length === 2) window.rtc.open('chat')
          if (observed.replies.length === 3) window.rtc.selected.close()
        }
      }
      window.rtc.open('mouse')
    } else if (limit) {
      const input = pc.createDataChannel('input')
      input.binaryType = 'arraybuffer'
      input.onopen = () => {
        observed.opens++
        input.send('start')
      }
      const full = new Uint8Array(limit).fill(93)
      const expected = mode === 'descriptors' ? Array(32).fill('') :
        mode === 'bytes' ? [full, full.slice().fill(42, 0, 1)] :
          ['é', Uint8Array.of(0, 255, 0), '', new Uint8Array(), full]
      if (mode !== 'descriptors' && mode !== 'bytes') {
        if (limit >= 81920) expected.push(Uint8Array.from({length: 81920}, (_, i) => i % 251))
        expected.push('end')
      }
      input.onmessage = ({data}) => {
        const want = expected[observed.messages]
        const bytes = data instanceof ArrayBuffer && new Uint8Array(data)
        const matches = typeof want === 'string' ? data === want :
          bytes && want && bytes.length === want.length && bytes.every((b, i) => b === want[i])
        observed.reply = (!observed.messages || observed.reply) && matches
        observed.messages++
        if (matches) input.send(data)
      }
    } else if (app) {
      const input = pc.createDataChannel(mode === 'wrongChannel' ? 'control' : 'input')
      const expected = mode.startsWith('migrate') ? ['pong:17', 'pong:17'] : large ? ['pong:' + large, 'pong:17'] : ['pong:17']
      input.onopen = () => {
        observed.opens++
        if (mode.startsWith('migrate')) return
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
    const parts = desc.sdp.split(/(?=^m=)/m)
    // AC-1, AC-2. Media order is audio, video, then SCTP or another video.
    // The first negotiated video owns the transport in both cases.
    if (multi) {
      parts[0] = parts[0].replace('a=group:BUNDLE 0 1 2', 'a=group:BUNDLE 1 0 2')
      parts[1] = parts[1].replace('m=audio 9 ', 'm=audio 0 ')
      if (bundle) parts[1] = parts[1].replace('a=mid:0', 'a=mid:0\r\na=bundle-only')
    }
    for (const [i, part] of parts.entries()) {
      if (!part.startsWith('m=video ')) continue
      const pt = part.match(/a=rtpmap:(\d+) H264\/90000/i)[1]
      const target = multi ? (i === 2 ? 112 : 116) : 96
      parts[i] = part.replace(/^(m=video \d+ UDP\/TLS\/RTP\/SAVPF )\d+/m, (_, prefix) => prefix + target)
        .replace(new RegExp('^(a=(?:rtpmap|rtcp-fb|fmtp):)' + pt + ' ', 'gm'), (_, prefix) => prefix + target + ' ')
      if (bundle) {
        parts[i] = parts[i].replace(/^a=extmap:\d+ (.*playout-delay)\r$/m, 'a=extmap:9 $1\r')
      } else if (mode === 'extra' && i === 3) {
        parts[i] = parts[i].replace(/^a=extmap:(\d+) (.*playout-delay|.*transport-wide-cc.*)\r\n/gm, '')
          .replace('a=mid:2', 'a=mid:2\r\na=extmap:9 http://www.webrtc.org/experiments/rtp-hdrext/playout-delay')
      }
    }
    desc.sdp = parts.join('')
    await pc.setLocalDescription(desc)
    return desc.sdp
  }, {app, large, mode, limit, listen})
}

// AC-3. Read only the clear RTP header on the way to Chromium.
function checkFirstPacket(packet, video) {
  check(packet && (packet[1] & 127) === 112 && packet.readUInt32BE(4) === 90000, 'wrong first PT or timestamp')
  check((packet[0] & 0x1f) === 16 && packet.readUInt16BE(12) === 0xbede, 'missing one-byte RTP extensions')
  const end = 16 + 4 * packet.readUInt16BE(14)
  check(end <= packet.length, 'truncated RTP header')
  const entries = new Map()
  for (let at = 16; at < end;) {
    const tag = packet[at++]
    if (tag === 0) continue
    const id = tag >> 4, size = (tag & 15) + 1
    check(id > 0 && id < 15 && at + size <= end && !entries.has(id), 'invalid extension')
    entries.set(id, size)
    at += size
  }
  const idFor = name => Number(video.split('\r\n').find(line =>
    line.startsWith('a=extmap:') && line.includes(name))?.match(/extmap:(\d+)/)[1])
  const delay = idFor('playout-delay'), twcc = idFor('transport-wide-cc')
  check(entries.size === 2 && entries.get(delay) === 3 && entries.get(twcc) === 2, 'extension mismatch')
  console.log('first RTP PT=112 playout-delay=' + delay, 'TWCC=' + twcc)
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

async function loopbackSocket() {
  const socket = createSocket('udp4')
  socket.bind(0, '127.0.0.1')
  await once(socket, 'listening')
  return socket
}

// 0005 AC-1. Split the plaintext first ClientHello into two DTLS 1.2
// records. Keep message_seq and the complete message length unchanged.
function reversedHello(packet) {
  const size = packet.readUIntBE(14, 3)
  check(size > 1 && size + 25 === packet.length && packet.readUIntBE(19, 3) === 0 &&
    packet.readUIntBE(22, 3) === size, 'expected one complete ClientHello')
  function fragment(start, end, sequence) {
    const record = Buffer.concat([packet.subarray(0, 25), packet.subarray(25 + start, 25 + end)])
    record.writeUIntBE(sequence, 5, 6)
    record.writeUInt16BE(12 + end - start, 11)
    record.writeUIntBE(start, 19, 3)
    record.writeUIntBE(end - start, 22, 3)
    return record
  }
  const seq = packet.readUIntBE(5, 6)
  const mid = Math.floor(size / 2)
  // Reserve a separate record number inside the receive window, away
  // from the client's next records. Repeat one fragment before completion.
  const tail = fragment(mid, size, seq + 32)
  return [tail, tail, fragment(0, mid, seq)]
}

// 0004 AC-1..4. A socket advertised in the offer can answer the first
// outbound check, or act as a second candidate while the browser is active.
async function observeConsent(senderPort, mode, password, side) {
  const mismatch = mode === 'mismatch' || mode === 'activeMismatch'
  const hello = []
  let split = false, serverHellos = 0, dropped = 0, dataRecords = 0
  const ip = '127.0.0.1'
  const socket = mode === 'outgoing' ? side : await loopbackSocket()
  let firstPacket, receiver, withheld = 0, handshake = false, consent = false, early = 0, media = 0
  let grantedAt, stoppedAt, renewals = 0, late = 0, revoked = false
  let selected = false, connected = false, heldRequests = 0, rejected = 0, replayed = false
  if (mode === 'candidate403') {
    side.on('message', (request, source) => {
      if (!connected || source.port !== senderPort || request.readUInt16BE() !== 1) return
      rejected++
      side.send(forbidden(request, password), senderPort, ip)
    })
  }
  socket.on('message', (datagram, source) => {
    if (source.port !== senderPort) {
      receiver ??= source.port
      if (receiver !== source.port) return
      if (mode === 'fragments' && datagram[0] === 22 && datagram.readUInt16BE(3) === 0 && datagram[13] === 1) {
        // Chromium can fragment ClientHello itself. Hold all records and deliver
        // the last one twice before the others, including on retransmission.
        const size = datagram.readUIntBE(14, 3)
        const offset = datagram.readUIntBE(19, 3)
        const length = datagram.readUIntBE(22, 3)
        if (offset === 0) hello.length = 0
        hello.push(datagram)
        if (offset + length < size) return
        const records = hello.length === 1 ? reversedHello(datagram) : [datagram, ...hello.reverse()]
        for (const fragment of records) socket.send(fragment, senderPort, ip)
        split = true
        return
      }
      if (mode === 'outgoing' && !selected && datagram.readUInt16BE() === 1) {
        heldRequests++
        return
      }
      if (datagram.length >= 20 && datagram.readUInt16BE() === 0x0101) {
        if (!mismatch && withheld < 3) {
          withheld++
          if (mode === 'replay') {
            // Right ID but wrong source, then right source but wrong integrity.
            side.send(datagram, senderPort, ip)
            socket.send(forbidden(datagram, password + '!'), senderPort, ip)
          }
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
        if (mode === 'replay' && !replayed) {
          replayed = true
          socket.send(datagram, senderPort, ip)
          socket.send(forbidden(datagram, password), senderPort, ip)
          // Also forward the same success again below.
        }
      }
      socket.send(datagram, senderPort, ip)
      return
    }
    if (mode === 'lostFlight' && datagram[0] === 22 && datagram.readUInt16BE(3) === 0) {
      if (datagram[13] === 2) serverHellos++
      if (serverHellos === 1) {
        dropped++
        return
      }
    }
    const rtp = datagram[0] >= 128 && datagram[0] <= 191
    if (rtp) {
      firstPacket ??= datagram
      media++
    }
    let application = rtp
    // A single datagram can hold multiple DTLS 1.2 records.
    for (let at = 0; at + 13 <= datagram.length && datagram[at] >= 20 && datagram[at] <= 63;) {
      if (datagram[at] === 22) handshake = true
      if (datagram[at] === 23) {
        application = true
        dataRecords++
      }
      at += 13 + datagram.readUInt16BE(at + 11)
    }
    if (application && (!consent || mismatch)) early++
    if (application && (revoked || (mode === 'expire' && performance.now() - grantedAt >= 30000))) late++
    if (receiver) socket.send(datagram, receiver, ip)
  })
  return {
    port: socket.address().port,
    selected() { selected = true },
    connected() { connected = true },
    stopped() { stoppedAt = performance.now() },
    close() { if (socket !== side) socket.close() },
    verify(video) {
      check(handshake && early === 0, 'application output before consent and identity')
      check(mismatch ? media === 0 : withheld === 3 && consent && (mode === 'inactive' ? media === 0 : media > 0),
        'consent probe incomplete')
      if (['bundle', 'activeBundle', 'extra'].includes(mode)) checkFirstPacket(firstPacket, video)
      if (mode === 'expire') {
        const elapsed = stoppedAt - grantedAt
        check(renewals > 0 && elapsed >= 29999 && elapsed < 32000, 'wrong consent lifetime ' + elapsed)
      }
      if (mode === 'revoke') check(revoked && renewals === 1, '403 did not terminate the active path')
      if (mode === 'fragments') check(split && dataRecords > 0, 'missing fragmented hello or DTLS data')
      if (mode === 'lostFlight') check(dropped > 0 && serverHellos >= 2 && dataRecords > 0, 'missing DTLS recovery')
      if (mode === 'outgoing') check(heldRequests > 0 && selected, 'no outbound selection')
      if (mode === 'candidate403') check(rejected === 1, 'candidate was never checked or not retired')
      if (mode === 'replay') check(replayed, 'missing replay after successful transaction')
      check(late === 0, 'application output after consent loss')
      console.log('wire withheld=' + withheld, 'early=' + early, 'media=' + media, 'renewals=' + renewals, 'late=' + late,
        'split=' + split, 'dropped=' + dropped, 'serverHellos=' + serverHellos, 'dtlsData=' + dataRecords)
    }
  }
}

// Keep Chromium on one socket while the sender sees two real UDP paths.
// Forward the browser's authenticated nomination and route each reverse
// check response back through the socket that received the request.
async function migrationRelay(port, page, from6) {
  const front = await loopbackSocket()
  const v4 = await loopbackSocket()
  const v6 = createSocket('udp6')
  v6.bind(0, '::1')
  await once(v6, 'listening')
  const [old, next] = from6 ? [v6, v4] : [v4, v6]
  const send = (path, data) => path.send(data, port, path.address().address)
  const tx = data => data.subarray(8, 20).toString('hex')
  const checks = new Map()
  const queued = []
  let peer, nomination, held, active = old, started = false, sent = false
  let oldOnly = false, released = false, timer
  let last, ssrc, before = 0, after = 0, pendingReply = false
  front.on('message', (data, source) => {
    peer ??= source.port
    if (source.port !== peer) return
    if (data.readUInt16BE() === 1) {
      for (let i = 20; i + 4 <= data.length; i += 4 + ((data.readUInt16BE(i + 2) + 3) & ~3)) {
        if (data.readUInt16BE(i) === 0x25) nomination = data
      }
    }
    if (data.readUInt16BE() === 0x101 && checks.get(tx(data)) === next && active === old) {
      if (!held) {
        held = data
        page.evaluate(() => window.rtc.input.send('ping:17'))
      }
      return
    }
    // Deliver fresh encrypted channel data only over the retired path
    // first. The same records must still be accepted on the current path.
    if (oldOnly && data[0] === 23) {
      send(old, data)
      queued.push(data)
      if (!timer) timer = setTimeout(() => {
        oldOnly = false
        released = true
        for (const record of queued) send(next, record)
      }, 150)
      return
    }
    send(active, data)
  })
  for (const path of [old, next]) path.on('message', (data, source) => {
    if (source.port !== port) return
    if (data.readUInt16BE() === 1) checks.set(tx(data), path)
    if (data.readUInt16BE() === 0x101 && path === next) return
    if (data[0] === 23 && held && active === old) {
      check(path === old, 'channel moved without reverse consent')
      pendingReply = true
    }
    if (data[0] >= 128 && data[0] < 192 && (data[1] & 127) === 96) {
      const seq = data.readUInt16BE(2)
      ssrc ??= data.readUInt32BE(8)
      check(ssrc === data.readUInt32BE(8) && (last === undefined || seq === ((last + 1) & 65535)),
        'RTP stream changed or duplicated')
      last = seq
      if (data.readUInt32BE(4) === 90000) {
        check(path === old, 'early migration')
        before++
      } else {
        check(active === next && path === next, 'media delivered to retired path')
        after++
        if (!sent) {
          sent = true
          oldOnly = true
          page.evaluate(() => window.rtc.input.send('ping:17'))
        }
      }
    }
    front.send(data, peer, '127.0.0.1')
  })
  return {
    port: front.address().port,
    selected() {}, connected() {},
    open() {
      check(nomination && !started, 'missing initial nomination')
      started = true
      send(next, nomination)
    },
    release() {
      check(held && pendingReply, 'no reply on original path while waiting')
      active = next
      send(next, held)
    },
    secondInput() { check(released, 'message accepted on retired path') },
    verify() {
      check(released && queued.length > 0, 'missing protected message on retired path')
      check(before && after && pendingReply, 'incomplete migration')
      console.log('RTP packets before', before, 'after', after, 'continuous sequence')
    },
    close() { clearTimeout(timer); for (const s of [front, old, next]) s.close() }
  }
}

function canonical(ip) {
  return ip?.includes(':') ? new URL('http://[' + ip + ']').hostname.slice(1, -1) : ip
}

async function scenario(browser, network, address, mode, inspect = false, alternate, batch, again = false) {
  const page = await browser.newPage()
  const bundle = mode === 'bundle' || mode === 'activeBundle'
  const multi = bundle || mode === 'extra'
  const app = mode !== 'video' && mode !== 'extra'
  const pt = multi ? 112 : 96
  const bad = mode === 'mismatch' || mode === 'activeMismatch'
  const channels = mode === 'channels' || mode === 'activeChannels'
  const client = mode === 'activeChannels' || mode === 'active' || mode === 'activeMismatch' || mode === 'activeBundle'
  const large = mode === 'partial' ? 245760 : mode === 'limit' ? 262144 : 0
  const close_at = ['target', 'callback', 'message'].includes(mode) ? mode : ''
  const consentLoss = mode === 'expire' || mode === 'revoke'
  const label = network + '/' + mode
  let child, wire, side, selectedVideo
  try {
    const [advertised, message_limit, count] = bursts[mode] ?? []
    const capacity = mode === 'descriptors' || mode === 'bytes'
    let sdp = await offer(page, app, large, mode, message_limit, Boolean(batch && bundle))
    if (message_limit) {
      check(/^a=max-message-size:\d+\r$/m.test(sdp), 'missing size in Chromium SDP')
      sdp = sdp.replace(/^a=max-message-size:\d+\r\n/m,
        advertised === null ? '' : 'a=max-message-size:' + advertised + '\r\n')
    }
    if (['outgoing', 'candidate403', 'replay'].includes(mode)) side = await loopbackSocket()
    if (mode === 'outgoing' || mode === 'candidate403') {
      const candidate = 'a=candidate:1 1 udp 2122260223 127.0.0.1 ' + side.address().port + ' typ host'
      sdp = sdp.replace('a=mid:0\r\n', 'a=mid:0\r\n' + candidate + '\r\n')
      check(sdp.includes(candidate), 'missing candidate in offer')
    }
    // The browser allows either DTLS role. Narrow the offer sent to Blood
    // to force coverage of the local client role as well as the default server.
    if (client) sdp = sdp.replaceAll('a=setup:actpass', 'a=setup:passive')
    if (bad) {
      sdp = sdp.replace(/(a=fingerprint:sha-256 )([A-F\d]{2})/gi,
        (_, prefix, octet) => prefix + (octet === '00' ? '01' : '00'))
    }
    child = batch?.child ?? spawn(exe, host ? ['--browser'] : [], {stdio: ['pipe', 'pipe', 'inherit']})
    const done = batch?.done ?? once(child, 'exit')
    const timeout = setTimeout(() => child.kill(), consentLoss ? 44000 : 18000)
    child.once('exit', () => clearTimeout(timeout))
    child.stdin.write(JSON.stringify(host ? {address, offer: sdp, a, b, sps, pps} : {address: alternate ? [address, alternate].join(',') : address, offer: sdp, a, b, sps, pps, close_at, large, channels, message_limit, capacity, consent_loss: consentLoss, retry: multi,
      platform: Boolean(batch), again, min_bps: batch ? 4000000 : 0, max_bps: batch ? 4000000 : 0, tone: batch && bundle ? batch.tone : ''}) + '\n')
    const lines = batch?.lines ?? createInterface({input: child.stdout})[Symbol.asyncIterator]()
    let port, rebound = false
    const events = []
    while (true) {
      const {value: line, done: ended} = await lines.next()
      if (ended) break
      if (batch && line === 'BASELINE') {
        const count = descriptors(child.pid)
        batch.baseline ??= count
        check(count > 0 && count === batch.baseline, 'descriptor drift before create')
        child.stdin.write('start\n')
        continue
      }
      if (batch && line === 'RELEASED') {
        const count = descriptors(child.pid)
        check(count === batch.baseline, 'descriptor leak ' + batch.baseline + ' to ' + count)
        events.push('handles=' + batch.baseline + '/' + count)
        batch.released++
        child.stdin.write('next\n')
        break
      }
      if (line.startsWith('BOUND ')) port = Number(line.slice(6))
      else if (line.startsWith('SDP ')) {
        const answer = Buffer.from(line.slice(4), 'hex').toString()
        check(port > 0 && answer.includes('m=video ' + port + ' UDP/TLS/RTP/SAVPF ' + pt + '\r\n') &&
          answer.includes(client ? 'a=setup:active' : 'a=setup:passive') &&
          answer.includes('a=rtpmap:' + pt + ' H264/90000') && answer.includes('packetization-mode=1') &&
          answer.split('\r\n').some(line => line.startsWith('a=candidate:') && canonical(line.split(' ')[4]) === canonical(address) && line.endsWith(' ' + port + ' typ host')) &&
          answer.includes('m=application ' + port + ' UDP/DTLS/SCTP') === app, 'incorrect negotiated transport')
        // 0018 AC-1. Validate both destinations before restricting Chromium
        // to one family, so an IPv4 fallback cannot pass the IPv6 test.
        let selected = answer
        if (alternate) {
          const candidates = answer.split('\r\n').filter(line => line.startsWith('a=candidate:'))
          check(candidates.length === 2 && !answer.includes('ice-options:trickle'), 'expected two host candidates')
          for (const [i, ip] of [address, alternate].entries()) {
            const fields = candidates[i].split(' ')
            check(fields.slice(0, 4).join(' ') === 'a=candidate:' + (i + 1) + ' 1 udp ' + (2122260223 - i * 256) &&
              canonical(fields[4]) === canonical(ip) && fields.slice(5).join(' ') === port + ' typ host', 'wrong dual candidate')
          }
          const connection = answer.match(/^c=IN (IP[46]) (\S+)/m)
          check(connection?.[1] === (address.includes(':') ? 'IP6' : 'IP4') &&
            canonical(connection[2]) === canonical(address), 'incorrect default family')
          selected = answer.replace(candidates[1] + '\r\n', '')
        }
        const [header, ...media] = answer.split(/(?=^m=)/m)
        selectedVideo = media.find(m => m.startsWith('m=video ' + port + ' '))
        if (multi) {
          check(media.length === 3 && media.every((m, i) => m.includes('a=mid:' + i + '\r\n')), 'lost media slots')
          check(header.includes('a=group:BUNDLE ' + (bundle ? '1 0 2' : '1') + '\r\n'), 'wrong group order')
          check(media[0].startsWith('m=audio ' + (bundle ? port : 0) + ' ') &&
            (!bundle || media[0].includes('a=sendonly\r\n')), 'wrong audio status')
          check(answer.split('a=candidate:').length === 2 && media[1].includes('a=candidate:'), 'candidate owner')
          if (!bundle) check(media[2].startsWith('m=video 0 UDP/TLS/RTP/SAVPF 116\r\n'), 'extra video accepted')
          for (const line of selectedVideo.split('\r\n').filter(l => l.startsWith('a=extmap:'))) {
            check(sdp.split('m=video ')[1].includes(line.replace('/sendonly ', ' ') + '\r\n'), 'unoffered extension')
          }
        }
        if (mode === 'inactive') check(selectedVideo.includes('a=inactive\r\n'), 'video still active')
        if (app) check(answer.includes('a=max-message-size:262144\r\n'), 'incorrect receive limit')
        if (mode.startsWith('migrate')) wire = await migrationRelay(port, page, mode === 'migrate6to4')
        if (inspect) wire = await observeConsent(port, mode, sdp.match(/^a=ice-pwd:(\S+)/m)[1], side)
        const remote = wire ? answer.replaceAll(' ' + port + ' ', ' ' + wire.port + ' ') : selected
        await page.evaluate(sdp => window.rtc.pc.setRemoteDescription({type: 'answer', sdp}), remote)
      } else {
        events.push(line)
        if (mode.startsWith('migrate') && line === 'OPEN') {
          await page.waitForFunction(() => window.rtc.input.readyState === 'open', null, {timeout: 3000})
          wire.open()
        }
        if (mode.startsWith('migrate') && line === 'INPUT 1') {
          await page.waitForFunction(() => window.rtc.observed.messages === 1, null, {timeout: 3000})
          wire.release()
        }
        if (mode.startsWith('migrate') && line === 'INPUT 2') wire.secondInput()
        if (channels && line === 'INPUT 1') await page.evaluate(() => window.rtc.open('control'))
        if (channels && line === 'INPUT 5') await page.evaluate(() => window.rtc.open('again', window.rtc.selected.id))
        if (line === 'STATE Phase.Securing') wire?.selected()
        if (line === 'CONNECTED') wire?.connected()
        if (line === 'STOPPED') wire.stopped()
        if (line.startsWith('CLOSED ')) {
          await rebind(port, child)
          rebound = true
          if (batch) child.stdin.write('ok\n')
          else child.stdin.end('ok\n')
        }
      }
    }
    const succeeded = again ? child.exitCode === null : (await done)[0] === 0
    clearTimeout(timeout)
    const result = await page.evaluate(async () => {
      const {pc, observed} = window.rtc
      const stats = [...(await pc.getStats()).values()]
      const pair = stats.find(x => x.type === 'candidate-pair' && x.nominated)
      const remote = stats.find(x => x.type === 'remote-candidate' && x.id === pair?.remoteCandidateId)
      const directions = pc.getTransceivers().map(t => t.currentDirection)
      return {...observed, directions, state: pc.connectionState, remote: remote?.address,
        audio: stats.find(x => x.type === 'inbound-rtp' && x.kind === 'audio')?.packetsReceived ?? 0,
        reports: stats.filter(x => x.type === 'remote-outbound-rtp' && x.reportsSent > 0).map(x => x.kind),
        port: remote?.port, reverse: pair?.requestsReceived > 0, decoded: stats.find(x => x.type === 'inbound-rtp' && x.kind === 'video')?.framesDecoded ?? 0}
    })
    const diagnostics = label + ' events=' + events.join(',') + ' pixels=' + result.pixels.join('') +
      ' state=' + result.state + ' decoded=' + result.decoded + ' reverse=' + result.reverse +
      ' audio=' + result.audio + ' reports=' + result.reports.join('/')
    wire?.verify(selectedVideo)
    if (mode === 'outgoing') check(events.includes('ICE nominated=false confirmed=true'), 'wrong first response state ' + diagnostics)
    if (mode === 'candidate403' || mode === 'replay') {
      check(events.some(line => line.startsWith('ICE nominated=') && line.endsWith('confirmed=false')),
        'initial check granted consent ' + diagnostics)
    }
    if (multi) check(events.includes('RETRIED'), 'missing retry after invalid offer')
    if (bundle) {
      if (batch) {
        check(result.toneSamples >= 5 && events.includes('RATE 4000000 900000 OPUS 50'), 'missing tone or active rate change ' + [result.peak, result.hz, result.audioState, result.toneSamples] + diagnostics)
        console.log('tone=1000Hz peakHz=' + result.hz + ' samples=' + result.toneSamples)
      }
      check(result.directions.join(',') === 'recvonly,recvonly' && result.audio >= 2, 'missing Opus ' + diagnostics)
      check(result.reports.includes('audio') && result.reports.includes('video'), 'missing sender reports ' + diagnostics)
    }
    if (mode === 'wrongChannel') {
      check(child.exitCode === 1 && rebound && events.includes('CLOSED rejected-channel') &&
        result.messages === 0, 'unexpected channel accepted ' + diagnostics)
      console.log('PASS', label, 'control rejected, no reply, port-rebound=true')
      return
    }
    check(succeeded && rebound, 'probe or port failure ' + diagnostics)
    if (host) {
      check(result.reverse && canonical(result.remote) === canonical(address) && result.port === port &&
        result.pixels.join('') === 'AB' && result.decoded >= 2 && result.opens === 1 &&
        result.messages === 1 && result.reply && events.includes('CLOSED 2 1'), 'Host failed ' + diagnostics)
      console.log('PASS', diagnostics, 'pong:17 port-rebound=true')
      return
    }
    check(events.includes('EARLY Bound Checking'), 'invalid pre-ICE gate ' + diagnostics)
    if (close_at) {
      if (mode === 'message') check(result.opens === 1 && !result.messages, 'unexpected reply ' + diagnostics)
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
        canonical(result.remote) === canonical(address) && result.port === (wire?.port ?? port), 'wrong candidate or consent ' + diagnostics)
      if (mode === 'inactive') {
        check(events.includes('DISABLED') && !result.decoded && !result.pixels.length &&
          result.directions[0] === 'inactive', 'disabled video sent ' + diagnostics)
      } else check(result.pixels.join('') === 'AB' && result.decoded >= 2, 'missing frames ' + diagnostics)
      if (consentLoss) {
        const reason = mode === 'expire' ? 'ConsentExpired' : 'ConsentRevoked'
        check(events.includes('STOPPED') && events.filter(x => x.startsWith('DISCONNECTED ')).length === 1 &&
          events.includes('DISCONNECTED DisconnectReason.' + reason), 'wrong termination ' + diagnostics)
      }
      if (channels) {
        check(events.filter(x => x.startsWith('CHANNEL ')).join(',') ===
          'CHANNEL mouse,CHANNEL control,CHANNEL input,CHANNEL chat,CHANNEL again' &&
          events.includes('CLOSED 2 6') && result.opens === 5 &&
          result.replies.join(',') === 'control/pong:17,input/pong:17,input/pong:17,again/pong:17',
          'incorrect reply selection ' + diagnostics + ' replies=' + result.replies)
        console.log('PASS', diagnostics, 'replies=' + result.replies)
        return
      }
      if (message_limit) {
        check(result.opens === 1 && result.reply && result.messages === count &&
          events.includes('CLOSED 2 ' + (count + 1)), 'burst mismatch ' + diagnostics)
        console.log('PASS', diagnostics, 'echoed=' + count, 'limit=' + message_limit)
        return
      }
      const messages = large || mode.startsWith('migrate') ? 2 : Number(app)
      check(events.filter(x => x === 'OPEN').length === Number(app) &&
        events.includes('CLOSED ' + (mode === 'inactive' ? 0 : 2) + ' ' + messages) && result.opens === Number(app) &&
        result.messages === messages && result.reply === app, 'data channel mismatch ' + diagnostics)
    }
    console.log('PASS', diagnostics, 'port-rebound=true')
  } finally {
    if (!batch && child && child.exitCode === null) child.kill()
    wire?.close()
    side?.close()
    await page.close()
  }
}

const lan = Object.entries(networkInterfaces()).flatMap(([name, entries]) =>
  /^(en|eth|wlan)/.test(name) ? entries.filter(x => !x.internal && x.family === 'IPv4') : [])[0]?.address
const messagesOnly = process.argv.includes('--messages')
check(host || messagesOnly || process.argv.includes('--platform') || process.argv.includes('--migration') || lan, 'A LAN IPv4 interface is required for this test')
const args = ['--allow-loopback-in-peer-connection']
if (process.argv.includes('--platform')) args.push('--autoplay-policy=no-user-gesture-required')
const browser = await chromium.launch({channel: 'chromium', headless: true, args})
async function runScenarios() {
  const runId = randomUUID()
  console.log('run_id', runId, 'Chromium', browser.version())
  if (host) {
    await scenario(browser, 'host', '127.0.0.1', 'input')
    return scenario(browser, 'host', '127.0.0.1', 'wrongChannel')
  }
  if (process.argv.includes('--platform')) {
    const tone = tonePacket()
    const child = spawn(exe, [], {stdio: ['pipe', 'pipe', 'inherit']})
    const batch = {child, tone, released: 0, done: once(child, 'exit'), lines: createInterface({input: child.stdout})[Symbol.asyncIterator]()}
    try {
      const modes = ['bundle', 'activeBundle', 'callback', 'bundle', 'mismatch', 'activeBundle']
      for (const [i, mode] of modes.entries()) {
        await scenario(browser, 'loopback', '127.0.0.1', mode, false, undefined, batch, i + 1 < modes.length)
      }
      check(batch.released === modes.length, 'missing release')
      const {platformRun} = await import('./platform-evidence.mjs')
      console.log(JSON.stringify(platformRun(runId, browser.version(), release, batch.released, batch.baseline)))
    } finally {
      if (child.exitCode === null) child.kill()
    }
    return
  }
  if (process.argv.includes('--migration')) {
    for (const mode of ['migrate4to6', 'migrate6to4']) await scenario(browser, 'loopback', '127.0.0.1', mode)
    return
  }
  if (process.argv.includes('--dual')) {
    const lan6 = Object.entries(networkInterfaces()).flatMap(([name, entries]) =>
      /^(en|eth|wlan)/.test(name) && entries.some(entry => entry.address === lan)
        ? entries.filter(entry => entry.family === 'IPv6' && !entry.internal && !entry.scopeid) : [])[0]?.address
    for (const [name, v4, v6] of [['loopback', '127.0.0.1', '::1'], ['LAN', lan, lan6]]) {
      check(v6, 'IPv6 LAN address unavailable')
      await scenario(browser, name + '/IPv4', v4, 'input', false, v6)
      await scenario(browser, name + '/IPv6', v6, 'input', false, v4)
    }
    return
  }
  for (const mode of Object.keys(bursts)) await scenario(browser, 'loopback', '127.0.0.1', mode)
  if (messagesOnly) return
  for (const mode of ['channels', 'activeChannels']) await scenario(browser, 'loopback', '127.0.0.1', mode)
  // 0005 AC-1..3. Require decoded pixels, exactly one activation, and the SCTP echo.
  for (const mode of ['fragments', 'lostFlight', 'activeMismatch', 'activeBundle']) await scenario(browser, 'wire', '127.0.0.1', mode, true)
  for (const mode of ['outgoing', 'candidate403', 'replay']) await scenario(browser, 'wire', '127.0.0.1', mode, true)
  for (const mode of ['bundle', 'extra', 'inactive']) await scenario(browser, 'wire', '127.0.0.1', mode, true)
  for (const mode of ['partial', 'limit']) await scenario(browser, 'loopback', '127.0.0.1', mode)
  for (const [network, address] of [['loopback', '127.0.0.1'], ['LAN', lan]]) {
    for (const mode of ['target', 'callback', 'message', 'input', 'video', 'mismatch', 'active']) await scenario(browser, network, address, mode)
  }
  await scenario(browser, 'delayed-consent', '127.0.0.1', 'input', true)
  await scenario(browser, 'wire', '127.0.0.1', 'mismatch', true)
  for (const mode of ['revoke', 'expire']) await scenario(browser, 'wire', '127.0.0.1', mode, true)
}
try {
  await runScenarios()
} finally {
  await browser.close()
}

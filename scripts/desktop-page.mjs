// Served only on an ephemeral loopback origin. Do not log browser errors or SDP.
const status = document.querySelector('output')
const start = document.querySelector('button')
const video = document.querySelector('video')
const sleep = ms => new Promise(resolve => setTimeout(resolve, ms))
async function until(test, label, timeout = 8000) {
  const begin = performance.now()
  while (!await test()) {
    if (performance.now() - begin > timeout) throw new Error(label)
    await sleep(30)
  }
}
async function post(action, data) {
  const response = await fetch(action, {method: 'POST', headers: {'Content-Type': 'application/json'}, body: JSON.stringify(data)})
  if (!response.ok) throw new Error('sender')
  return response.json()
}
const canvas = document.createElement('canvas')
canvas.width = 320
canvas.height = 240
const pixels = canvas.getContext('2d', {willReadFrequently:true})
function number() {
  if (video.readyState < 2 || !video.videoWidth) return 0
  pixels.drawImage(video, 0, 0)
  let value = 0
  for (let i = 0; i < 3; i++) if (pixels.getImageData(25 + i * 50, 25, 1, 1).data[0] > 200) value |= 1 << i
  return value
}

let currentPhase = 1
async function trial(context, profile, h264Only = false) {
  currentPhase = 1
  const {id} = await post('start', {})
  const pc = new RTCPeerConnection({bundlePolicy:'max-bundle', iceServers:[]})
  const receiver = pc.addTransceiver('video', {direction:'recvonly'})
  if (h264Only) {
    const codecs = RTCRtpReceiver.getCapabilities('video').codecs
    const baseline = codecs.filter(c => c.mimeType.toLowerCase() === 'video/h264')
    if (!baseline.length) throw new Error('codec')
    receiver.setCodecPreferences(baseline)
  }
  const initialAudio = pc.addTransceiver('audio', {direction:'recvonly'})
  const channel = pc.createDataChannel('input')
  channel.binaryType = 'arraybuffer'
  const replies = []
  channel.onmessage = e => replies.push(e.data)
  const analyser = context.createAnalyser()
  analyser.smoothingTimeConstant = 0
  const gain = context.createGain()
  gain.gain.value = 0.025
  analyser.connect(gain).connect(context.destination)
  let source
  const stream = new MediaStream()
  pc.ontrack = ({track}) => {
    stream.addTrack(track)
    video.srcObject = stream
    if (track.kind === 'audio') {
      source?.disconnect()
      source = context.createMediaStreamSource(new MediaStream([track]))
      source.connect(analyser)
    }
  }
  const bins = new Float32Array(analyser.frequencyBinCount)
  const phases = []
  try {
    for (const phase of [1,2,3]) {
      currentPhase = phase
      status.textContent = 'Profile ' + profile + ', phase ' + phase
      // Keep video and SCTP alive. Retire the old receiver before attaching
      // a fresh Opus track so Web Audio cannot sample the retired source.
      if (phase === 2) {
        initialAudio.stop()
        stream.removeTrack(initialAudio.receiver.track)
      }
      if (phase === 3) pc.addTransceiver('audio', {direction:'recvonly'})
      await pc.setLocalDescription(await pc.createOffer())
      await until(() => pc.iceGatheringState === 'complete', 'gather')
      if (phase > 1) channel.send('next')
      const {sdp} = await post('offer', {offer:pc.localDescription.sdp, profile, phase, id})
      await pc.setRemoteDescription({type:'answer', sdp})
      await until(() => channel.readyState === 'open', 'channel')
      channel.send('ping-' + id + '-' + phase)
      channel.send(Uint8Array.of(0,255,0))
      channel.send('')
      channel.send(new Uint8Array())
      await until(() => replies.length >= 4, 'reply')
      if (replies.length !== 4) throw new Error('content')
      const [pong, bytes, empty, zero] = replies.splice(0)
      if (pong !== 'pong-' + id + '-' + phase || !(bytes instanceof ArrayBuffer) ||
          String(new Uint8Array(bytes)) !== '0,255,0' || empty !== '' ||
          !(zero instanceof ArrayBuffer) || zero.byteLength !== 0) throw new Error('content')
      const pictures = new Set()
      await until(() => {
        const n = number()
        if (n === phase * 2 || n === phase * 2 - 1) pictures.add(n)
        return pictures.size === 2
      }, 'pictures')
      // Some receivers restart counters during negotiation. Compare two
      // samples of the same inbound report within the current phase.
      const stats = async () => [...(await pc.getStats()).values()].find(s =>
        s.type === 'inbound-rtp' && (s.kind ?? s.mediaType) === 'video')
      const before = await stats()
      let samples = 0, frequency
      await until(() => {
        analyser.getFloatFrequencyData(bins)
        const peak = Math.max(...bins)
        frequency = Math.round(bins.indexOf(peak) * context.sampleRate / analyser.fftSize)
        const valid = phase === 2 ? peak < -65 : peak > -55 && Math.abs(frequency - 1000) < 30
        samples = valid && context.state === 'running' ? samples + 1 : 0
        return samples >= 5
      }, 'tone')
      let after
      await until(async () => {
        after = await stats()
        return before && after && before.id === after.id && before.ssrc === after.ssrc &&
          after.framesDecoded > before.framesDecoded
      }, 'decode')
      const decoded = [before.framesDecoded,after.framesDecoded]
      phases.push({pictures:[...pictures], decoded, toneHz:phase === 2 ? 0 : frequency, replies:4})
    }
    channel.send('next')
    await post('close', {})
    const begin = performance.now()
    channel.close()
    pc.close()
    await until(() => channel.readyState === 'closed' && pc.connectionState === 'closed', 'close', 5000)
    await post('result', {phases, channel:channel.readyState, connection:pc.connectionState, elapsed:Math.ceil(performance.now()-begin)})
  } finally {
    pc.close()
    source?.disconnect()
    analyser.disconnect()
    gain.disconnect()
    video.srcObject = null
  }
}

start.onclick = async () => {
  start.disabled = true
  let context
  try {
    try {
      context = new AudioContext()
      await Promise.race([context.resume(),sleep(8000)])
      if (context.state !== 'running') throw new Error('playback')
    } catch (error) {
      if (error.name === 'NotAllowedError') throw new Error('playback')
      throw error
    }
    for (const profile of [0,1,2]) await trial(context, profile)
    await trial(context, 2, true)
    status.textContent = 'Finished'
  } catch (error) {
    const allowed = ['gather','channel','reply','content','pictures','tone','close','sender','codec','decode','playback']
    const stage = allowed.includes(error.message) ? error.message : error.name
    status.textContent += ' failed at ' + stage
    await post('failure', {stage,phase:currentPhase})
  } finally {
    await context?.close()
  }
}

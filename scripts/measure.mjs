// From the package root, after prepare-rtc.sh and prepare-rtc.sh --browser.
// Compare two trusted local commits with the same test probe and dependencies.
import assert from 'node:assert/strict'
import {spawn, execFileSync} from 'node:child_process'
import {createSocket} from 'node:dgram'
import {once} from 'node:events'
import {createInterface} from 'node:readline'
import {copyFileSync, mkdtempSync, rmSync, cpSync} from 'node:fs'
import {tmpdir,release} from 'node:os'
import {resolve} from 'node:path'
import {randomUUID, createHash} from 'node:crypto'
import {setTimeout as sleep} from 'node:timers/promises'
import {transportEnvironment} from './platform-evidence.mjs'
import {summarize, compare} from './measure-metrics.mjs'

const command = (name,...args) => execFileSync(name,args,{encoding:'utf8'}).trim()
const now = () => performance.now()
const tools = resolve('.blood/rtc-tools')
process.env.PLAYWRIGHT_BROWSERS_PATH = resolve(tools,'browsers')
const {chromium} = await import('../.blood/rtc-tools/node_modules/playwright/index.mjs')
const sources = process.argv.slice(2).map(ref => command('git','rev-parse','--verify','--end-of-options',ref+'^{commit}'))
assert(process.platform === 'darwin' && sources.length === 2 && sources[0] !== sources[1])
function build(dir,sha) {
  const tree = mkdtempSync(dir+'/src')
  const archive = execFileSync('git',['archive',sha,'*.blood','native'])
  execFileSync('tar',['-xf','-','-C',tree],{input:archive})
  for (const path of ['.rtc-deps/lib','.rtc-deps/include']) cpSync(path,tree+'/'+path,{recursive:true})
  copyFileSync('measure.blood',tree+'/measure.blood')
  execFileSync('blood',['build','--release','bloodrtc.measure.main','-o',dir+'/'+sha],{cwd:tree})
}
const encode = (...args) => execFileSync(tools+'/ffmpeg',['-v','error','-f','lavfi','-i',...args,'-'])
const picture = encode('testsrc2=s=1280x720:r=25','-frames:v','1','-threads','1','-c:v','libx264',
  '-profile:v','baseline','-level','3.1','-crf','26','-f','h264').toString('hex')
const tone = encode('sine=frequency=1000:sample_rate=48000:duration=0.2','-map','0:a','-c:a','libopus',
  '-b:a','64000','-vbr','off','-frame_duration','20','-f','data').subarray(800,960).toString('hex')
const mac = {kernel:release(),os:'macOS '+command('sw_vers','-productVersion'),arch:process.arch,cpu:command('sysctl','-n','machdep.cpu.brand_string')}
const load = {video:'1280x720 H264 baseline all IDR',fps:25,encodedBps:picture.length*4*25,mtu:1200,
  opus:'20 ms 64 kbps',ping:'uint32 every 1000 ms, browser to Blood echo',sessions:1,
  media:createHash('sha256').update(picture+tone).digest('hex')}
function sample(pid) {
  const [time,rss] = command('ps','-p',String(pid),'-o','time=,rss=').split(/\s+/)
  const cpuMs = time.split(':').reduce((a,b)=>a*60+Number(b),0)*1000
  assert(Number.isFinite(cpuMs) && Number(rss)>0)
  return {at:now(),cpuMs,mib:Number(rss)/1024}
}

async function receiver() {
  const pc = new RTCPeerConnection({iceServers:[]})
  const video = document.createElement('video')
  video.autoplay = video.muted = true
  document.body.append(video)
  const stream = new MediaStream()
  video.srcObject = stream
  pc.ontrack = e => stream.addTrack(e.track)
  pc.addTransceiver('video',{direction:'recvonly'})
  pc.addTransceiver('audio',{direction:'recvonly'})
  const channel = pc.createDataChannel('input')
  channel.binaryType = 'arraybuffer'
  const frames = [], pings = [], replies = []
  function display(at,meta) {
    if (Number.isFinite(meta.rtpTimestamp)) frames.push({at,id:meta.rtpTimestamp})
    video.requestVideoFrameCallback(display)
  }
  video.requestVideoFrameCallback(display)
  channel.onmessage = e => replies.push({id:new Uint32Array(e.data)[0],at:performance.now()})
  let timer
  window.measure = {pc,channel,frames,pings,replies,
    start() {
      function ping() {
        const id = pings.length
        const bytes = new Uint32Array([id])
        const at = performance.now()
        try { channel.send(bytes); pings.push({id,at,accepted:true}) }
        catch { pings.push({id,at,accepted:false}) }
      }
      ping()
      timer = setInterval(ping,1000)
    },
    stop() { clearInterval(timer) },
    async mark() {
      const at = performance.now()
      const stats = [...(await pc.getStats()).values()].find(s=>s.type==='inbound-rtp' && s.kind==='video')
      return {at,decoded:stats?.framesDecoded,peerLost:stats?.packetsLost}
    }}
  const offer = await pc.createOffer()
  await pc.setLocalDescription(offer)
  return offer.sdp
}

// Serialize outbound datagrams at the configured capacity. Queue debt survives
// phase changes. Nothing crossing this loopback socket is written to the log.
function relay(socket,port,run) {
  let peer, free = 0, seed = run.config.seed, phase
  socket.on('message',(bytes,from)=>{
    const outbound = from.port === port
    if (!outbound) peer = from.port
    if (!peer) return
    const dest = outbound ? peer : port
    const {mbps,loss,delayMs} = phase?.network ?? {delayMs:0}
    const at = now()
    if (outbound) {
      if (phase) phase.datagrams++
      if (loss) {
        seed = (Math.imul(seed,1664525)+1013904223) >>> 0
        if (seed / 2**32 < loss) { phase.injected++; return }
      }
      free = Math.max(free,at)+(mbps ? bytes.length*8/(1000*mbps) : 0)
    }
    const wait = delayMs + (outbound ? free-at : 0)
    const send = () => { if (peer) socket.send(bytes,dest,'127.0.0.1') }
    if (wait >= 1) setTimeout(send,wait)
    else send()
  })
  socket.once('close',()=>{ peer = undefined })
  return next=>{ phase = next }
}

async function trial(browser,exe,run,abort) {
  const page = await browser.newPage()
  const socket = createSocket('udp4')
  const child = spawn(exe,[],{timeout:35000})
  const exit = once(child,'exit').catch(()=>[1])
  child.stdin.on('error',()=>{})
  const lines = createInterface({input:child.stdout})[Symbol.asyncIterator]()
  try {
    socket.bind(0,'127.0.0.1')
    await once(socket,'listening')
    const offer = await page.evaluate(receiver)
    child.stdin.write(JSON.stringify({offer,picture,tone})+'\n')
    const [port,sdp] = (await lines.next()).value.split(' ')
    const switchPhase = relay(socket,Number(port),run)
    const answer = Buffer.from(sdp,'hex').toString().replaceAll('127.0.0.1 '+port+' typ host','127.0.0.1 '+socket.address().port+' typ host')
    assert(answer.includes('127.0.0.1 '+socket.address().port+' typ host'))
    const closed = (async()=>{
      for await (const line of lines) {
        if (line==='CLOSED') return true
        const [at,video,rtx,audio,drops,keys] = line.split(' ').map(Number)
        run.sender.push({at,video,rtx,audio,drops,keys})
      }
      return false
    })()
    await page.evaluate(sdp=>measure.pc.setRemoteDescription({type:'answer',sdp}),answer)
    await page.waitForFunction(()=>measure.frames.length && measure.channel.readyState==='open',null,{timeout:10000})
    // One shared boundary for adjacent phases. Apply the relay change first,
    // then timestamp the marker on the receiver clock used for presentation.
    async function boundary(next) {
      switchPhase(next)
      const local = now(), sender = run.sender.at(-1)
      const peer = await page.evaluate(()=>measure.mark())
      const acknowledged = now()
      const processSample = sample(child.pid)
      run.process.push(processSample)
      return {local,sender,peer,acknowledged,processSample}
    }
    const names = ['warmup','stable','disturbance','recovery']
    for (const [i,name] of names.entries()) {
      const phase = {name,network:run.config.networks[i],injected:0,datagrams:0}
      const previous = run.intervals.at(-1)
      run.intervals.push(phase)
      phase.begin = await boundary(phase)
      if (previous) previous.end = phase.begin
      if (!i) await page.evaluate(()=>measure.start())
      if (abort && i===2) throw new Error('intentional interruption')
      for (let second=1; second<=run.config.seconds[i]; second++) {
        await sleep(1000)
        if (second<run.config.seconds[i]) run.process.push(sample(child.pid))
      }
    }
    run.intervals.at(-1).end = await boundary(null)
    await page.evaluate(()=>measure.stop())
    await sleep(5000)
    run.receiver = await page.evaluate(()=>{
      const {frames,pings,replies,channel} = measure
      channel.send('stop')
      return {frames,pings,replies,until:performance.now()}
    })
    assert(await closed)
    run.afterClose = sample(child.pid)
    child.stdin.end('\n')
    assert.equal((await exit)[0],0)
    run.metrics = summarize(run)
    assert(run.metrics[1].videoBps>0 && run.metrics[1].fps>0 && run.receiver.replies.length)
  } finally {
    if (child.exitCode===null) child.kill()
    await exit
    socket.close()
    await page.close()
  }
}

function abortReason(error) {
  return error.message === 'intentional interruption' ? 'interrupted' : error.name
}

const dir = mkdtempSync(tmpdir()+'/rtc-measure-')
let browser
try {
  for (const sha of sources) build(dir,sha)
  browser = await chromium.launch({channel:'chromium',args:['--allow-loopback-in-peer-connection','--autoplay-policy=no-user-gesture-required']})
  const config = {sender:{...mac,...transportEnvironment(),blood:command('blood','--version'),build:'release'},peer:{...mac,chrome:browser.version()},
    evidence:'browser',method:'IPv4 loopback UDP Node '+process.version+' / ps time,rss Blood PID / rVFC RTP / 0023',
    load,seconds:[1,2,2,2],seed:26,graceMs:5000}
  for (const profile of ['base','loss','capacity']) {
    const networks = [0,1,2,3].map(i=>({
      mbps:profile==='capacity' ? [20,20,4,15][i] : null, reverseMbps:null,
      delayMs:profile==='loss' && i===2 ? 40 : 0,loss:profile==='loss' && i===2 ? 0.03 : 0,
      jitterMs:0,reorder:0
    }))
    const runs = []
    for (let repeat=1; repeat<=3; repeat++) for (const revision of sources) {
      const run = {id:randomUUID(),revision,repeat,config:{...config,profile,networks},session:1,
        started:now(),intervals:[],sender:[],process:[]}
      try {
        await trial(browser,dir+'/'+revision,run,process.env.RTC_MEASURE_ABORT === '1')
        run.status = 'complete'
      } catch (error) {
        run.failure = {phase:run.intervals.at(-1)?.name ?? 'setup',reason:abortReason(error)}
        console.error(profile,repeat,run.failure)
        run.status = 'failed'
        process.exitCode = 1
      }
      run.ended = now()
      console.log(JSON.stringify(run))
      runs.push(run)
      if (process.env.RTC_MEASURE_ABORT === '1') throw new Error('interrupted trial')
    }
    console.log(JSON.stringify(compare(runs)))
  }
} finally {
  await browser?.close()
  rmSync(dir,{recursive:true,force:true})
}

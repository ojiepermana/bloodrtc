// macOS only. Run scripts/prepare-rtc.sh --browser first.
import {execFileSync, spawn} from 'node:child_process'
import {createServer} from 'node:http'
import {createSocket} from 'node:dgram'
import {once} from 'node:events'
import {createInterface} from 'node:readline'
import {readFileSync, mkdtempSync, rmSync} from 'node:fs'
import {networkInterfaces,tmpdir} from 'node:os'
import {resolve} from 'node:path'
import {randomUUID} from 'node:crypto'
import assert from 'node:assert/strict'

import {TrialLog} from './desktop-evidence.mjs'

const cell = process.argv[2]
process.env.PLAYWRIGHT_BROWSERS_PATH = resolve('.blood/rtc-tools/browsers')
const {chromium} = await import('../.blood/rtc-tools/node_modules/playwright/index.mjs')
const apps = {
  M1: resolve(chromium.executablePath(), '../../..'),
  M2: process.env.FIREFOX_APP || '/Applications/Firefox.app',
  M3: '/Applications/Safari.app'
}
const app = apps[cell]
assert(app && process.platform === 'darwin')
const version = execFileSync('plutil', ['-extract','CFBundleShortVersionString','raw', app+'/Contents/Info.plist']).toString().trim()
const address = cell === 'M2' ? Object.entries(networkInterfaces()).flatMap(([device, entries]) =>
  /^en[0-9]+$/.test(device) ? entries.filter(x=>x.family === 'IPv4' && !x.internal) : [])[0]?.address : '127.0.0.1'
assert(address, 'Firefox needs a local IPv4 interface')
const network = cell === 'M2' ? 'IPv4 LAN same host' : 'IPv4 loopback'
const os = 'macOS ' + execFileSync('sw_vers',['-productVersion']).toString().trim()
const blood = execFileSync('blood',['--version']).toString().trim()
const ffmpeg = args => execFileSync('.blood/rtc-tools/ffmpeg', ['-v','error','-f','lavfi','-i',...args,'-'])
const tone = ffmpeg(['sine=frequency=1000:sample_rate=48000:duration=0.2','-map','0:a','-c:a','libopus','-b:a','64000','-vbr','off','-frame_duration','20','-f','data']).subarray(800,960).toString('hex')
function picture(n, profile) {
  let filter = 'color=black:s=320x240:r=10'
  for (let i = 0; i < 3; i++) if (n & (1<<i)) filter += ',drawbox=x='+(10+50*i)+':y=10:w=30:h=30:color=white:t=fill'
  filter += ',drawtext=text='+n+':fontfile=/System/Library/Fonts/Helvetica.ttc:fontsize=90:fontcolor=white:x=120:y=80'
  const options = profile ? ['-c:v','libx265','-pix_fmt',profile === 2 ? 'yuv420p10le':'yuv420p','-x265-params','log-level=error:pools=none:info=0','-f','hevc'] :
    ['-c:v','libx264','-profile:v','baseline','-level','3.1','-f','h264']
  return ffmpeg([filter,'-frames:v','1','-threads','1',...options]).toString('hex')
}
function features(sdp) {
  const sections = sdp.split(/(?=^m=)/m)
  const video = sections.find(m=>m.startsWith('m=video ')) || ''
  const rejected = m => m.startsWith('m=audio 0 ') && !/^a=bundle-only/m.test(m)
  const audio = sections.find(m=>m.startsWith('m=audio ') && !rejected(m)) || ''
  const direction = m => m.match(/^a=(recvonly|sendonly|sendrecv|inactive)/m)?.[1] ?? 'sendrecv'
  const codecs = [...video.matchAll(/^a=rtpmap:(\d+) (H26[45]|rtx)\//gmi)].map(([,pt,name])=>{
    const fmtp = video.split('\r\n').find(l=>l.startsWith('a=fmtp:'+pt+' ')) || ''
    return [name,Number(pt),fmtp.match(/(?:profile-id|profile-level-id|apt)=([0-9a-f]+)/i)?.[1] ?? null]
  })
  return {codecs, direction:direction(video),twcc:/^a=extmap:.*transport-wide-cc/m.test(video),
    feedback:/^a=rtcp-fb:.*transport-cc/m.test(video),playout:/^a=extmap:.*playout-delay/m.test(video),
    opus:audio.match(/a=rtpmap:(\d+) opus\//i)?.[1] ?? null,audio:audio ? direction(audio) : 'inactive',
    stereo:/[ ;]stereo=1/.test(audio), limit:sdp.match(/a=max-message-size:(\d+)/)?.[1] ?? null}
}
const token = '/'+randomUUID()+'/'
let child, lines, port, browser, timer, origin
const log = new TrialLog({cell, version, os, arch:process.arch, blood, network},
  run => console.log(JSON.stringify(run)))
const read = prefix => log.read(lines,prefix)
async function exchange(action, data) {
  const record = log.active
  if (action === 'start') return {id:record.id}
  if (action === 'offer') {
    const {offer, phase, profile, id} = data
    assert(id === record.id && phase === record.negotiation.length + 1 && profile === record.profile)
    record.phase = phase
    record.last = 'offer'
    if (phase === 1) {
      assert(!child)
      child = spawn('.blood/desktop', [], {stdio:['pipe','pipe','inherit']})
      const failed = () => { log.fail('probe pipe'); finish(1) }
      child.once('error',failed)
      child.stdin.once('error',failed)
      lines = createInterface({input:child.stdout})[Symbol.asyncIterator]()
      child.stdin.write(JSON.stringify({offer,profile,id,address})+'\n')
      port = Number(await read('BOUND '))
    } else {
      record.sender.push((await read('STATS ')).split(' ').map(Number))
      child.stdin.write(JSON.stringify(offer)+'\n')
    }
    const sdp = Buffer.from(await read('SDP '),'hex').toString()
    const answer = features(sdp)
    record.negotiation.push({offer:features(offer),answer})
    if (phase === 1) {
      const [codec,,pid] = answer.codecs[0]
      const selected = codec === 'H265' ? Number(pid || 1) : 0
      console.error(cell,version,'requested',profile,'selected',codec,pid)
      record.source = ['H264 baseline','HEVC Main','HEVC Main10'][selected]
      const pictures = [1,2,3,4,5,6].map(n=>picture(n,selected))
      child.stdin.write(JSON.stringify({pictures,tone})+'\n')
    }
    return {sdp}
  }
  if (action === 'close') {
    const begin = performance.now()
    record.sender.push((await read('STATS ')).split(' ').map(Number))
    await read('CLOSED')
    const socket = createSocket('udp4')
    socket.bind(port,'0.0.0.0')
    await once(socket,'listening')
    socket.close()
    const done = once(child,'exit')
    child.stdin.end('ok\n')
    assert.equal((await done)[0],0)
    child = null
    record.last = 'rebound'
    record.rebindMs = Math.ceil(performance.now()-begin)
    return {}
  }
  if (action === 'result') {
    const {phases,channel,connection,elapsed} = data
    log.pass({phases,channel,connection,elapsed})
    if (!log.active) setTimeout(()=>finish(0),300)
    return {}
  }
  if (action === 'failure') {
    const stages = ['gather','channel','reply','content','pictures','tone','close','sender','codec','decode','playback']
    log.fail(stages.includes(data.stage) ? data.stage : 'browser', data.phase)
    setTimeout(()=>finish(1),300)
    return {}
  }
  throw new Error('unknown action')
}
const server = createServer(async (req,res)=>{
  res.setHeader('Cache-Control','no-store')
  res.setHeader('Referrer-Policy','no-referrer')
  res.setHeader('Content-Security-Policy',"default-src 'self'; media-src 'self' blob:; frame-ancestors 'none'")
  if (req.headers.host !== origin.host || !req.url.startsWith(token)) return res.writeHead(404).end()
  const action = req.url.slice(token.length)
  if (req.method === 'GET' && !action) {
    console.error('Opened',cell)
    return res.writeHead(200,{'Content-Type':'text/html'}).end('<title>RTC 0025</title><button>Start RTC test</button> <output></output><br><video muted autoplay playsinline></video><script type=module src="page"></script>')
  }
  if (req.method === 'GET' && action === 'page') return res.writeHead(200,{'Content-Type':'text/javascript'}).end(readFileSync(new URL('desktop-page.mjs',import.meta.url)))
  if (req.method !== 'POST' || req.headers.origin !== origin.origin || req.headers['content-type'] !== 'application/json' ||
      !(Number(req.headers['content-length']) < 1048576)) return res.writeHead(403).end()
  try {
    let body = ''
    req.setEncoding('utf8')
    for await (const chunk of req) body += chunk
    const result = await exchange(action,JSON.parse(body))
    res.writeHead(200,{'Content-Type':'application/json'}).end(JSON.stringify(result))
  } catch (error) {
    log.fail(['offer','close','result'].includes(action) ? action : 'request')
    res.writeHead(500).end()
    finish(1)
  }
})
function finish(code) {
  clearTimeout(timer)
  child?.kill()
  server.close()
  server.closeAllConnections()
  browser?.kill()
  process.exitCode = code
}
server.listen(0,'127.0.0.1')
await once(server,'listening')
origin = new URL('http://127.0.0.1:'+server.address().port)
const url = origin.origin + token
timer = setTimeout(()=>{ log.fail('timeout'); finish(1) },120000)
if (cell === 'M1') {
  const instance = await chromium.launch({headless:false,executablePath:app+'/Contents/MacOS/Google Chrome for Testing'})
  browser = {kill:()=>instance.close()}
  const page = await instance.newPage()
  await page.goto(url)
  await page.click('button')
} else if (cell === 'M2') {
  const dir = process.env.STREAMLY_FIREFOX_PROFILE || mkdtempSync(tmpdir() + '/rtc-browser-')
  browser = spawn(app+'/Contents/MacOS/firefox',['-no-remote','-profile',dir,url],{stdio:'ignore'})
  if (!process.env.STREAMLY_FIREFOX_PROFILE) browser.once('exit',()=>rmSync(dir,{recursive:true,force:true}))
} else execFileSync('open',['-a',app,url])

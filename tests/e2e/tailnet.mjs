import {execFileSync, spawn} from 'node:child_process'
import {once} from 'node:events'
import {createInterface} from 'node:readline'
import {createRequire} from 'node:module'
import {mkdtempSync, rmSync, cpSync, readFileSync, writeFileSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {resolve} from 'node:path'
import assert from 'node:assert/strict'

const tools = resolve('.blood/rtc-tools')
process.env.PLAYWRIGHT_BROWSERS_PATH = resolve(tools, 'browsers')
const native = process.argv.includes('--viewer')
const retina = process.argv.includes('--retina')
const trust = process.argv.includes('--trust')
const direct = native && !process.argv.includes('--link')
const dir = mkdtempSync(resolve(tmpdir(), 'rtc-tail-'))
let browser, child
try {
  for (const name of ['workspace.blood','package.lock','apps','tools','packages/rtc']) {
    cpSync(name,resolve(dir,name),{recursive:true,filter:path => !path.endsWith('.rtc-deps/src')})
  }
  const host = dir+'/apps/desktop/host/'
  const patch = (name,pattern,value) => {
    const path = host+'native/'+name
    const source = readFileSync(path,'utf8')
    assert.match(source,pattern)
    writeFileSync(path,source.replace(pattern,value))
  }
  if (retina && native) throw Error('--retina uses the browser fixture')
  if (trust && !direct) throw Error('--trust requires --viewer and direct IP')
  const port = retina || trust ? '17445' : '7445'
  if (port !== '7445') patch('tailnet.m', /7445/g, port)
  // The synthetic host approves automatically. Restrict it to the test Mac.
  patch('tailnet.m', /if \(!allowed \|\| !configure/, 'if (peer.sin_addr.s_addr != inet_addr(route.ip.UTF8String) || !allowed || !configure')
  patch('remote_input.m',/CGEventPost\(kCGHIDEventTap,event\);/,
    'fprintf(stderr,"event %u key %lld\\n",CGEventGetType(event),CGEventGetIntegerValueField(event,kCGKeyboardEventKeycode));')
  patch('remote.m',/- \(void\)start \{[^]*?(?=- \(void\)encode:)/,readFileSync('tests/e2e/tailnet.m','utf8'))
  patch('remote.m',/    if \(!CGPreflightScreenCaptureAccess[^]*?\n}/,'    return control ? 2 : 1;\n}')
  patch('remote.m',/    if \(!CGPreflightScreenCaptureAccess.*return NULL;/,'')
  // Simulate an active console only in the synthetic host, which has
  // neither screen capture nor system input.
  patch('remote.m', /CFBridgingRelease\(CGSessionCopyCurrentDictionary\(\)\)/,
    '@{(__bridge NSString *)kCGSessionOnConsoleKey:@YES}')
  // No SCStream in this fixture. Regenerate the test pattern at the new size.
  patch('remote.m',/    \[d->stream updateConfiguration:[^]*?    }\];/, '    d->resizing = NO; d->force = YES; [d start];')
  assert.doesNotMatch(readFileSync(host+'native/remote.m','utf8'),/SCShareableContent|CGRequest/)
  assert.doesNotMatch(readFileSync(host+'native/remote_input.m','utf8'),/CGEventPost/)
  cpSync('tests/e2e/tailnet-driver.blood',host+'main.blood')
  execFileSync('blood',['build','rtchost.main','-o',dir+'/fixture'],{cwd:dir})
  if (native) {
    const mac = dir+'/apps/desktop/viewer/mac/'
    // Keep tests independent of real Keychain identities and the running Host.
    const swift = readFileSync(mac+'Session.swift','utf8')
      .replace('link.ip):7445','link.ip):'+port)
      .replace('ViewerIdentity.current','ViewerIdentity.testIdentity')
    writeFileSync(mac+'Session.swift',swift)
    execFileSync('swiftc',[mac+'Session.swift',mac+'ViewerIdentity.swift',mac+'TailRoute.swift','tests/e2e/viewer-webkit.swift','-o',dir+'/probe'])
  }
  else {
    const {chromium} = createRequire(import.meta.url)(resolve(tools, 'node_modules/playwright'))
    browser = await chromium.launch({channel:'chromium'})
  }
  const lan = process.argv.includes('--lan')
  for (const mode of trust ? ['pair','other','resume','revoked','pairControl','resumeControl'] : ['deny','silent','control','observe']) {
    child = spawn('./fixture', [lan ? 'lan' : 'tail',mode,direct ? 'direct' : 'link',retina ? 'retina' : 'main'], {cwd:dir, stdio:['ignore','pipe','pipe']})
    let log = ''
    child.stderr.on('data',data => { log += data })
    const done = once(child, 'exit')
    const {value:link} = await createInterface({input:child.stdout})[Symbol.asyncIterator]().next()
    assert.ok(link, 'No link. Check the network interface and port 7445.')
    if (native) {
      if (direct) {
        assert.match(link,/^\d+\.\d+\.\d+\.\d+$/)
        const origin = 'http://'+link+':'+port
        const response = await fetch(origin+'/offer',{method:'POST', headers:{
          Origin:origin, 'Content-Type':'application/sdp'},body:'v=0\r\n'})
        assert.equal(response.status,403)
      }
      execFileSync(dir+'/probe',[mode,dir+'/test-key'],{input:link+'\n',stdio:['pipe','inherit','inherit'],timeout:20000})
      assert.equal((await done)[0],0,log)
      if (mode === 'control' || mode.endsWith('Control')) {
        assert.match(log,/event 10 key 11[\s\S]*event 22 key 0[\s\S]*event 11 key 11/)
      } else assert.doesNotMatch(log,/event [0-9]/)
      console.log('PASS Viewer', direct ? 'IP' : 'link', lan ? 'LAN' : 'Tailscale', mode)
      continue
    }
    const url = new URL(link)
    const page = await browser.newPage()
    await page.goto(url.origin)
    const post = key => page.evaluate(async key => (await fetch('/offer', {method:'POST',
      headers:{Authorization:'Bearer '+key,'Content-Type':'application/sdp'},body:'v=0\r\n'})).status, key)
    assert.equal(await post('invalid'),403)
    await page.goto('about:blank')
    await page.goto(link).catch(() => { throw Error('Could not load the one-use Tailscale link') })
    await page.click('#connect')
    if (mode === 'deny') {
      await page.getByText('Request declined or unavailable').waitFor({timeout:6000})
      assert.equal((await done)[0],0,log)
      assert.doesNotMatch(log,/event [0-9]/)
      await page.close()
      console.log('PASS', lan ? 'LAN' : 'Tailscale', 'denied session')
      continue
    }
    await page.waitForFunction(() => {
      const video = document.querySelector('video')
      if (video.videoWidth < 600 || video.paused || video.readyState < 2) return false
      const canvas = document.createElement('canvas')
      const ctx = canvas.getContext('2d')
      ctx.drawImage(video,0,0,100,50)
      return ctx.getImageData(25,25,1,1).data[0] > 200 && ctx.getImageData(75,25,1,1).data[2] > 200
    }, null, {timeout:14000})
    await page.getByText(mode === 'control' ? /Control enabled/ : /^View only$/).waitFor({timeout:5000})
    assert.equal(await post(url.hash.slice(1)),403)
    if (retina && mode === 'silent') {
      for (const width of [1152,960]) {
        await page.setViewportSize({width,height:760})
        await page.waitForFunction(() => video.videoWidth === 2*video.clientWidth &&
          video.videoHeight === 2*video.clientHeight, null, {timeout:8000})
      }
      console.log('PASS Virtual Retina 2x resize')
    }
    await page.click('#settings')
    const readSettings = () => page.evaluate(() => [
      ...[...document.querySelectorAll('output')].map(item => item.value),
      document.querySelector('#scroll input:checked').value
    ])
    if (mode === 'silent') {
      await page.getByText('System audio is off on this Mac.').waitFor({timeout:3000})
      assert.ok(await page.isDisabled('#volume'))
      assert.deepEqual(await readSettings(),['75%','30 fps','20 Mbps','0'])
      assert.ok(await page.isDisabled('#playback'))
      await page.click('#stop')
      assert.equal((await done)[0],0,log)
      await page.close()
      console.log('PASS', lan ? 'LAN' : 'Tailscale', 'default settings with audio off')
      continue
    }
    await page.getByText('System audio shared by Host').waitFor({timeout:3500})
    await page.waitForFunction(async () => [...(await pc.getStats()).values()].some(
      s => s.type === 'inbound-rtp' && s.kind === 'audio' && s.packetsReceived > 3 && s.totalAudioEnergy > 0
    ), null, {timeout:5000})
    if (mode === 'control') {
      const synced = () => page.waitForFunction(() => !document.querySelector('#saved').textContent.includes('Saving'),null,{timeout:3000})
      const drag = async (selector,position) => {
        const r = await page.locator(selector).boundingBox()
        await page.mouse.move(r.x+8,r.y+r.height/2)
        await page.mouse.down()
        await page.mouse.move(r.x+8+(r.width-16)*position,r.y+r.height/2,{steps:8})
        await page.mouse.up()
        await synced()
      }
      await drag('#fps',1)
      await drag('#volume',0.37)
      for (const [index,rate] of [5,10,20,30,50,100].entries()) {
        await drag('#bitrate',index/5)
        assert.equal(await page.textContent('#bitrateValue'),rate+' Mbps')
      }
      await page.check('#scroll input[value="1"]')
      await synced()
      assert.deepEqual(await readSettings(),['37%','120 fps','100 Mbps','1'])
    } else {
      assert.ok(await page.isDisabled('#fps'))
      assert.deepEqual(await readSettings(),['37%','120 fps','100 Mbps','1'])
      await page.uncheck('#playback')
      assert.ok(await page.locator('audio').evaluate(a => a.paused))
      await page.locator('#volume').press('Home')
      assert.equal(await page.locator('audio').evaluate(a => a.volume),0)
    }
    await page.click('#done')
    await page.mouse.move(640,360)
    await page.mouse.down()
    await page.mouse.move(690,400)
    await page.waitForTimeout(100)
    await page.mouse.up()
    await page.mouse.wheel(0,20)
    await page.keyboard.press('KeyA')
    await page.keyboard.down('KeyB')
    await page.locator('video').blur()
    await page.waitForTimeout(2300)
    await page.click('#stop')
    assert.equal((await done)[0],0,log)
    if (mode === 'control') {
      assert.match(log,/event 10 key 11[\s\S]*event 11 key 11/)
      for (const type of [1,6,2,22,10,11]) assert.ok(log.includes('event '+type+' key '),log)
    } else assert.doesNotMatch(log,/event [0-9]/)
    await page.close()
    console.log('PASS', lan ? 'LAN' : 'Tailscale', 'IPv4, one-use link, H.264, Opus, settings and', mode)
  }
} finally {
  child?.kill()
  await browser?.close()
  rmSync(dir,{recursive:true,force:true})
}

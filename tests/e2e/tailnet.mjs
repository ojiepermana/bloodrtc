import {execFileSync, spawn} from 'node:child_process'
import {once} from 'node:events'
import {createInterface} from 'node:readline'
import {createRequire} from 'node:module'
import {realpathSync, mkdtempSync, rmSync, cpSync, readFileSync, writeFileSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {resolve} from 'node:path'
import assert from 'node:assert/strict'

const tools = resolve('.blood/rtc-tools')
process.env.PLAYWRIGHT_BROWSERS_PATH = resolve(tools, 'browsers')
const workspace = process.argv.includes('--workspace')
const native = workspace || process.argv.includes('--viewer')
const retina = process.argv.includes('--retina')
const trust = process.argv.includes('--trust')
const direct = native && !process.argv.includes('--link')
const dir = realpathSync(mkdtempSync(resolve(tmpdir(), 'rtc-tail-')))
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
  if (workspace && (!direct || trust)) throw Error('--workspace requires direct IP without --trust')
  if (retina && native) throw Error('--retina uses the browser fixture')
  if (trust && !direct) throw Error('--trust requires --viewer and direct IP')
  const port = retina || native ? '17445' : '7445'
  if (port !== '7445') patch('tailnet.m', /7445/g, port)
  // The synthetic host approves automatically. Restrict it to the test Mac.
  patch('tailnet.m', /if \(!allowed \|\| !configure/, 'if (peer.sin_addr.s_addr != inet_addr(route.ip.UTF8String) || !allowed || !configure')
  patch('remote_input.m',/CGEventPost\(kCGHIDEventTap,event\);/,
    `int64_t code = CGEventGetIntegerValueField(event,kCGKeyboardEventKeycode);
    fprintf(stderr,"event %u key %lld\\n",CGEventGetType(event),code);
    if (CGEventGetType(event) == kCGEventKeyDown) {
        if (CGEventGetFlags(event) & kCGEventFlagMaskCommand) fprintf(stderr,"command %lld\\n",code);
        if (!code) {
            UniChar units[20]; UniCharCount count = 0;
            CGEventKeyboardGetUnicodeString(event,20,&count,units);
            fprintf(stderr,"commit %s\\n",[NSString stringWithCharacters:units length:count].UTF8String);
        }
    }`)
  patch('remote.m',/- \(void\)start \{[^]*?(?=- \(void\)encode:)/,readFileSync('tests/e2e/tailnet.m','utf8'))
  patch('remote.m',/    if \(!CGPreflightScreenCaptureAccess[^]*?\n}/,'    return control ? 2 : 1;\n}')
  patch('remote.m',/    if \(!CGPreflightScreenCaptureAccess.*return NULL;/,'')
  // Supply inter frames as well as the initial IDR for the native decoder.
  if (native) patch('remote.m', /if \(refresh\) d->force = YES;/, 'd->fresh = YES; if (refresh) d->force = YES;')
  // Simulate an active console only in the synthetic host, which has
  // neither screen capture nor system input.
  patch('remote.m', /CFBridgingRelease\(CGSessionCopyCurrentDictionary\(\)\)/,
    '@{(__bridge NSString *)kCGSessionOnConsoleKey:@YES}')
  // No SCStream in this fixture. Regenerate the test pattern at the new size.
  patch('remote.m',/    \[d->stream updateConfiguration:[^]*?    }\];/, '    d->resizing = NO; d->force = YES; [d start];')
  assert.doesNotMatch(readFileSync(host+'native/remote.m','utf8'),/SCShareableContent|CGRequest/)
  assert.doesNotMatch(readFileSync(host+'native/remote_input.m','utf8'),/CGEventPost/)
  // Two private pasteboards. Neither process may touch the user's clipboard.
  const clipPath = dir+'/apps/desktop/clipboard.h'
  const clipName = 'rtc-test-'+dir.split('/').pop()
  const clipSource = readFileSync(clipPath,'utf8')
    .replace('NSPasteboard.generalPasteboard','[NSPasteboard pasteboardWithName:viewer ? @"'+clipName+'" : @"'+clipName+'-host"]')
    .replace('clipChange = board.changeCount; // Suppress echo.',String.raw`clipChange = board.changeCount;
            if (!viewer) {
                fprintf(stderr,"clipboard received\n");
                NSString *copy = [board stringForType:NSPasteboardTypeString];
                [board clearContents];
                [board setString:[@"Host ✓\n" stringByAppendingString:copy] forType:NSPasteboardTypeString];
            }`)
  assert.doesNotMatch(clipSource,/generalPasteboard/)
  writeFileSync(clipPath,clipSource)
  // Replace the AX boundary only. Exercise real Finder parent traversal and
  // URL validation, with no access to the user's windows.
  patch('finder.h', /    CFTypeRef value = NULL;[^]*?\n}/, '    return element[key];\n}')
  patch('finder.h', /    CGRect screen = CGDisplayBounds[^]*?\n}/,
    `    if (fabs(fraction.x-.25) > .001 || fabs(fraction.y-.25) > .001) abort();
    if ([NSFileManager.defaultManager removeItemAtPath:@"${dir}/invalid" error:NULL]) return nil;
    NSURL *folder = [NSURL fileURLWithPath:@"${dir}/Remote" isDirectory:YES];
    id window = @{@"AXRole":@"AXWindow",@"AXDocument":folder.absoluteString};
    id area = @{@"AXRole":@"AXScrollArea",@"AXParent":window};
    if ([NSFileManager.defaultManager removeItemAtPath:@"${dir}/selection" error:NULL]) {
        id row = @{@"AXRole":@"AXRow",@"AXChildren":@[@{@"AXRole":@"AXCell",@"AXChildren":@[
            @{@"AXRole":@"AXStaticText",@"AXValue":@"empty.txt"}]}]};
        id project = @{@"AXURL":[folder URLByAppendingPathComponent:@"Proyek 日本語"]};
        id list = @{@"AXRole":@"AXOutline",@"AXParent":area,@"AXSelectedRows":@[row,project]};
        return @{@"AXRole":@"AXStaticText",@"AXValue":@"Proyek 日本語",@"AXParent":list};
    }
    if ([NSFileManager.defaultManager removeItemAtPath:@"${dir}/icon" error:NULL])
        return @{@"AXRole":@"AXStaticText",@"AXValue":@"Proyek 日本語",@"AXParent":area};
    return area;
}`)
  const dropPath = dir+'/apps/desktop/file_drop.h'
  const drag = readFileSync('tests/e2e/file-drop.m','utf8').replaceAll('FIXTURE_DIR',dir)
  const drop = readFileSync(dropPath,'utf8')
    .replace('[fm URLsForDirectory:NSDownloadsDirectory inDomains:NSUserDomainMask].firstObject',
      '[NSURL fileURLWithPath:@"'+dir+'" isDirectory:YES]')
    .replace('NSEvent.pressedMouseButtons & 1','1')
    .replace('[dropTarget startPromise];', 'fixturePromise();')
    .replace('static uint64_t fileDrop(',drag+'\nstatic uint64_t fileDrop(')
    .replace('if (action == 2 && dropTree)', 'if (action == 2) driveDrop();\n        if (action == 2 && dropTree)')
  assert.doesNotMatch(drop,/NSDownloadsDirectory|\[dropTarget startPromise\]/)
  writeFileSync(dropPath,drop)
  patch('remote.m',/dropZone\(@"BloodRTC Host"/,'dropZone(@"RTC synthetic display"')
  const remote = host+'remote.blood'
  writeFileSync(remote,readFileSync(remote,'utf8').replace('app.clipboard = 2',
    'app.clipboard = 2\n                                app.action = .AllowClipboard')
    .replace('app.drop_status = state', [
      'app.drop_status = state',
      '                if state % 256 == 7 || state % 256 == 10 {',
      '                    let commands = ui.Cmds.new<Action>()',
      '                    app.on(Action.Drop(4), mut commands)',
      '                }'
    ].join('\n'))
    // After the Viewer cancels a clipboard upload, cancel the next download once via the Host UI action.
    .replace('let clip_due = 0u64', 'let clip_due = 0u64\n    let cancelTest = 0u8')
    .replace('app.transfer = status', [
      'app.transfer = status',
      '            if status == 4 && cancelTest == 0 { cancelTest = 1 }',
      '            if cancelTest == 1 && status >= 1010 && status < 1100 {',
      '                cancelTest = 2',
      '                let commands = ui.Cmds.new<Action>()',
      '                app.on(Action.CancelTransfer, mut commands)',
      '            }'
    ].join('\n')))
  cpSync('tests/e2e/tailnet-driver.blood',host+'main.blood')
  execFileSync('blood',['build','rtchost.main','-o',dir+'/fixture'],{cwd:dir})
  if (native) {
    const mac = dir+'/apps/desktop/viewer/mac/'
    // Keep tests independent of real Keychain identities and the running Host.
    const swift = readFileSync(mac+'Session.swift','utf8')
      .replace(':7445/#',':'+port+'/#')
      .replace('link.ip):7445','link.ip):'+port)
      .replace('ViewerIdentity.current',workspace ? 'Optional<ViewerIdentity>.none' : 'ViewerIdentity.testIdentity')
    writeFileSync(mac+'Session.swift',swift)
    const history = mac+'ConnectionHistory.swift'
    writeFileSync(history,readFileSync(history,'utf8').replace('host.ip):7445','host.ip):'+port))
    const adapter = mac+'RemoteDesktop.swift'
    const source = readFileSync(adapter,'utf8')
      .replace('ViewerIdentity.current','Optional<ViewerIdentity>.none')
      .replace('ConnectionHistory()', 'ConnectionHistory(defaults: UserDefaults(suiteName: UUID().uuidString)!)')
      .replace('observer = history', 'Task { await self.exercise() }\n        observer = history')
      .replace('private var dirty', 'var dropState = 0, transfer = 0, profile = "", dimensions = "", changed = 0.0, audio = false, rendered = false, resized = false, wheel = false, positions = [String:CGPoint]()\n    private var dirty')
      .replace('guard let data = desktop.update', 'if let result = desktop.inspect(action, value) { return result }\n    guard let data = desktop.update')
    writeFileSync(adapter,source+'\n'+readFileSync('tests/e2e/workspace.swift','utf8').replaceAll(':7445/#',':'+port+'/#'))
    writeFileSync(history,readFileSync(history,'utf8').replace('private let defaults','let defaults'))
    cpSync('tests/e2e/stream-probe.blood',mac+'../stream_probe.blood')
    const view = mac+'../workspace_view.blood'
    writeFileSync(view,readFileSync(view,'utf8')
      .replace('let capture = Controls', 'let verified = false\n    let capture = Controls')
      .replace('if !(kind is .Idle)', 'inspect_stream(mut window, scene, app, current, kind, mut verified)\n        if !(kind is .Idle)'))
    const player = mac+'../stream_view.blood'
    writeFileSync(player,readFileSync(player,'utf8')
      .replace('-> bool needs { Player }', '-> bool needs { Player, DesktopHost }')
      .replace(/(app.players\[i\].audible = Player.audio.*)/,'$1\n                    if app.players[i].audible { let tmp = [0u8]; let _ = DesktopHost.update(std.bytes.of_str("audio"), [], mut tmp) }'))
    cpSync('scripts/build-viewer-macos.sh',dir+'/scripts/build-viewer-macos.sh')
    execFileSync('sh',['scripts/build-viewer-macos.sh'],{cwd:dir})
    for (const file of ['MacOS/RemoteDesktop','Frameworks/ViewerKit.dylib']) {
      assert.doesNotMatch(execFileSync('otool',['-L',dir+'/.blood/Remote Desktop.app/Contents/'+file],{encoding:'utf8'}),/WebKit/)
    }
  } else {
    const {chromium} = createRequire(import.meta.url)(resolve(tools, 'node_modules/playwright'))
    browser = await chromium.launch({channel:'chromium'})
  }
  const lan = process.argv.includes('--lan')
  for (const mode of workspace ? ['silent'] : trust ? ['pair','historyDeny','historyApproved','other','resume','revoked','pairControl','resumeControl'] : ['deny','silent','control','observe']) {
    child = spawn('./fixture', [lan ? 'lan' : 'tail',mode,direct ? 'direct' : 'link',retina ? 'retina' : 'main'], {cwd:dir, stdio:['ignore','pipe','pipe']})
    let log = ''
    child.stderr.on('data',data => { log += data })
    const done = once(child, 'close')
    const {value:link} = await createInterface({input:child.stdout})[Symbol.asyncIterator]().next()
    assert.ok(link, 'No link. Check the network interface and port '+port)
    if (native) {
      if (direct) {
        assert.match(link,/^\d+\.\d+\.\d+\.\d+$/)
        const origin = 'http://'+link+':'+port
        const response = await fetch(origin+'/offer',{method:'POST', headers:{
          Origin:origin, 'Content-Type':'application/sdp'},body:'v=0\r\n'})
        assert.equal(response.status,403)
      }
      const run = (scenario,key) => execFileSync(dir+'/.blood/Remote Desktop.app/Contents/MacOS/RemoteDesktop',[],{
        env:{...process.env,RTC_MODE:scenario,RTC_KEY:key,RTC_BOARD:clipName},input:link+'\n',stdio:['pipe','inherit','inherit'],timeout:95000
      })
      const checkStatus = state => run(state, 'local.bloodrtc.'+dir.split('/').pop())
      if (mode === 'historyDeny') checkStatus('online')
      run(workspace ? 'workspace' : mode,dir+'/test-key')
      assert.equal((await done)[0],0,log)
      if (mode === 'historyDeny') checkStatus('offline')
      assert.equal(log.match(/clipboard received/g)?.length ?? 0,mode === 'control' ? 1 : 0)
      if (mode === 'control' || mode.endsWith('Control')) {
        assert.match(log,/event 3 key [\s\S]*event 4 key [\s\S]*event 1 key [\s\S]*event 2 key /)
        assert.deepEqual(log.match(/command (?:8|9|48)\b/g),["command 48","command 8","command 9","command 48"])
        assert.match(log,/command 8\s+event 11 key 8[\s\S]*command 9\s+event 11 key 9[\s\S]*command 48\s+event 11 key 48/)
        if (mode === 'control') assert.match(log,/event 1 key [\s\S]*event 6 key [\s\S]*event 10 key 53\nevent 11 key 53\nevent 2 key /)
        assert.deepEqual(log.match(/commit .*/g),['commit 日本語🙂'])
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

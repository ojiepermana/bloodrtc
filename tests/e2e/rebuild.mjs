// Run against tailnet.mjs's isolated local video source and temporary Viewer identity.
import {createSocket} from 'node:dgram'
import assert from 'node:assert/strict'
import {execFileSync, spawn} from 'node:child_process'
import {once} from 'node:events'
import {existsSync, mkdirSync, readFileSync, writeFileSync, rmSync} from 'node:fs'
import {createInterface} from 'node:readline'
import {setTimeout as delay} from 'node:timers/promises'

export async function rebuild(dir, board, recovery = false, wake = false) {
  const tmp = execFileSync('getconf', ['DARWIN_USER_TEMP_DIR'], {encoding:'utf8'}).trim()
  const processes = [], markers = []
  function launch(exe, args, env = {}) {
    const proc = spawn(dir+'/'+exe, args, {cwd:dir, env:{...process.env,...env},
      stdio:['pipe','pipe','inherit'], timeout:recovery ? 105000 : 45000})
    processes.push(proc)
    const lines = createInterface({input:proc.stdout})[Symbol.asyncIterator]()
    const done = once(proc, 'close')
    return {
      pid: proc.pid, exe: dir+'/'+exe, input: proc.stdin,
      async line() {
        const {value} = await lines.next()
        assert.ok(value, exe+' stopped before expected restart event')
        return value
      },
      async finished() { assert.deepEqual(await done,[0,null]) },
      async interruptHost() {
        assert.equal(exe,'fixture')
        assert.ok(proc.kill('SIGKILL'))
        assert.deepEqual(await done,[null,'SIGKILL'])
      }
    }
  }
  async function quitForBuild(app) {
    const marker = tmp.replace(/\/$/,'')+'/local.streamly.rebuild.'+app.pid
    mkdirSync(marker,{mode:0o700})
    markers.push(marker)
    execFileSync('swift',['-e',`
      import AppKit
      guard let app = NSRunningApplication(processIdentifier: Int32(CommandLine.arguments[1])!) else { exit(2) }
      let expected = URL(fileURLWithPath: CommandLine.arguments[2]).resolvingSymlinksInPath()
      guard app.executableURL?.resolvingSymlinksInPath() == expected else {
        print("Unexpected app:", app.executableURL as Any, expected); exit(3)
      }
      guard app.terminate() || app.isTerminated else { exit(4) }
    `, String(app.pid), app.exe],{stdio:'inherit'})
    await app.finished()
    return marker
  }
  function host(mode) { return launch('fixture',['lan', mode, 'direct','main']) }
  function viewer(ip, previous, idle = false, port = 0) {
    const app = launch('.blood/Streamly.app/Contents/MacOS/Streamly', [], {
      STREAMLY_UDP_PORT:String(port), STREAMLY_MODE:port ? 'wake' : idle ? 'savedIdle' : recovery ? 'recovery' : previous ? 'rebuildResume' : 'rebuildPair',
      STREAMLY_KEY:dir+'/test-key', STREAMLY_BOARD:board,
      STREAMLY_REBUILD_FROM:previous ? String(previous.pid) : ''
    })
    app.input.end(ip+'\n')
    return app
  }
  try {
    const first = host('rebuildPair')
    const ip = await first.line()
    const live = viewer(ip)
    assert.equal(await live.line(),'playing 1')
    if (recovery) {
      // No rebuild markers or orderly disconnect notice. Keep the original
      // Viewer alive past the old 25-second retry window.
      await first.interruptHost()
      assert.equal(await live.line(),'retrying')
      await delay(26000)
      mkdirSync(dir+'/locked')
      const next = host('recovery')
      assert.equal(await next.line(),ip)
      assert.equal(await next.line(),'locked')
      rmSync(dir+'/locked',{recursive:true})
      const resumed = await live.line()
      assert.match(resumed,/^playing \d+$/)
      assert.notEqual(resumed,'playing 1')
      console.log('PASS trusted view-only video recovered after network loss, 26s offline and HTTP 409 while locked')
      mkdirSync(dir+'/stop-share')
      await next.finished()
      await live.finished()
      rmSync(dir+'/stop-share',{recursive:true})
      console.log('PASS Stop Sharing ended the session without another automatic attempt')
      return
    }
    await quitForBuild(first)
    await delay(800) // A replacement Host does not bind the signaling port immediately.
    const second = host('rebuildResume')
    assert.equal(await second.line(),ip)
    assert.equal(await live.line(),'playing 2')
    console.log('PASS Host build restored signed video with the saved view-only grant')
    const file = (await quitForBuild(live))+'/viewer.json'
    const state = JSON.parse(readFileSync(file,'utf8'))
    assert.equal(state.selected,ip)
    assert.equal(state.targets.length,1)
    assert.deepEqual(Object.keys(state.targets[0]).sort(),['hostKey','ip','publicKey'])
    assert.equal(Buffer.from(state.targets[0].hostKey,'base64').length,65)
    const path = dir+'/local.streamly.viewer/directory.json'
    const saved = JSON.parse(readFileSync(path,'utf8'))
    assert.equal(saved.devices.length,1)
    assert.equal(saved.devices[0].host_key,state.targets[0].hostKey)
    if (wake) {
      const device = saved.devices[0]
      assert.equal(device.wake_mac.length,6)
      const receiver = createSocket('udp4')
      try {
        receiver.bind(0,ip)
        await once(receiver,'listening')
        const packet = once(receiver,'message', {signal:AbortSignal.timeout(9000)})
        const awake = viewer(ip,null,false,receiver.address().port)
        const [data] = await packet
        assert.deepEqual(data,Buffer.from([...Array(6).fill(255),...Array(16).fill(device.wake_mac).flat()]))
        assert.equal(await awake.line(),'playing 1')
        await awake.finished()
        await second.finished()
        console.log('PASS Wake on LAN sent 102 bytes locally and reopened signed view-only video without rebuild state')
      } finally { receiver.close() }
      return
    }
    Object.assign(saved.devices[0],{ip:'10.255.254.253',name:'Mini'})
    saved.favorites = ['Mini']
    saved.devices.push({...saved.devices[0],name:'Other',host_key:state.targets[0].publicKey})
    writeFileSync(path,JSON.stringify(saved))
    await viewer(ip,null,true).finished()
    const updated = JSON.parse(readFileSync(path,'utf8'))
    saved.devices[0].ip = ip
    assert.deepEqual(updated,saved)
    console.log('PASS idle Viewer updated only the matching saved Host, keeping names and favorites')
    // Simulate an obsolete address without changing this Mac's network.
    state.selected = state.targets[0].ip = '10.255.254.253'
    writeFileSync(file,JSON.stringify(state))
    const restored = viewer(ip,live)
    assert.equal(await restored.line(),'playing 1')
    assert.ok(!existsSync(file))
    await restored.finished()
    await second.finished()
    console.log('PASS Viewer build discovered the same Host from a stale IP via Bonjour, restored signed video and consumed the active session once')
  } finally {
    for (const proc of processes) if (proc.exitCode === null && proc.signalCode === null) proc.kill()
    for (const marker of markers) rmSync(marker,{recursive:true,force:true})
  }
}

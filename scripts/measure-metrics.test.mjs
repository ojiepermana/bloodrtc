import test from 'node:test'
import assert from 'node:assert/strict'
import {distribution, messages, packetLoss, resources, summarize, compare} from './measure-metrics.mjs'

const list = (n,fn) => Array.from({length:n},(_,i)=>fn(i))
function fixture() {
  const mark = at => ({local:at,peer:{at},sender:{at,video:500*at,rtx:at,audio:2*at,drops:0,keys:0}})
  return {
    intervals:['warmup','stable','disturbance','recovery'].map((name,i)=>({
      name,begin:mark(30000+i*10000),end:mark(40000+i*10000)
    })),
    receiver:{
      frames:[...list(280,id=>({at:40000+id*35,id})),{at:60250,id:280}],
      pings:list(10,id=>({at:40000+id*1000,id,accepted:true})),
      replies:list(9,id=>({at:40000+id*1000+id+1,id})),until:75000
    },
    process:[{at:40000,cpuMs:0},{at:50000,cpuMs:12000}]
  }
}

test('AC2, AC3: keep sender, display, echo, and CPU clocks separate',()=>{
  const run = fixture()
  const [,stable,,recovery] = summarize(run)
  assert.equal(stable.fps,28)
  assert.equal(stable.videoBps,4000000)
  assert.equal(stable.rtxBps,8000)
  assert.equal(stable.audioBps,16000)
  assert.equal(stable.messages.unanswered,1)
  assert.deepEqual(stable.messages.rttMs,{raw:[1,2,3,4,5,6,7,8,9],n:9,p50:5,p95:9,p99:9})
  assert.equal(recovery.recoveryMs,250)
  assert.equal(stable.process.cpuPercent,120)
  assert.equal(stable.process.rssMiB.status,'Unavailable')
  assert.equal(stable.loss.original.status,'Unavailable')
  assert.equal(resources([],null).closedMiB.status,'Unavailable')
})

test('AC2: no recovery, missing marker and empty samples',()=>{
  const run = fixture()
  run.receiver.frames.pop()
  const end = summarize(run).at(-1)
  assert.equal(end.observedMs,10000)
  assert.equal(end.recoveryMs.status,'Unavailable')
  delete run.intervals.at(-1).begin.peer.at
  assert.equal(summarize(run).at(-1).recoveryMs.status,'Unavailable')
  assert.equal(distribution([]).p50,undefined)
  assert.equal(distribution([4,2,3,1]).p50,2)
})

test('AC2: rejected, late, duplicate and truncated ping observations',()=>{
  const result = messages([{id:0,at:0,accepted:false},{id:1,at:0,accepted:true},{id:2,at:5500,accepted:true}],
    [{id:1,at:5001},{id:1,at:5010}],6000)
  assert.deepEqual([result.rejected,result.late,result.duplicates,result.incomplete,result.unanswered],[1,1,1,1,0])
})

test('AC2, AC4: FID and OSN, deadline, duplicates and ambiguous wrap',()=>{
  const sent = list(100,ext=>({ssrc:7,ext,at:ext}))
  const arrivals = sent.slice(0,97).concat(sent[0],{ssrc:8,osn:97,at:100},{ssrc:8,osn:98,at:5100},{...sent[99],at:5101})
  const trace = {sent,arrivals,fid:{8:7},until:5200}
  assert.deepEqual(packetLoss(trace,0,100),{n:100,original:.03,residual:.01,late:1,duplicates:1})
  assert.equal(packetLoss(trace,100,150).original.status,'Unavailable')
  sent.push({ssrc:7,ext:65633,at:99})
  assert.equal(packetLoss(trace,0,100).residual.status,'Unavailable')
  assert.equal(packetLoss(null,0,100).original.status,'Unavailable')
})

function pairedRuns(n) {
  return list(n,id=>{
    const mac = {os:'macOS',kernel:'27.3',arch:'arm64',cpu:'test'}
    const config = {evidence:'browser',seed:26,peer:{...mac,chrome:'161'},
      sender:{...mac,blood:'test',build:'release',dtls:'OpenSSL 3.5.10',srtp:'libSRTP 2.8.3',ipv6:false},
      method:'IPv4 loopback UDP Node '+process.version+' / ps time,rss Blood PID / rVFC RTP / 0023',
      load:{video:'1280x720 H264 baseline all IDR',fps:25,encodedBps:8000000,mtu:1200,
        opus:'20 ms 64 kbps',ping:'uint32 every 1000 ms, browser to Blood echo',sessions:1,media:'ab'.repeat(32)},
      networks:list(4,()=>({loss:0}))}
    const run = fixture()
    for (const interval of run.intervals) interval.network = {loss:0}
    return {id,revision:id%2?'a':'b',repeat:Math.floor(id/2)+1,config,
      status:'complete',intervals:run.intervals,metrics:summarize(run)}
  })
}

test('AC1: reject incomplete or inconsistent measurement environments',()=>{
  for (const key of ['kernel','dtls','srtp','ipv6']) {
    const rows = pairedRuns(2)
    for (const r of rows) delete r.config.sender[key]
    assert.throws(()=>compare(rows))
  }
  const rows = pairedRuns(2)
  rows[1].config.sender.dtls = 'OpenSSL 3.5.11'
  assert.throws(()=>compare(rows),/confounding/)
})

for (const key of ['method','load','seed']) {
  test('AC1, AC4: reject pairs missing '+key+' on both sides',()=>{
    const rows = pairedRuns(2)
    for (const r of rows) delete r.config[key]
    assert.throws(()=>compare(rows),new RegExp(key))
  })
}

test('AC1, AC4: validate method, workload and seed before pairing',()=>{
  const rows = pairedRuns(2)
  for (const r of rows) r.config.seed = 0
  assert.deepEqual(compare(rows).pairs,[[0,1]])
  for (const [key,value] of [['method','  '],['seed',-1],['seed',2**32],['seed',1.5],['seed','26'],
    ['video',''],['opus',null],['ping',42],['media','ab'],['fps',Infinity],['encodedBps',0],
    ['mtu',-1],['sessions',1.5]]) {
    const invalid = pairedRuns(2)
    for (const {config} of invalid) {
      const target = key in config ? config : config.load
      target[key] = value
    }
    assert.throws(()=>compare(invalid),new RegExp(key))
  }
})

test('AC4: reject interval drift or reordered phases',()=>{
  for (const change of [r=>r.intervals[2].network.loss=.03,r=>r.intervals[2].name='stable',r=>r.metrics[2].name='recovery']) {
    const rows = pairedRuns(2)
    change(rows[1])
    assert.throws(()=>compare(rows))
  }
})

test('AC2: original and RTX share one source identity in either arrival order',()=>{
  const sent = [{ssrc:11,ext:1,at:0}]
  for (const rtxFirst of [true,false]) {
    const arrivals = [{...sent[0],at:rtxFirst?12:10},{ssrc:22,osn:1,at:rtxFirst?10:12}]
    if (rtxFirst) arrivals.reverse()
    const result = packetLoss({sent,arrivals,fid:{22:11},until:6000},0,1000)
    assert.deepEqual(result,{n:1,original:0,residual:0,late:0,duplicates:1})
  }
})

test('AC1, AC4, AC5: match repetitions, keep failures visible, reject confounders',()=>{
  const runs = pairedRuns(6)
  runs[4].status = 'failed'
  const report = compare(runs)
  assert.deepEqual(report.failures,[4])
  assert.equal(report.pairs.length,2)
  assert.deepEqual(report.results[0].phases[0].fps,{n:2,min:28,median:28,max:28})
  runs[1].config.evidence = 'simulation'
  assert.throws(()=>compare(runs),/confounding/)
  runs[1].config.evidence = 'browser'
  runs[1].config.seed = 27
  assert.throws(()=>compare(runs),/confounding/)
})

test('AC4: missing measurements remove both sides for that metric only',()=>{
  const runs = pairedRuns(4)
  runs[0].metrics[3].recoveryMs = {status:'Unavailable'}
  for (const side of compare(runs).results) {
    assert.equal(side.phases[2].recoveryMs.n,1)
    assert.equal(side.phases[2].fps.n,2)
  }
})

test('AC2: a repeated display from the previous phase cannot signal recovery',()=>{
  const run = fixture()
  run.receiver.frames.unshift({at:39000,id:280})
  assert.equal(summarize(run).at(-1).recoveryMs.status,'Unavailable')
})

test('AC2: total includes both phase transitions and excludes warmup',()=>{
  const run = fixture()
  run.receiver.frames = [39990,49980,50010,59990,60010,70000].map((at,id)=>({id,at}))
  const rows = summarize(run)
  assert.deepEqual(rows[2].gapsMs.raw,[9980])
  assert.deepEqual(run.total.gapsMs.raw,[20,30,9980])
})

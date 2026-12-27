import {test} from 'node:test'
import assert from 'node:assert/strict'
import {classify, TrialLog} from './desktop-evidence.mjs'

const media = {codecs:[['H264',96,'42e01f']],opus:'111'}
const sample = {
  id:'01234567-1234-1234-9876-012345678901', cell:'M1', version:'161.0', date:'2026-12-27',
  os:'macOS 27.3.1',arch:'arm64',blood:'0.0.23',network:'IPv4 loopback',
  source:'H264 baseline',profile:2,channel:'closed',connection:'closed',elapsed:12,rebindMs:10,
  sender:[[1,5,20,4],[2,10,20,4],[3,15,40,4]],
  negotiation:[1,2,3].map(n=>({offer:media,answer:{...media,direction:'sendonly',audio:n === 2 ? 'inactive':'sendonly'}})),
  phases:[1,2,3].map(n=>({pictures:[2*n-1,2*n],decoded:[[0,5],[1,3],[3,6]][n-1],toneHz:n === 2 ? 0 : 1008,replies:4}))
}

test('0025 AC-3 distinguishes Main10 absence from successful fallback',()=>{
  assert.deepEqual(classify(sample),{requested:'NotOffered',fallback:'H264',playback:'Pass'})
  const offered = structuredClone(sample)
  offered.negotiation[0].offer.codecs.push(['H265',101,'2'])
  assert.throws(()=>classify(offered))
})

test('0025 AC-1, AC-2, AC-4, AC-5 reject incomplete browser evidence',()=>{
  assert.throws(()=>classify({connection:'connected'}))
  for (const change of [
    r=>delete r.version, r=>delete r.channel, r=>delete r.connection, r=>r.rebindMs=5001,
    r=>r.phases[2].pictures=[1,2], r=>r.phases[2].toneHz=0, r=>r.phases[1].toneHz=1000,
    r=>r.phases[1].decoded=[2,2], r=>r.phases[2].decoded=[5,2], r=>r.sender[1][2]++, r=>r.phases[0].replies--, r=>r.sender[2][3]++
  ]) {
    const record = structuredClone(sample)
    change(record)
    assert.throws(()=>classify(record))
  }
})

test('0025 AC-3 binds HEVC source and negotiated profile to the offered PT',()=>{
  const run = structuredClone(sample)
  run.source = 'HEVC Main10'
  for (const {offer,answer} of run.negotiation) {
    offer.codecs = [['H265',35,'1'],['H265',51,'2']]
    answer.codecs = [['H265',51,'2']]
  }
  assert.equal(classify(run).requested,'Pass')
  for (const source of [undefined,'HEVC Main','H264 baseline']) assert.throws(()=>classify({...run,source}))
  run.negotiation[2].offer.codecs = [['H265',51,'1']]
  assert.throws(()=>classify(run))
  for (const {offer,answer} of run.negotiation) {
    offer.codecs = [['H265',35,null]]
    answer.codecs = [['H265',35,null]]
  }
  assert.throws(()=>classify(run))
  assert.equal(classify({...run,source:'HEVC Main'}).requested,'NotOffered')
})

test('0025 AC-5 reports premature sender exit once without raw pipe data',async()=>{
  for (const prefix of ['BOUND ', 'SDP ', 'CLOSED']) {
    const rows = []
    const log = new TrialLog({}, row=>rows.push(row))
    const id = log.active.id
    const lines = ['BOUND 1234','SDP test-only'][Symbol.iterator]()
    await log.read(lines,'BOUND ')
    await log.read(lines,'SDP ')
    await assert.rejects(log.read(lines,prefix))
    log.fail('browser')
    assert.equal(rows.length,1)
    assert.equal(rows[0].id,id)
    assert.equal(rows[0].stage,'awaiting '+prefix.trim())
    assert.equal(rows[0].last,'SDP')
    assert(!JSON.stringify(rows).includes('test-only'))
  }
})

test('0025 AC-5 failure before the next offer has its own identity',()=>{
  const rows = []
  const log = new TrialLog({},row=>rows.push(row))
  const {id} = log.active
  log.pass({...sample,profile:0,id})
  log.fail('gather',1)
  assert.notEqual(rows[1].id,id)
  assert.equal(rows[1].profile,1)
  assert.equal(rows[1].phase,1)
  assert.equal(rows[1].last,'start')
  assert.deepEqual(rows[1].negotiation,[])
})

test('0025 AC-5 separates playback permission from decode failure',()=>{
  const rows = []
  for (const stage of ['playback','decode']) {
    const log = new TrialLog({},row=>rows.push(row))
    log.fail(stage,1)
  }
  assert.deepEqual(rows.map(r=>[r.stage,r.result]),[['playback','Blocked'],['decode','Fail']])
})

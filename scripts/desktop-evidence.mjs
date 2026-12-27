import assert from 'node:assert/strict'

// A transport connection alone cannot establish media or application delivery.
export function classify(run) {
  assert(['M1','M2','M3'].includes(run.cell))
  assert.match(run.version, /^\d+(\.\d+)+$/)
  assert.match(run.id, /^[0-9a-f-]{36}$/)
  assert(Number.isFinite(Date.parse(run.date)))
  assert(run.os && run.arch && run.blood && ['IPv4 loopback','IPv4 LAN same host'].includes(run.network))
  assert([0,1,2].includes(run.profile))
  assert.equal(run.channel, 'closed')
  assert.equal(run.connection, 'closed')
  for (const ms of [run.elapsed,run.rebindMs]) assert(Number.isInteger(ms) && ms >= 0 && ms <= 5000)
  for (const list of [run.phases,run.sender,run.negotiation]) assert.equal(list.length,3)
  const first = run.negotiation[0]
  const [codec,pt,pid] = first.answer.codecs[0]
  if (codec === 'H265') {
    assert([null,'1','2'].includes(pid))
    assert.equal(run.source,pid === '2' ? 'HEVC Main10' : 'HEVC Main')
  } else assert.equal(run.source,'H264 baseline')
  const offered = first.offer.codecs.some(([name,,p]) => name === 'H265' && p === String(run.profile))
  if (run.h264Only) {
    assert.equal(run.profile,2)
    assert.equal(codec,'H264')
    assert(!first.offer.codecs.some(([name])=>name === 'H265'))
  }
  if (run.profile === 0) assert.equal(codec,'H264')
  else if (offered) {
    assert.equal(codec,'H265')
    assert.equal(pid,String(run.profile))
  } else assert(['H264','H265'].includes(codec))
  let video = 0, audio = 0
  for (let i = 0; i < 3; i++) {
    const {offer,answer} = run.negotiation[i]
    assert(offer.codecs.some(([name,n,profile]) =>
      name === codec && n === pt && (name !== 'H265' || profile === pid)))
    assert.deepEqual(answer.codecs[0],first.answer.codecs[0])
    assert.equal(answer.direction,'sendonly')
    if (i !== 1) assert(answer.opus && answer.opus === offer.opus)
    assert.equal(answer.audio,i === 1 ? 'inactive' : 'sendonly')
    const [phase,v,a,inputs] = run.sender[i]
    assert(phase === i+1 && v > video && (i === 1 ? a === audio : a > audio) && inputs === 4)
    video = v
    audio = a
    const observation = run.phases[i]
    assert.deepEqual([...observation.pictures].sort(),[2*i+1,2*i+2])
    assert.equal(observation.replies,4)
    const [before,after] = observation.decoded
    assert(Number.isInteger(before) && before >= 0 && Number.isInteger(after) && after > before)
    assert(i === 1 ? observation.toneHz === 0 : Math.abs(observation.toneHz-1000) < 30)
  }
  return run.profile && !offered ? {requested:'NotOffered',fallback:codec,playback:'Pass'} :
    {requested:'Pass',playback:'Pass'}
}

// Allocate the next identity before any browser API runs. A failed pipe and
// a subsequent browser error must never produce two results for one trial.
export class TrialLog {
  constructor(environment, write) {
    this.environment = environment
    this.write = write
    this.count = 0
    this.begin()
  }

  begin() {
    this.active = {
      ...this.environment, id:crypto.randomUUID(), date:new Date().toISOString(),
      profile:[0,1,2,2][this.count], h264Only:this.count === 3, phase:1,
      last:'start', negotiation:[], sender:[]
    }
  }

  pass(observation) {
    const run = {...this.active, ...observation}
    this.write({...run, result:classify(run)})
    this.active = null
    if (++this.count < 4) this.begin()
  }

  fail(stage, phase) {
    if (!this.active) return
    if ([1,2,3].includes(phase)) this.active.phase = phase
    const result = stage === 'playback' ? 'Blocked' : 'Fail'
    this.write({...this.active, result, stage})
    this.active = null
  }

  async read(lines, prefix) {
    try {
      const {value} = await lines.next()
      if (!value?.startsWith(prefix)) throw new Error('probe stopped')
      this.active.last = prefix.trim()
      return value.slice(prefix.length)
    } catch (error) {
      this.fail('awaiting '+prefix.trim())
      throw error
    }
  }
}

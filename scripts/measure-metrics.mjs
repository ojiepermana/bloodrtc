import assert from 'node:assert/strict'

const missing = reason => ({status:'Unavailable',reason})
const numeric = Number.isFinite
export function distribution(values) {
  const raw = [...values].sort((a,b)=>a-b)
  const n = raw.length
  if (!n) return {n,raw,...missing('no samples')}
  const rank = p => raw[Math.ceil(n*p)-1]
  return {n,raw,p50:rank(.5),p95:rank(.95),p99:rank(.99)}
}

export function messages(pings,replies,until) {
  const rtt = []
  let rejected=0, late=0, duplicates=0, unanswered=0, incomplete=0
  for (const {id,at,accepted} of pings) {
    if (!accepted) { rejected++; continue }
    const matches = replies.filter(r=>r.id===id && r.at>=at && r.at<=until).sort((a,b)=>a.at-b.at)
    if (!matches.length) {
      if (until-at>=5000) unanswered++
      else incomplete++
      continue
    }
    duplicates += matches.length-1
    const elapsed = matches[0].at-at
    if (elapsed>5000) late++
    else rtt.push(elapsed)
  }
  return {rejected,accepted:pings.length-rejected,answered:rtt.length,unanswered,incomplete,late,duplicates,rttMs:distribution(rtt)}
}

// Controlled peer only. Supply every generation in one run/session, with
// extended original sequence numbers and decrypted RTX OSNs. Times in ms.
export function packetLoss(trace,begin,end) {
  const unavailable = reason => ({original:missing(reason),residual:missing(reason)})
  if (!trace || !(begin<end && trace.until>=end+5000)) return unavailable('no complete paired trace')
  const {sent,arrivals,fid} = trace
  if (!Array.isArray(sent) || !Array.isArray(arrivals) ||
      !sent.every(p=>Number.isInteger(p.ext) && Number.isInteger(p.ssrc) && numeric(p.at)) ||
      !arrivals.every(p=>Number.isInteger(p.ssrc) && numeric(p.at))) return unavailable('missing packet identity')
  const key = p => p.ssrc+'/'+p.ext
  const unique = new Map()
  for (const p of sent) if (!unique.has(key(p)) || unique.get(key(p)).at>p.at) unique.set(key(p),p)
  const selected = new Set([...unique].filter(([,p])=>p.at>=begin && p.at<end).map(([k])=>k))
  if (!selected.size) return unavailable('no original sends')
  const direct = new Set(), repaired = new Set()
  let late=0, duplicates=0
  for (const p of arrivals) {
    const rtx = p.osn !== undefined
    const candidates = rtx ? [...unique.values()].filter(s=>s.ssrc===fid?.[p.ssrc] && s.ext%65536===p.osn && s.at<=p.at)
      : [unique.get(key(p))].filter(Boolean)
    if (candidates.length!==1 || candidates[0].at>p.at) return unavailable('unmatched or ambiguous identity')
    const k = key(candidates[0])
    if (!selected.has(k)) continue
    if (p.at>end+5000) { late++; continue }
    const seen = rtx ? repaired : direct
    if (direct.has(k) || repaired.has(k)) duplicates++
    seen.add(k)
  }
  const n = selected.size
  return {n,original:(n-direct.size)/n,residual:(n-new Set([...direct,...repaired]).size)/n,late,duplicates}
}

export function resources(samples,afterClose) {
  const first = samples[0], last = samples.at(-1)
  const cpuPercent = last?.at>first?.at && last.cpuMs>=first.cpuMs ?
    100*(last.cpuMs-first.cpuMs)/(last.at-first.at) : missing('no CPU delta')
  const rssMiB = samples.length && samples.every(s=>numeric(s.mib)) ?
    {first:first.mib,peak:Math.max(...samples.map(s=>s.mib)),last:last.mib} : missing('no RSS samples')
  return {cpuPercent,rssMiB,closedMiB:afterClose?.mib ?? missing('no baseline')}
}

export function summarize(run) {
  const {frames,pings,replies,until} = run.receiver
  const seen = new Set()
  const displays = (frames ?? []).filter(f=>{
    if (seen.has(f.id)) return false
    seen.add(f.id)
    return true
  })
  function gaps(samples) {
    return distribution(samples.slice(1).map((frame,i)=>frame.at-samples[i].at))
  }
  const processWindow = (begin,end)=>run.process.filter(s=>
    s.at>=(begin.processSample?.at ?? begin.local) && s.at<=(end.processSample?.at ?? end.local))
  const metrics = run.intervals.map(({name,begin,end})=>{
    const start = begin.peer?.at, stop = end.peer?.at
    const marked = numeric(start) && numeric(stop) && stop>start
    const inside = p => p.at>=start && p.at<stop
    const displayed = displays.filter(inside)
    const delta = (a,b,key)=>numeric(b?.[key]) && numeric(a?.[key]) ? b[key]-a[key] : missing(key)
    const sender = key=>delta(begin.sender,end.sender,key)
    const elapsed = sender('at')
    const rate = key=>elapsed>0 && sender(key)>=0 ? 8000*sender(key)/elapsed : missing('no sender delta')
    const row = {name,fps:marked && frames ? displayed.length*1000/(stop-start) : missing('no receiver markers'),
      decoded:delta(begin.peer,end.peer,'decoded'),peerLost:delta(begin.peer,end.peer,'peerLost'),
      gapsMs:gaps(displayed),
      videoBps:rate('video'),rtxBps:rate('rtx'),audioBps:rate('audio'),slabDrops:sender('drops'),keysQueued:sender('keys'),
      loss:packetLoss(null),messages:marked ? messages(pings.filter(inside),replies,until) : missing('no receiver markers'),
      process:resources(processWindow(begin,end))}
    if (name==='recovery') {
      row.recoveryMs = marked && displayed.length ? displayed[0].at-start : missing('no new display or marker')
      if (frames && !displayed.length && marked) row.observedMs = stop-start
    }
    return row
  })
  const main = run.intervals[1].begin
  const finish = run.intervals.at(-1).end
  const completeWindow = numeric(main.peer?.at) && numeric(finish.peer?.at)
  run.total = {messages:completeWindow ?
    messages(pings.filter(p=>p.at>=main.peer.at && p.at<finish.peer.at),replies,until) : missing('no receiver markers'),
    process:resources(processWindow(main,finish),run.afterClose),
    gapsMs:completeWindow ? gaps(displays.filter(f=>f.at>=main.peer.at && f.at<finish.peer.at)) :
      missing('no receiver markers')}
  return metrics
}

export function compare(runs) {
  const revisions = [...new Set(runs.map(r=>r.revision))]
  assert.equal(revisions.length,2)
  const {config} = runs[0]
  assert(config?.evidence && new Set(runs.map(r=>r.id)).size===runs.length)
  const {sender,peer,networks,method,load,seed} = config
  assert(typeof method==='string' && method.trim(),'invalid method')
  // The network simulator advances a uint32 state, including from seed zero.
  assert(Number.isInteger(seed) && seed>=0 && seed<2**32,'invalid seed')
  assert(load && typeof load==='object' && !Array.isArray(load),'invalid load')
  for (const key of ['video','opus','ping']) {
    assert(typeof load[key]==='string' && load[key].trim(),'invalid load.'+key)
  }
  assert(typeof load.media==='string' && /^[0-9a-f]{64}$/i.test(load.media),'invalid load.media')
  assert(numeric(load.fps) && load.fps>0,'invalid load.fps')
  for (const key of ['encodedBps','mtu','sessions']) {
    assert(Number.isSafeInteger(load[key]) && load[key]>0,'invalid load.'+key)
  }
  for (const host of [sender,peer]) {
    for (const key of ['os','kernel','cpu','arch']) assert(host?.[key]?.trim(), 'missing '+key)
  }
  assert(sender.blood?.trim() && sender.build?.trim() && typeof sender.ipv6==='boolean')
  assert(/^OpenSSL \d+\.\d+\.\d+/.test(sender.dtls) && /^libSRTP \d+\.\d+\.\d+/.test(sender.srtp))
  if (config.evidence==='browser') assert(peer.chrome?.trim())
  const phases = ['warmup','stable','disturbance','recovery']
  assert.equal(networks.length,phases.length)
  for (const r of runs) {
    assert.deepEqual(r.config,config,'confounding factor')
    if (r.status!=='complete') continue
    assert.deepEqual(r.intervals.map(x=>x.name),phases)
    assert.deepEqual(r.metrics.map(x=>x.name),phases)
    assert.deepEqual(r.intervals.map(x=>x.network),networks)
  }
  const pairs = [], failures = []
  for (const repeat of new Set(runs.map(r=>r.repeat))) {
    const pair = runs.filter(r=>r.repeat===repeat)
    assert(pair.length===2 && pair[0].revision!==pair[1].revision)
    if (pair.every(r=>r.status==='complete')) pairs.push(pair)
    else failures.push(...pair.filter(r=>r.status!=='complete').map(r=>r.id))
  }
  function range(values) {
    const a = values.filter(numeric).sort((a,b)=>a-b)
    const n = a.length
    if (!n) return missing('no paired samples')
    return {n,min:a[0],median:(a[Math.floor((n-1)/2)]+a[Math.floor(n/2)])/2,max:a.at(-1)}
  }
  // Exclude both members for a missing metric, even on two completed runs.
  function paired(revision,read) {
    const usable = pairs.filter(pair=>pair.every(r=>numeric(read(r))))
    return range(usable.map(pair=>read(pair.find(r=>r.revision===revision))))
  }
  return {config,failures,pairs:pairs.map(pair=>pair.map(r=>r.id)),results:revisions.map(revision=>({
    revision,phases:['stable','disturbance','recovery'].map((name,i)=>{
      const metric = read=>paired(revision,r=>read(r.metrics[i+1]))
      const keys = ['fps','videoBps','audioBps','rtxBps','peerLost','decoded','slabDrops','keysQueued']
      if (name==='recovery') keys.push('recoveryMs')
      return {name,...Object.fromEntries(keys.map(key=>[key,metric(v=>v[key])])),
        p95Ms:metric(v=>v.messages.rttMs?.p95),cpuPercent:metric(v=>v.process.cpuPercent),
        peakMiB:metric(v=>v.process.rssMiB.peak)}
    })
  }))}
}

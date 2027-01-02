// Scope 0024. This record describes one browser run, never overall OS support.
import {execFileSync} from 'node:child_process'
import {readFileSync} from 'node:fs'
import {arch, cpus, networkInterfaces, platform, release, version} from 'node:os'

function provider(name) {
  const pc = readFileSync('packages/rtc/.rtc-deps/lib/pkgconfig/' + name + '.pc', 'utf8')
  return pc.match(/^Version:\s*(\S+)/m)?.[1]
}

export function transportEnvironment() {
  return {
    dtls: 'OpenSSL ' + provider('openssl'), srtp: 'libSRTP ' + provider('libsrtp2'),
    ipv6: Object.values(networkInterfaces()).flat().some(x => x.family === 'IPv6')
  }
}

export function validateRun(run) {
  for (const key of ['run_id', 'os', 'kernel', 'cpu', 'arch', 'blood', 'revision', 'build',
    'dtls', 'srtp', 'network', 'peer', 'scenario', 'evidence']) {
    if (typeof run[key] !== 'string' || !run[key].trim()) throw new Error('missing ' + key)
  }
  if (run.cpu === 'unknown') throw new Error('set STREAMLY_CPU when the guest cannot identify the host CPU')
  if (!/^OpenSSL \d+\.\d+\.\d+/.test(run.dtls) || !/^libSRTP \d+\.\d+\.\d+/.test(run.srtp))
    throw new Error('missing provider version')
  if (run.kind !== 'runtime' || typeof run.ipv6 !== 'boolean' || run.result !== 'pass' ||
      run.first_failure !== null || run.cycles !== 6 || !Number.isInteger(run.handles) || run.handles < 1)
    throw new Error('incomplete runtime evidence')
}

export function platformRun(run_id, chromium, optimized, cycles, handles) {
  const revision = process.env.STREAMLY_REVISION ||
    execFileSync('git', ['rev-parse', 'HEAD'], {encoding: 'utf8'}).trim() +
    (execFileSync('git', ['status', '--porcelain']).length ? '+dirty' : '')
  const run = {
    run_id, os: platform() + ' ' + version(), kernel: release(), cpu: process.env.STREAMLY_CPU || cpus()[0]?.model,
    arch: arch(), blood: execFileSync('blood', ['--version'], {encoding: 'utf8'}).trim(),
    revision, build: optimized ? 'release' : 'dev',
    ...transportEnvironment(),
    network: 'IPv4 loopback', peer: 'Chromium ' + chromium, scenario: 'platform',
    kind: 'runtime', result: 'pass', first_failure: null, cycles, handles, evidence: 'stdout/' + run_id
  }
  validateRun(run)
  return run
}

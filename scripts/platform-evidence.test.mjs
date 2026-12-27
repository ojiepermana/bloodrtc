import {strict as assert} from 'node:assert'
import {test} from 'node:test'
import {validateRun} from './platform-evidence.mjs'

const sample = {
  run_id: 'fixture', os: 'Linux', kernel: '6.18', cpu: 'test', arch: 'arm64',
  blood: '0.0.23', revision: 'fixture', build: 'release', dtls: 'OpenSSL 3.5.10',
  srtp: 'libSRTP 2.8.3', ipv6: false, network: 'IPv4 loopback', peer: 'controlled',
  scenario: 'platform', kind: 'runtime', result: 'pass', first_failure: null,
  cycles: 6, handles: 3, evidence: 'stdout/fixture'
}

test('0024 AC-5 requires provider versions and an executed lifecycle', () => {
  validateRun(sample)
  for (const change of [{dtls: 'OpenSSL'}, {srtp: 'libSRTP'}, {kind: 'compile'},
    {cycles: 5}, {handles: 0}, {first_failure: 'bind'}, {result: 'blocked'}, {revision: ''}]) {
    assert.throws(() => validateRun({...sample, ...change}))
  }
})

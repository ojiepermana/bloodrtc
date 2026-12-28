import {execFileSync} from 'node:child_process'
import {copyFileSync, cpSync, mkdtempSync} from 'node:fs'

// Choose the package in the measured revision, independently of the driver.
export function build(dir, sha) {
  const tree = mkdtempSync(dir + '/src')
  const manifests = execFileSync('git', ['ls-tree', '--name-only', sha, '--',
    'packages/rtc/package.blood', 'package.blood'], {encoding: 'utf8'}).trim()
  if (!['packages/rtc/package.blood', 'package.blood'].includes(manifests)) {
    throw new Error('Expected one RTC package in ' + sha)
  }
  const source = manifests === 'package.blood' ? sha : sha + ':packages/rtc'
  const archive = execFileSync('git', ['archive', source, '*.blood', 'native'])
  execFileSync('tar', ['-xf', '-', '-C', tree], {input: archive})
  for (const path of ['.rtc-deps/lib', '.rtc-deps/include']) {
    cpSync('packages/rtc/' + path, tree + '/' + path, {recursive: true})
  }
  copyFileSync('tools/probes/measure.blood', tree + '/measure.blood')
  execFileSync('blood', ['build', '--release', 'bloodrtc.measure.main', '-o', dir + '/' + sha], {cwd: tree})
}

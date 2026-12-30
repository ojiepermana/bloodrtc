import {execFileSync, spawn} from 'node:child_process'
import {once} from 'node:events'
import {createInterface} from 'node:readline'
import {createRequire} from 'node:module'
import {mkdtempSync, rmSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {resolve} from 'node:path'
import assert from 'node:assert/strict'

const tools = resolve('.blood/rtc-tools')
process.env.PLAYWRIGHT_BROWSERS_PATH = resolve(tools, 'browsers')
const {chromium} = createRequire(import.meta.url)(resolve(tools, 'node_modules/playwright'))
const dir = mkdtempSync(resolve(tmpdir(), 'rtc-tail-'))
let browser, child
try {
  execFileSync('blood', ['build','rtchost.main','-o',dir+'/rtchost'])
  execFileSync('cc', ['-Wall','-Werror','-fobjc-arc','tests/e2e/tailnet.m','apps/desktop/host/native/tailnet.m',
    '-framework','SystemConfiguration','-framework','Foundation','-o',dir+'/fixture'])
  browser = await chromium.launch({channel:'chromium'})
  const lan = process.argv.includes('--lan')
  child = spawn('./fixture', [], {cwd:dir, env: {...process.env, RTC_TEST_LAN:lan ? '1' : undefined}, stdio:['ignore','pipe','inherit']})
  const done = once(child, 'exit')
  const {value:link} = await createInterface({input:child.stdout})[Symbol.asyncIterator]().next()
  assert.ok(link, 'No link. Check the network interface and port 7445.')
  const url = new URL(link)
  const page = await browser.newPage()
  await page.goto(url.origin)
  const post = key => page.evaluate(async key => (await fetch('/offer', {method:'POST',
    headers:{Authorization:'Bearer '+key,'Content-Type':'application/sdp'},body:'v=0\r\n'})).status, key)
  assert.equal(await post('invalid'),403)
  await page.goto('about:blank')
  await page.goto(link).catch(() => { throw Error('Could not load the one-use Tailscale link') })
  await page.click('#connect')
  await page.waitForFunction(() => document.querySelector('video').videoWidth === 120, null, {timeout:14000})
  assert.equal(await post(url.hash.slice(1)),403)
  await page.getByText('42',{exact:true}).click()
  await page.getByText('Host confirmed 42').waitFor({timeout:5000})
  assert.equal((await done)[0],0)
  console.log('PASS', lan ? 'LAN' : 'Tailscale', 'IPv4, one-use link, H.264 and input 42')
} finally {
  child?.kill()
  await browser?.close()
  rmSync(dir,{recursive:true,force:true})
}

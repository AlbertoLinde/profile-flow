// Exercise the packaged UI through the actual loopback server on Windows.
const { chromium } = require('playwright-core')
const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const os = require('node:os')
const { spawn } = require('node:child_process')
const { once } = require('node:events')
const { setTimeout: delay } = require('node:timers/promises')

async function main() {
  const cwd = fs.mkdtempSync(path.join(os.tmpdir(), 'pf-host-'))
  const file = path.join(cwd, 'fixture.txt')
  const host = spawn(path.join(__dirname, 'ProfileFlow.exe'), ['--fixture'], {cwd, windowsHide: true})
  const done = once(host, 'exit')
  let browser
  try {
    for (let i=0; i<100 && !fs.existsSync(file); i++) await delay(100)
    const root = fs.readFileSync(file, 'utf8').trim()
    assert.match(root, /^http:\/\/127\.0\.0\.1:\d+\/[a-f0-9]{32}\/$/)
    browser = await chromium.launch()
    const page = await browser.newPage()
    const errors = []
    page.on('pageerror', e => errors.push(e.message))
    await page.route('**/*', route => route.request().url().startsWith(root) ? route.continue() : route.abort())
    for (const [view, label] of Object.entries({
      Picker:'Work', Rules:'Add rule', Profiles:'Rescan', MenuBar:'Quit ProfileFlow',
      Settings:'Default browser', Onboarding:'Get started'
    })) {
      const response = await page.goto(root + view + '.dc.html?id=test')
      assert.equal(response.status(), 200)
      assert.equal(response.headers()['cache-control'], 'no-store')
      await page.getByText(label, {exact:true}).first().waitFor({timeout:8000})
    }
    const icon = await page.request.get(root + 'ProfileFlow.ico')
    assert.deepEqual([...(await icon.body()).subarray(0,4)], [0,0,1,0])
    assert.deepEqual(errors, [])
    console.log('Six embedded screens and icon loaded over loopback.')
  } finally {
    if (browser) await browser.close()
    host.kill()
    await done
    fs.rmSync(file, {force:true})
    fs.rmdirSync(cwd)
  }
}
main().catch(e => { console.error(e); process.exitCode = 1 })

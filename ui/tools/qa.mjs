import { chromium } from 'playwright'
import { createRequire } from 'node:module'
import { mkdir, readFile } from 'node:fs/promises'
import assert from 'node:assert/strict'
import { preview } from './serve.mjs'

const require = createRequire(import.meta.url)
const capture = process.argv.includes('--screenshots')
const built = process.argv.includes('--dist')
const { server, url } = await preview({ built })
const browser = await chromium.launch()
const failures = []
let audits = 0,
  checks = 0

async function pageAt(width, height, touch = false) {
  const page = await browser.newPage({ viewport: { width, height }, hasTouch: touch, reducedMotion: 'reduce' })
  page.setDefaultTimeout(3600)
  page.on('pageerror', (err) => failures.push('Browser exception ' + err.stack))
  page.on('response', (response) => {
    if (response.status() >= 400 && !response.url().endsWith('/api/nexus')) failures.push('Asset load failed ' + response.url())
  })
  // Fail closed. Only static UI documents and their assets can be requested.
  await page.route('**/*', (route) => {
    const request = route.request()
    const { origin, pathname } = new URL(request.url())
    if (origin === url && request.method() === 'GET' && (pathname === '/' || pathname.startsWith('/ui/')))
      return route.continue()
    failures.push('Unexpected request ' + request.url())
    return route.abort()
  })
  return page
}
async function goto(page, path = '') {
  await page.goto(url + '/' + path)
  await page.waitForSelector(path.includes('#dashboard') ? '#board-main' : 'main:visible')
  await page.evaluate(() => document.fonts.ready)
}
async function screenshot(page, name, fullPage = false) {
  if (!capture) return
  await page.screenshot({ path: 'screenshots/' + name + '.png', fullPage, animations: 'disabled' })
}
async function layout(page, name) {
  checks++
  const issues = await page.evaluate(() => {
    const errs = []
    if (document.documentElement.scrollWidth > innerWidth + 1) errs.push('Page too wide')
    for (const el of document.querySelectorAll(
      '.mast .brand, .app-header .brand, .app-header nav, .hero h1, .demo-detail, .case-meta, .sheet, .sidebar-top, .tabs, .score-panel, .app-panel, .dialog-top, .detail, .compare, .speed, .row-meta',
    )) {
      if (el.clientWidth > 0 && el.scrollWidth > el.clientWidth + 2)
        errs.push([el.className, el.clientWidth, el.scrollWidth])
      if (el.classList.contains('brand') && el.offsetHeight > 40) errs.push('Wrapped brand')
    }
    return errs
  })
  if (issues.length) failures.push([name, page.viewportSize(), issues])
}
async function audit(page, name) {
  audits++
  if (/sample data|illustrative/i.test(await page.evaluate(() => document.body.innerText)))
    failures.push([name, 'Placeholder wording on the page'])
  await layout(page, name)
  if (!(await page.evaluate(() => !!window.axe)))
    await page.addScriptTag({ path: require.resolve('axe-core/axe.min.js') })
  const errors = await page.evaluate(async () => {
    const { violations } = await window.axe.run(document, {
      runOnly: { type: 'tag', values: ['wcag2a', 'wcag2aa', 'wcag21a', 'wcag21aa', 'wcag22aa', 'best-practice'] },
    })
    return violations.map((v) => [v.id, v.nodes.slice(0, 3).map((n) => [n.target, n.failureSummary])])
  })
  if (errors.length) failures.push([name, errors])
  console.log('Checked', name)
}
async function desktop() {
  const page = await pageAt(1440, 960)
  const click = (selector) => page.locator(selector).first().click()
  await goto(page)
  await audit(page, 'Landing')
  await screenshot(page, 'landing')
  await screenshot(page, 'landing-full', true)
  await page.keyboard.press('Tab')
  assert.equal(await page.evaluate(() => document.activeElement.className), 'skip')
  await page.keyboard.press('Enter')
  await click('.pt1')
  await page.waitForSelector('#point1:visible')
  await page.locator('[data-point="2"]').first().click()
  await page.waitForSelector('#point3:visible')
  await page.keyboard.press('Escape')
  await page.waitForSelector('#point3', { state: 'hidden' })
  await click('.questions summary')
  await page.waitForSelector('details[open]')
  await click('.hero-actions [href="#demo"]')
  // Recorded reports: #96 is a severity mismatch, #205 unconfirmed, #260 confirmed, #580 judged invalid.
  assert.equal(await page.locator('#demo [data-report]').count(), 5)
  await click('#demo [data-report="96"]')
  await click('#demo [data-code="fixed"]')
  await screenshot(page,'demo')
  assert.match(await page.innerText('#demo .outcome'), /patched/)
  await click('#play-demo')
  await page.waitForSelector('.timeline .ev-verdict')
  await page.waitForSelector('.timeline', { state: 'detached', timeout: 7500 })
  await click('#demo [data-report="205"]')
  await page.waitForSelector('#demo .neutral')
  await click('#demo [data-report="580"]')
  await page.waitForSelector('#demo .finding-note.warn')
  await click('#demo [data-report="260"]')
  await click('#expand-demo')
  await page.waitForSelector('#workspace .trace-card')
  await page.waitForSelector('.claim-check')
  await audit(page, 'Inbox')
  await screenshot(page, 'dashboard')
  await page.locator('.report-list .report-row').first().focus()
  await page.keyboard.press('ArrowDown')
  assert.equal(await page.evaluate(() => document.activeElement.dataset.report), '96')
  await page.goto(url + '/#dashboard/260')
  await page.waitForSelector('.detail .confirmed')
  await click('.detail [data-code="fixed"]')
  assert.match(await page.innerText('.detail .outcome'), /patched/)
  const download = page.waitForEvent('download')
  await click('[data-action="download"]')
  assert.equal((await download).suggestedFilename(), 'verdict-260.json')
  await click('.tabs [href$="submission"]')
  await page.waitForSelector('.md pre')
  await audit(page, 'Submission')
  await page.goto(url + '/#dashboard/108/lanes')
  await page.waitForSelector('.lane-grid .tries')
  await click('[data-lane="L04"]')
  await page.waitForSelector('.lane-panel .attempts')
  await audit(page, 'Lanes')
  await screenshot(page, 'lanes')
  await click('[data-action="lane-code"]')
  await page.waitForSelector('#dialog[open] pre.file')
  await audit(page, 'Lane code dialog')
  await page.keyboard.press('Escape')
  await page.goto(url + '/#dashboard/260/evidence')
  await click('[data-action="diff"]')
  await page.waitForSelector('#dialog[open]')
  await audit(page, 'Evidence dialog')
  await page.keyboard.press('Escape')
  assert.equal(await page.evaluate(() => document.activeElement.dataset.action), 'diff')
  await click('.tabs [href$="activity"]')
  await page.waitForSelector('.events.timed li')
  await page.fill('#search', 'none here')
  await click('[data-action="clear"]')
  await page.selectOption('#verdict-filter', 'UNCONFIRMED')
  assert.equal(await page.locator('.report-list .report-row').count(), 6)
  await page.waitForSelector('.detail .neutral')
  await page.selectOption('#verdict-filter', '')
  await page.fill('#search', '#277')
  await click('.trace-body .report-link')
  await page.waitForSelector('.detail .confirmed')
  await click('[data-view="scoreboard"]')
  await click('[data-sort="rid"]')
  assert.equal(await page.locator('tbody .rid').first().innerText(), '#96')
  await audit(page, 'Scoreboard')
  await screenshot(page, 'scoreboard')
  await click('[data-view="clusters"]')
  await click('[data-grouping="inbox"]')
  await click('button.btn[data-grouping="trace"]')
  await click('[data-grouping="compare"]')
  await page.waitForSelector('.clusters.split')
  await audit(page, 'Cluster comparison')
  await click('[data-grouping="trace"]')
  await screenshot(page, 'clusters', true)
  await click('[data-view="performance"]')
  await page.waitForSelector('[data-play]')
  await page.selectOption('#speed-report', '112')
  await page.waitForURL('**/#performance/112')
  await click('[data-play]')
  await page.waitForTimeout(200)
  await click('[data-play]')
  await page.locator('.play-controls input').press('End')
  assert.match(await page.locator('.race pre').last().innerText(), /Exploit_112_L01/)
  await audit(page, 'Performance')
  await click('[data-view="evaluation"]')
  await page.waitForSelector('.eval-grid')
  assert.equal(await page.locator('.other-evals tbody tr').count(), 7)
  assert.match(await page.innerText('.other-evals'), /Rova, held out[\s\S]*8 \/ 10/)
  await audit(page, 'Evaluation')
  await screenshot(page, 'evaluation', true)
  await click('.app-header .brand')
  await page.waitForSelector('#site:visible')
  for (const mode of ['empty', 'loading', 'error']) {
    await goto(page, '?preview=' + mode + '#dashboard')
    await page.waitForSelector('[data-action="recover"]')
    await audit(page, 'Preview ' + mode)
    await click('[data-action="recover"]')
    await page.waitForSelector('.report-list')
  }
  await page.close()
}
async function mobile() {
  const page = await pageAt(390, 844, true)
  await goto(page)
  await audit(page, 'Phone landing')
  await screenshot(page, 'mobile')
  await screenshot(page, 'mobile-full', true)
  await page.tap('#menu')
  await page.tap('#site-nav [href="#how"]')
  await page.waitForSelector('#site-nav', { state: 'hidden' })
  await page.selectOption('#demo-picker', '277')
  await page.tap('#demo [data-code="fixed"]')
  await page.tap('.demo-foot a')
  await page.waitForSelector('.trace-card')
  await audit(page, 'Phone report')
  await screenshot(page, 'mobile-report', true)
  await page.tap('.back')
  await page.waitForSelector('.report-list')
  await audit(page, 'Phone inbox')
  await page.tap('[data-view="scoreboard"]')
  await page.waitForSelector('.table-scroll')
  await audit(page, 'Phone table')
  await screenshot(page,'mobile-scoreboard')
  await page.selectOption('#mobile-sort', 'rid')
  await page.tap('[data-direction]')
  assert.equal(await page.locator('tbody .rid').first().innerText(), '#580')
  await page.close()
}
// Exercise the landing demo's live Nexus call with a stubbed stream. No request leaves the browser.
async function liveFixture() {
  const page = await pageAt(1440, 960)
  const click = (selector) => page.locator(selector).first().click()
  const chunks = [
    { model: 'fixture-ultrafast', choices: [{ index: 0, delta: { role: 'assistant', reasoning_content: 'Reading the report. ' } }] },
    { model: 'fixture-ultrafast', choices: [{ index: 0, delta: { reasoning_content: 'It claims a drain.' } }] },
    { model: 'fixture-ultrafast', choices: [{ index: 0, delta: { content: '{"target_contracts":["Payment"],' } }] },
    { model: 'fixture-ultrafast', choices: [{ index: 0, delta: { content: '"impact_type":"fund_loss"}' } }] },
    { model: 'fixture-ultrafast', choices: [{ index: 0, delta: {}, finish_reason: 'stop' }], usage: { prompt_tokens: 854, completion_tokens: 12, cost: 0.0002 } },
  ]
  const sse = chunks.map((c) => 'data: ' + JSON.stringify(c) + '\n\n').join('') + 'data: [DONE]\n\n'
  let seen = null
  await page.route('**/api/nexus', async (route) => {
    seen = route.request().postDataJSON()
    await route.fulfill({ status: 200, headers: { 'Content-Type': 'text/event-stream' }, body: sse })
  })
  await goto(page, '#demo')
  await page.waitForSelector('.demo-detail .case-title')
  await click('#live-demo')
  await page.waitForSelector('.live-call.done')
  assert.equal(seen.report, '260')
  assert.ok(seen.text.length > 500)
  assert.match(await page.innerText('.live-out'), /impact_type/)
  assert.match(await page.innerText('.live-think'), /Reading the report/)
  assert.match(await page.innerText('.live-stats'), /12 tokens · .*fixture-ultrafast/)
  assert.match(await page.innerText('.live-recorded'), /Recorded run: 268 tokens/)
  await audit(page, 'Live call')
  await screenshot(page, 'live-call')
  // A refused key must show the HTTP status and the body, not hide it.
  await page.unroute('**/api/nexus')
  await page.route('**/api/nexus', (route) =>
    route.fulfill({
      status: 401,
      contentType: 'application/json',
      body: JSON.stringify({ error: 'Fireworks Nexus refused the call', status: 401, body: '{"error":"Invalid API key"}' }),
    }),
  )
  await click('#live-demo')
  await page.waitForSelector('.live-call.failed')
  assert.match(await page.innerText('.live-out'), /HTTP 401[\s\S]*Invalid API key/)
  await audit(page, 'Live call error')
  // The report overview in the dashboard mounts the same call.
  await page.unroute('**/api/nexus')
  await page.route('**/api/nexus', async (route) => {
    seen = route.request().postDataJSON()
    await route.fulfill({ status: 200, headers: { 'Content-Type': 'text/event-stream' }, body: sse })
  })
  await page.goto(url + '/#dashboard/260')
  await page.waitForSelector('.live-sheet .live-call')
  await page.waitForSelector('.live-sheet .live-recorded:not(:empty)')
  await click('.live-sheet [data-action="live-call"]')
  await page.waitForSelector('.live-sheet .live-call.done')
  assert.equal(seen.report, '260')
  assert.match(await page.innerText('.live-sheet .live-out'), /impact_type/)
  assert.match(await page.innerText('.live-sheet .live-stats'), /12 tokens · .*fixture-ultrafast/)
  assert.match(await page.innerText('.live-sheet .live-recorded'), /Recorded run: 268 tokens/)
  assert.equal(await page.innerText('.live-sheet [data-action="live-call"]'), 'Run claim extraction')
  await audit(page, 'Dashboard live call')
  await screenshot(page, 'dashboard-live')
  await page.close()
}

// Exercise the UI event adapter with a browser-local EventSource stand-in.
// The network allowlist in pageAt still applies. No API or event server exists.
async function streamFixture() {
  const page = await pageAt(1280, 800)
  await page.addInitScript(() => {
    window.EventSource = class {
      constructor(path) {
        if (path !== '/events') throw Error('Unexpected event source')
        window.pushFixture = (event) => this.onmessage({ data: JSON.stringify(event) })
        setTimeout(() => {
          this.onopen()
          for (const event of [
            { type: 'run_start', ts: Date.now() / 1000 },
            { type: 'inbox', report: 17, title: 'Sample report', claimed_severity: 'Medium' },
            { type: 'report_start', report: 17 },
            { type: 'claim', report: 17, claim: { claimed_impact: 'Illustrative event data.' } },
            { type: 'lanes_seeded', report: 17, lanes: [{ id: 'L00', title: 'Review' }] },
            { type: 'lane_state', report: 17, lane: 'L00', state: 'generating', round: 1 },
            { type: 'history_end' },
          ])
            window.pushFixture(event)
        }, 10)
      }
      close() {}
    }
  })
  await goto(page, '?source=live#dashboard')
  await page.locator('.lane').first().waitFor()
  await page.evaluate(() =>
    window.pushFixture({ type: 'lane_state', report: 17, lane: 'L00', state: 'compiling', round: 1 }),
  )
  await page.getByText('Compiling').waitFor()
  await page.evaluate(() =>
    window.pushFixture({
      type: 'verdict',
      report: 17,
      verdict: 'UNCONFIRMED',
      rounds_run: 1,
      attempts: 1,
      stop_reason: 'Fixture complete',
    }),
  )
  await page.getByText('Fixture complete').waitFor()
  await page.close()
  console.log('Checked browser-only event fixture')
}
async function reviewFlow() {
  const page = await pageAt(1366, 768)
  const click = (s) => page.locator(s).click()
  await goto(page)
  await click('.hero-actions a[href="#review"]')
  const input = page.locator('#report-ids')
  await input.waitFor()
  await audit(page, 'Review input')
  await screenshot(page, 'review-select')
  await input.fill('#260 777')
  await input.press('Enter')
  assert.match(await page.innerText('#id-feedback'), /777/)
  await audit(page, 'Unknown report ID')
  await page.setInputFiles('#batch-file', {
    name: 'reports.csv',
    mimeType: 'text/csv',
    buffer: Buffer.from('report_id\n260\n277\n406\n442\n526\n580\n260'),
  })
  await page.getByText('6 of 31 selected').waitFor()
  await click('#batch-input [type="submit"]')
  await page.locator('.review-map').waitFor()
  assert.equal(await page.locator('.review-group').count(), 1)
  assert.equal(await page.locator('[data-inspect]').count(), 6)
  await audit(page, 'Trace review')
  await screenshot(page, 'review-trace', true)
  await click('[data-projection="text"]')
  assert.equal(await page.locator('.review-group').count(), 4)
  assert.equal(await page.locator('.review-group.chosen [data-inspect]').count(), 3)
  await click('[data-inspect-code="fixed"]')
  assert.match(await page.innerText('.review-outcome'), /blocked on patched code/)
  await click('.review-timing summary')
  await page.waitForSelector('.timing-grid')
  assert.match(await page.innerText('.timing-body'), /2,017/)
  assert.match(await page.innerText('.timing-body'), /4\.4 s/)
  await audit(page, 'Text comparison and saved timing')
  await screenshot(page, 'review-timing', true)
  await click('.map-foot a[href="#review"]')
  await click('[data-pick="205"]')
  await input.press('Enter')
  await page.waitForSelector('.review-group.manual')
  assert.equal(await page.locator('.review-group').count(), 2)
  await click('[data-decision="0"]')
  await page.waitForSelector('.manual-explainer')
  await page.reload()
  await page.waitForSelector('.manual-explainer')
  assert.equal(await page.locator('[data-inspect="205"]').getAttribute('aria-pressed'), 'true')
  await audit(page, 'Individual review')
  await click('[data-decision="1"]')
  await page.waitForSelector('#download-review')
  await audit(page, 'Review summary')
  await screenshot(page, 'review-summary')
  const download = page.waitForEvent('download')
  await click('#download-review')
  const csv = await download
  assert.equal(csv.suggestedFilename(), 'exhibit-a-crestal-review.csv')
  const rows = (await readFile(await csv.path(), 'utf8')).trim().split('\r\n')
  assert.equal(rows.length, 8)
  assert.equal(rows.at(-1), '"205","UNCONFIRMED","","canonical","2","Follow up"')
  assert.ok(rows.includes('"580","DUPLICATE_BY_TRACE","260","invalid","1","Reviewed"'))
  await click('[data-fresh]')
  await input.waitFor()
  assert.equal(await input.inputValue(), '')
  await click('[data-fill="all"]')
  await input.press('Enter')
  await page.waitForSelector('.review-map')
  assert.equal(await page.locator('.review-group').count(), 12)
  assert.equal(await page.locator('.review-group.manual').count(), 6)
  await page.close()

  const phone = await pageAt(390, 844, true)
  await goto(phone, '#review')
  await phone.tap('[data-fill="six"]')
  await phone.tap('#batch-input [type="submit"]')
  await phone.waitForSelector('.review-map')
  await audit(phone, 'Phone queue')
  await screenshot(phone, 'phone-review', true)
  await phone.tap('[data-inspect="580"]')
  await phone.tap('[data-decision="0"]')
  await phone.waitForSelector('#download-review')
  await audit(phone, 'Phone summary')
  await phone.close()
}


async function sizes() {
  const page = await pageAt(768, 1024, true)
  await goto(page)
  for (const [hash, target] of [
    ['home', '.hero'],
    ['dashboard/112', '.reader'],
    ['dashboard/260/lanes', '.lane-grid'],
    ['review', '#report-ids'],
    ['review/260,277,406,442,526,580,205', '.review-map'],
    ['scoreboard', '.score-panel'],
    ['clusters', '.clusters'],
    ['performance', '.play-controls'],
    ['evaluation', '.eval-grid'],
  ]) {
    await page.goto(url + '/#' + hash)
    await page.waitForSelector(target)
    for (const width of [320, 360, 390, 430, 721, 768, 820, 821, 900, 1024, 1181, 1280, 1920]) {
      await page.setViewportSize({ width, height: width > 720 ? 1024 : 780 })
      await layout(page, hash)
      if (width === 768 && hash === 'dashboard/112') {
        await audit(page, 'Tablet report')
        await screenshot(page, 'tablet')
      }
    }
  }
  await page.close()
}
try {
  if (capture) await mkdir('screenshots', { recursive: true })
  await reviewFlow()
  await desktop()
  await liveFixture()
  await streamFixture()
  await mobile()
  await sizes()
  console.log(checks, 'layout checks,', audits, 'axe audits')
} finally {
  if (failures.length) {
    console.error(JSON.stringify(failures, null, 2))
    process.exitCode = 1
  }
  await browser.close()
  server.close()
}

// NODE_PATH=/path/to/node_modules node check.cjs
// Requires playwright-core and a local Chromium installation. Use CHROME to override its path.
const { chromium } = require('playwright-core')
const assert = require('node:assert/strict')
const fs = require('node:fs')
const { pathToFileURL } = require('node:url')
const { createHash } = require('node:crypto')
const file = __dirname + '/index.html'
const evidence = process.env.EVIDENCE || __dirname + '/evidence'
const matrix = new Map()
// Always capture v2 afresh. Link an earlier file only when the entire PNG is identical.
const references = new Map()
const baseline = __dirname + '/../fuel-v1/evidence'
if (!process.env.EVIDENCE && fs.existsSync(baseline)) {
  for (const filename of fs.readdirSync(baseline).filter(name => name.endsWith('.png'))) {
    const digest = createHash('sha256').update(fs.readFileSync(baseline + '/' + filename)).digest('hex')
    references.set(digest,'../../fuel-v1/evidence/' + filename)
  }
}
const sizes = ['390-light','390-dark','320-light','320-dark']
fs.mkdirSync(evidence, {recursive:true})

async function replay(browser, width, height, theme) {
  const name = width + '-' + theme
  const page = await browser.newPage({
    viewport:{width, height}, deviceScaleFactor:1, colorScheme:theme, hasTouch:true,
    isMobile:true, reducedMotion:'reduce', offline:true
  })
  page.setDefaultTimeout(2500)
  const problems = []
  const frames = new Map(references)
  page.on('pageerror', error => problems.push(error.message))
  page.on('request', request => {
    if (/^https?:/.test(request.url())) problems.push('Network request ' + request.url())
  })
  const get = id => page.locator('#' + id)
  const tap = id => get(id).tap()
  const fixture = value => get('scenario').selectOption(value)
  const text = () => page.locator('body').innerText()
  const shot = async (state, ...expected) => {
    const body = await text()
    for (const part of expected) assert.match(body, part, state + '\n' + body)
    const overflow = await page.evaluate(() => document.documentElement.scrollWidth - innerWidth)
    assert.equal(overflow, 0, 'Horizontal overflow in ' + state)
    await capture(state)
    if (['F01-full','F02-partial','F04-missing','F05-short','F12-setup','F03-unsupported','F13-unknown'].includes(state)) {
      const report = get('report')
      const initial = await report.evaluate(el => el.scrollTop)
      await report.evaluate(el => { el.scrollTop = el.scrollHeight })
      await capture(state + '-end')
      await report.evaluate((el, top) => { el.scrollTop = top }, initial)
    }
  }
  const capture = async state => {
    const image = await page.screenshot({animations:'disabled', caret:'hide'})
    const digest = createHash('sha256').update(image).digest('hex')
    if (!frames.has(digest)) {
      const filename = name + '-' + state + '.png'
      frames.set(digest, filename)
      fs.writeFileSync(evidence + '/' + filename, image)
    }
    if (!matrix.has(state)) matrix.set(state, {})
    matrix.get(state)[name] = frames.get(digest)
    console.log(name, state)
  }
  await page.goto(pathToFileURL(file).href)
  const reset = async (value='full') => {
    await tap('reset')
    if(theme==='light') await tap('theme')
    await fixture(value)
  }
  const cost = /\$3\.47/
  const regional = [/Toronto West/i, /premium/i, /1\.70/, /Ontario survey, Dec 14, 2026/i]
  const measures = [/24\s*km/i, /2\.04\s*L/i, /8\.5/]
  const override = [/\$4\.08/, /2\.00/]
  const manual = async () => {
    await tap('edit')
    await get('price').fill('2.00')
    await tap('save')
    assert.match(await text(), override[0])
  }
  const retry = async () => {
    await tap('retry')
    await page.getByText(cost).first().waitFor()
  }
  await reset()
  await shot('F01-full',...measures,cost,...regional)
  await reset('partial')
  const partial = [/12 of 24 km/, /Partial fuel estimate/i, /1\.02\s*L/i, /8\.5/, /\$1\.73/]
  await shot('F02-partial',...partial)
  await reset('unsupported')
  await shot('F03-unsupported', /24\s*km/i,/Fuel use unavailable/i)
  assert.doesNotMatch(await text(), /\$\d|\d\s*L\b/)
  for (const id of ['edit','retry']) assert.equal(await get(id).isVisible(),false)
  assert.match(await get('tank').innerText(),/35\.7%/)
  assert.match(await get('fuelType').innerText(),/Gasoline/i)
  assert.doesNotMatch(await text(),/Premium|Diesel|Mid-Grade|Regular Unleaded/i)
  const tank = page.getByRole('button',{name:'About the last reported tank level',exact:true})
  const target = await tank.boundingBox()
  assert(target && target.width >= 44 && target.height >= 44)
  const tankReport = await text()
  await tank.tap()
  await shot('F03-tank-help', /tank/i, /9:31 AM/, /can’t tell us how many litres/)
  assert.notEqual(await text(),tankReport)
  await tap('done')
  assert.equal(await text(),tankReport)
  await tank.tap()
  await page.touchscreen.tap(5,5)
  assert.equal(await text(),tankReport)
  await tank.focus()
  await page.keyboard.press('Enter')
  assert.notEqual(await text(),tankReport)
  await page.keyboard.press('Escape')
  assert.equal(await text(),tankReport)
  await shot('F03-tank-dismissed', /35\.7%/)
  await reset('missing')
  await shot('F04-missing', ...measures)
  assert.doesNotMatch(await text(), cost)
  assert(await get('edit').isVisible())
  await tap('retry')
  await shot('F04-checking', ...measures, /checking/i)
  assert(!await get('retry').isVisible() || await get('retry').isDisabled())
  await page.getByText(cost).first().waitFor()
  await shot('F04-recovered', ...measures, cost)
  await reset('short')
  await shot('F05-short', /0\.6\s*km/i, /0\.06\s*L/i, /\$0\.10/)
  assert.doesNotMatch(await text(), /\d\s*L\s*\/\s*100/)
  await reset()
  await tap('edit')
  await shot('F06-editor')
  await get('price').fill('2.00')
  await tap('save')
  await shot('F06-manual', ...measures, ...override)
  await fixture('partial')
  assert.match(await text(), partial.at(-1))
  await fixture('full')
  await shot('F06-return',...override)
  await reset()
  await tap('edit')
  const initial = await get('price').inputValue()
  await get('price').fill('2.00')
  await shot('F07-draft')
  await tap('cancel')
  await shot('F07-cancelled',cost,...regional)
  await tap('edit')
  assert.equal(await get('price').inputValue(),initial)
  await shot('F07-reopened')
  await tap('cancel')
  await reset()
  await tap('edit')
  for (const [index,value] of ['', '0', '-1', 'letters', '100', '1.2345'].entries()) {
    await get('price').fill(value)
    await tap('save')
    assert(await get('price').isVisible())
    assert.equal(await get('price').getAttribute('aria-invalid'),'true')
    assert(await get('error').isVisible())
    await shot('F08-invalid-' + index,/Enter a price/)
  }
  await get('price').fill('2,000')
  await tap('save')
  await shot('F08-corrected',...override)
  await tap('edit')
  await get('price').fill('0.001')
  await tap('save')
  await shot('F08-small-full', /<\s*\$0\.01/)
  await reset()
  await manual()
  await tap('edit')
  await shot('F09-editor', /restore original price/i)
  await tap('restore')
  await shot('F09-restored',cost,...regional)
  await fixture('partial')
  await fixture('full')
  await shot('F09-return',cost,...regional)
  await reset('partial')
  const info = page.getByRole('button',{name:'About this fuel estimate', exact:true})
  const box = await info.boundingBox()
  assert(box && box.width>=44 && box.height>=44)
  const position = () => get('report').evaluate(el => el.scrollTop + scrollY)
  const before = await position()
  const closed = await text()
  await info.tap()
  await shot('F10-help', /both speed and fuel use/i, /survey price/i)
  assert.notEqual(await text(),closed)
  await page.touchscreen.tap(5,5)
  assert.equal(await text(),closed)
  assert.equal(await position(),before)
  await info.focus()
  await page.keyboard.press('Enter')
  assert.notEqual(await text(),closed)
  await page.keyboard.press('Escape')
  assert.equal(await text(),closed)
  assert.equal(await position(),before)
  await shot('F10-dismissed',...partial)
  await reset()
  await manual()
  await fixture('missing')
  await retry()
  await tap('reset')
  if(theme==='light') await tap('theme')
  assert.equal(await get('scenario').inputValue(),'full')
  await shot('F11-reset',cost,...regional)
  await fixture('missing')
  await shot('F11-missing',...measures)
  assert.doesNotMatch(await text(),cost)
  await reset()
  await manual()
  await fixture('setup')
  await shot('F12-setup',...measures)
  const offeredGrades = () => get('grade').locator('option').evaluateAll(options =>
    options.filter(option => option.value && !option.disabled).map(option => option.textContent))
  const gasolineGrades = ['Regular Unleaded','Mid-Grade','Premium']
  for (const action of ['cancel','save']) {
    await tap('setup')
    assert.match(await get('typeHint').innerText(),/gasoline/i)
    assert.equal(await get('grade').inputValue(),'')
    assert(await get('save').isDisabled())
    assert.deepEqual(await offeredGrades(),gasolineGrades)
    await get('area').selectOption({label:'Toronto West'})
    assert(await get('save').isDisabled())
    await shot('F12-unselected-' + action)
    await get('grade').selectOption({label:'Premium'})
    await shot('F12-editor-' + action)
    await tap(action)
    if (action === 'cancel') {
      await shot('F12-cancelled',...measures)
      assert.doesNotMatch(await text(),cost)
    }
  }
  await shot('F12-saved',...measures, cost,...regional)
  await fixture('full')
  assert.match(await text(),override[0])
  await fixture('partial')
  assert.match(await text(),partial.at(-1))
  await fixture('full')
  await tap('back')
  await shot('Nav-history', /Trip history/i)
  await tap('openTrip')
  for (const tab of ['Habits','Health','Efficiency']) {
    await page.locator('[data-tab="' + tab + '"]').tap()
    await shot('Nav-' + tab, /Trip report/i)
  }
  assert.match(await text(),override[0])
  await reset('unknown')
  await shot('F13-unknown',...measures)
  await tap('setup')
  assert.equal(await get('grade').inputValue(),'')
  assert(await get('save').isDisabled())
  assert.deepEqual(await offeredGrades(),[...gasolineGrades,'Diesel'])
  await shot('F13-unselected', /Fuel type unknown/i)
  await tap('cancel')
  await shot('F13-cancelled',...measures)
  await manual()
  await shot('F13-manual',...measures,...override)
  await tap('edit')
  await shot('F13-remove', /Remove my price/i)
  await tap('restore')
  await shot('F13-restored', ...measures)
  assert.doesNotMatch(await text(),/\$[0-9]/)
  assert(await get('setup').isVisible())
  await tap('setup')
  await get('area').selectOption({label:'Toronto West'})
  await get('grade').selectOption({label:'Diesel'})
  await shot('F13-diesel')
  await tap('save')
  await shot('F13-saved', /Toronto West/i, /Diesel/i, /1\.65/, /3\.37/, ...measures)
  for (const scenario of ['full','unsupported','missing','short','setup','unknown']) {
    await reset(scenario)
    await tap('info')
    await shot('Help-' + scenario,/About this fuel estimate/i)
    await tap('done')
    assert(!await get('tip').isVisible())
  }
  await reset('missing')
  await tap('edit')
  await shot('Missing-entry')
  await get('price').fill('0.001')
  await tap('save')
  await shot('F08-small', /<\s*\$0\.01/)
  await tap('edit')
  await shot('Missing-remove', /Remove my price/i)
  await tap('restore')
  assert(await get('retry').isVisible())
  assert.deepEqual(problems,[])
  await page.close()
}

async function main() {
  const browser = await chromium.launch({
    executablePath:process.env.CHROME || '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
  })
  try {
    const hash = () => createHash('sha256').update(fs.readFileSync(file)).digest('hex')
    const source = hash()
    console.log('Chromium', browser.version(), source)
    await Promise.all(sizes.map(size => {
      const [w,mode] = size.split('-')
      return replay(browser,Number(w),w==='390'?844:568,mode)
    }))
    assert.equal(source,hash(),'Prototype changed. Repeat the review.')
    const table = [
      '# Fuel prototype captures',
      '',
      'Offline Chromium ' + browser.version() + ' · index.html SHA-256 \`' + source + '\`',
      '',
      'Full viewports with touch enabled. Columns use 390 × 844 and 320 × 568 CSS pixels. Identical frames share a file. A link to v1 means a fresh v2 capture matched that PNG byte for byte.',
      '',
      'The browser renders native select menus outside the screenshot. The replay inspected the enabled options through the DOM in each viewport. F12 offered Regular Unleaded, Mid-Grade and Premium. F13 also offered Diesel. The grade began blank and Save was disabled in both cases.',
      '',
      '| Step | ' + sizes.join(' | ') + ' |',
      '|---|---|---|---|---|',
      ...Array.from(matrix, ([step,row]) => '| ' + step + ' | ' + sizes.map(s => '[View](' + row[s] + ')').join(' | ') + ' |'),
      ''
    ]
    fs.writeFileSync(evidence + '/README.md', table.join('\n'))
  } finally {
    await browser.close()
  }
}
main().catch(error => { console.error(error); process.exitCode = 1 })

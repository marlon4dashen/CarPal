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
  const frames = new Map()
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
    if (['A01-full','A02-context','A03-direct','A04-partial','A05-missing','A07-detail','A09-empty'].includes(state)) {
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
  const full = [/2\.04 L/,cost,/provisional/i,/019D/,/inaccurate/i]
  const help = async (id,label,step,copy) => {
    const target = page.getByRole('button',{name:label,exact:true})
    const box = await target.boundingBox()
    assert(box.width>=44 && box.height>=44)
    await tap(id)
    await shot(step, copy)
    await tap('done')
    assert(!await get('tip').isVisible())
  }
  await reset()
  await shot('A01-full',...full)
  await help('readingsInfo','About fuel readings','A01-readings',/730/)
  await reset('unsupported')
  await shot('A02-context',/35\.7%/,/Gasoline/i)
  assert(!await get('edit').isVisible())
  assert.doesNotMatch(await text(), /\$\d|\d\s*L\b|premium/i)
  await help('readingsInfo','About fuel readings','A02-help',/grade/i)
  await shot('A02-return',/35\.7%/)
  await reset('direct')
  await shot('A03-direct',/2\.04 L/,cost)
  assert.doesNotMatch(await get('report').innerText(), /provisional|019D/i)
  await tap('details')
  await shot('A03-details',/8\.5 L/)
  await reset('partial')
  await shot('A04-partial',/1\.02 L/,/1\.73/,/partial provisional/i,/12 of 24/)
  await help('info','About this estimate','A04-help',/12 of 24/)
  await shot('A04-return',/1\.02 L/)
  await reset('missing')
  await shot('A05-missing',/2\.04 L/)
  assert.doesNotMatch(await text(), /\$\d/)
  await tap('edit')
  assert(await get('save').isDisabled())
  await shot('A05-regional')
  await tap('manual')
  await get('price').fill('2.00')
  await shot('A05-manual')
  await tap('cancel')
  await shot('A05-return',/Set fuel price/i)
  await tap('edit')
  await get('area').selectOption({label:'Toronto West'})
  assert(await get('save').isDisabled())
  await get('grade').selectOption({label:'Premium'})
  await shot('A05-grade')
  await tap('save')
  await shot('A05-saved',...full)
  await reset()
  await tap('edit')
  await shot('A06-regional')
  await tap('manual')
  await get('price').fill('0')
  assert(await get('save').isDisabled())
  await shot('A06-invalid')
  await get('price').fill('2.00')
  await shot('A06-valid')
  await tap('save')
  await shot('A06-saved',/4\.08/)
  await fixture('partial')
  await shot('A06-partial',/\$2\.04/,/1\.02 L/)
  await fixture('full')
  await shot('A06-return',/4\.08/)
  await reset()
  const position = () => get('report').evaluate(el => el.scrollTop)
  const before = await position()
  await tap('info')
  await shot('A07-help',/speed/i)
  await page.touchscreen.tap(5,5)
  assert(!await get('tip').isVisible())
  await get('info').focus()
  await page.keyboard.press('Enter')
  assert(await get('tip').isVisible())
  await page.keyboard.press('Escape')
  assert(!await get('tip').isVisible())
  assert.equal(await position(),before)
  await tap('details')
  await shot('A07-detail',/8\.5 L/,/1\.700/)
  await tap('details')
  await shot('A07-collapse',...full)
  await help('readingsInfo','About fuel readings','A07-readings',/730/)
  await reset()
  let downloads=0
  page.on('download',()=>downloads++)
  await tap('export')
  await shot('A08-picker',/CarPal-Fuel.json/)
  await tap('close')
  await shot('A08-cancel',...full)
  assert.equal(downloads,0)
  await tap('export')
  const [download] = await Promise.all([page.waitForEvent('download'),tap('download')])
  assert.equal(download.suggestedFilename(),'CarPal-Fuel.json')
  const json = JSON.parse(fs.readFileSync(await download.path()))
  const samples = Array.from({length:181},(_,i)=>({
    elapsedSeconds:10*i,speedKmh:48,rpm:1600,airflowGramsPerSecond:12.1,
    raw019D:i%30<11?42:41, gramsPerSecond:(i%30<11?42:41)*0.02
  }))
  assert.deepEqual(json, {simulated:true,provisional:true,source:'019D',litres:2.04,coveredKm:24,
    fuelType:'Gasoline',raw0151:1,assumedGramsPerLitre:730,samples,tank:{raw012F:91,percent:35.7,elapsedSeconds:1740}})
  if(name==='390-dark') await download.saveAs(evidence+'/CarPal-Fuel.json')
  await shot('A08-saved',...full)
  await reset('empty')
  await shot('A09-empty',/no fuel readings/i)
  assert(!await get('export').isVisible())
  assert(!await get('readings').isVisible())
  await reset()
  await shot('A09-reset',...full)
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
      'Full viewports with touch enabled. Columns use 390 × 844 and 320 × 568 CSS pixels. Identical frames share a file.',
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

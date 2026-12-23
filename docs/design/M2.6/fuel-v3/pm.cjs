// Supplement check.cjs with independent calculations for the unthinned example files.
const { chromium } = require('playwright-core')
const assert = require('node:assert/strict')
const { readFileSync } = require('node:fs')
const { pathToFileURL } = require('node:url')

async function checkExample(page, scenario, count, source) {
  await page.selectOption('#scenario', scenario)
  await page.click('#export')
  const [download] = await Promise.all([page.waitForEvent('download'), page.click('#download')])
  const data = JSON.parse(readFileSync(await download.path()))
  assert.equal(data.source, source)
  assert.equal(data.samples.length, 181)
  const hasRate = sample => Number.isFinite(sample.raw019D) || Number.isFinite(sample.litresPerHour)
  assert.equal(data.samples.filter(hasRate).length, count)
  assert.equal(data.raw0151, 1)
  if (data.tank) assert.equal(Number((data.tank.raw012F * 100 / 255).toFixed(1)), data.tank.percent)
  if (!source) {
    assert.equal(data.litres, null)
    assert.equal(data.coveredKm, null)
    return
  }
  const rate = sample => {
    if (source === '015E') return sample.litresPerHour / 3600
    assert(Number.isInteger(sample.raw019D))
    assert.equal(sample.gramsPerSecond, sample.raw019D * 0.02)
    return sample.gramsPerSecond / 730
  }
  let litres = 0
  let km = 0
  for (let index = 1; index < data.samples.length; index++) {
    const previous = data.samples[index - 1]
    const sample = data.samples[index]
    if (!hasRate(previous) || !hasRate(sample)) continue
    const seconds = sample.elapsedSeconds - previous.elapsedSeconds
    assert(seconds > 0 && seconds <= 10)
    litres += (rate(previous) + rate(sample)) * seconds / 2
    km += (previous.speedKmh + sample.speedKmh) * seconds / 7200
  }
  assert.equal(Number(litres.toFixed(2)), data.litres)
  assert.equal(Number(km.toFixed(2)), data.coveredKm)
  const metrics = await page.innerText('#metrics')
  assert(metrics.includes(litres.toFixed(2) + ' L'))
  assert(metrics.includes('$' + (litres * 1.70).toFixed(2)))
  console.log(scenario, count, litres.toFixed(2), km.toFixed(2))
}

async function main() {
  const browser = await chromium.launch({
    executablePath: process.env.CHROME || '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
  })
  try {
    const page = await browser.newPage({ offline: true, viewport: { width: 390, height: 844 } })
    page.setDefaultTimeout(3000)
    await page.goto(pathToFileURL(__dirname + '/index.html').href)
    await checkExample(page, 'full', 181, '019D')
    await checkExample(page, 'partial', 91, '019D')
    await checkExample(page, 'direct', 181, '015E')
    await checkExample(page, 'unsupported', 0, null)
  } finally {
    await browser.close()
  }
}
main().catch(error => { console.error(error); process.exitCode = 1 })

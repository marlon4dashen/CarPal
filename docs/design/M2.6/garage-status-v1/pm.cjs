const { chromium } = require('playwright-core')
const assert = require('node:assert/strict')
const { pathToFileURL } = require('node:url')
;(async () => {
  const browser = await chromium.launch({
    executablePath:
      process.env.CHROME ||
      '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
    headless: true,
  })
  try {
    const page = await browser.newPage({
      viewport: { width: 390, height: 844 },
    })
    page.setDefaultTimeout(1700)
    const errors = []
    page.on('pageerror', (e) => errors.push(String(e)))
    const open = async (id) =>
      page.goto(pathToFileURL(__dirname + '/index.html').href + '?state=' + id)
    const body = () => page.locator('#device').innerText()
    const check = async (...patterns) => {
      const s = await body()
      for (const p of patterns) assert.match(s, p)
    }
    const rows = [
      ...require('node:fs')
        .readFileSync(__dirname + '/workflows.md', 'utf8')
        .matchAll(/^\| \[(\w+)\]\(index.html\?state=(\w+)\)/gm),
    ]
    const tap = async (id) =>
      page
        .locator('[data-id="' + id + '"]:visible')
        .last()
        .click()
    const steps = async (...ids) => {
      for (const id of ids) await tap(id)
    }
    const no = async (p) => assert.doesNotMatch(await body(), p)
    const loaded = async () => {
      await check(/Checking weather/)
      await page
        .getByText(/Partly cloudy/i)
        .first()
        .waitFor({ timeout: 3000 })
    }
    assert.equal(rows.length, 23)
    for (const [, id, state] of rows) {
      await open(state)
      switch (id) {
        case 'G01':
          await check(/62%/, /82,416 km/, /18\s*°/, /partly cloudy/i)
          break
        case 'G02':
          await check(/Dec 10/, /62%/)
          break
        case 'G03':
          await check(/No saved car readings/)
          assert.equal(await page.locator('meter').count(), 0)
          break
        case 'G04':
          await steps('cars', 'c1')
          await check(/54,920 km/, /manually/)
          await no(/62%/)
          await steps('cars', 'c2')
          await check(/75%/)
          await steps('cars', 'c0')
          await check(/62%/)
          break
        case 'G05':
          await tap('readInfo')
          await check(/About car readings/, /scan/)
          await tap('close')
          await no(/About car readings/)
          break
        case 'G06':
          await page.locator('.hero img').click()
          await no(/Systems/)
          await tap('inspect')
          await check(/Systems/)
          await steps('inspect', 'actions', 'history', 'week')
          await check(/Driving insights/)
          await steps('history', 'garage')
          await check(/Garage/)
          break
        case 'L01':
          await tap('weather')
          await check(/approximate location/)
          await tap('close')
          await check(/Set up/)
          break
        case 'L02':
          await steps('weather', 'consent', 'allow')
          await loaded()
          break
        case 'L03':
          await open('L02')
          await steps('weather', 'consent', 'deny')
          await check(/Location access is off/)
          await steps('weather', 'os', 'allow')
          await loaded()
          break
        case 'L04':
          await tap('weather')
          await loaded()
          break
        case 'L05':
          await steps('weather', 'off')
          await check(/Set up/)
          await no(/Partly cloudy/)
          break
        case 'L06': {
          const target = 'https://weatherkit.apple.com/legal-attribution.html'
          assert.equal(
            await page.locator('main a').getAttribute('href'),
            target
          )
          await page
            .context()
            .route(target, (route) =>
              route.fulfill({
                contentType: 'text/html',
                body: 'Mock attribution',
              })
            )
          const [tab] = await Promise.all([
            page.waitForEvent('popup'),
            page.locator('main a').click(),
          ])
          await tab.waitForURL(target)
          await tab.close()
          await check(/Garage/, /Partly cloudy/)
          break
        }
        case 'W01':
          await check(/84 km/, /8\.40/, /13\.44/)
          await no(/provisional/i)
          break
        case 'W02':
          await check(/5\.60/, /8\.96/, /partial/i)
          await tap('estimate')
          await check(/2 of 3 drives/)
          await tap('close')
          break
        case 'W03':
          await check(/8\.40/, /Cost unavailable/)
          await no(/13\.44/)
          break
        case 'W04':
          await check(/Finished drives/)
          await no(/Est. cost/)
          break
        case 'W05':
          await check(/84 km/, /No fuel readings/)
          await no(/Est. cost/)
          break
        case 'W06':
          await tap('estimate')
          await check(/Passenger/, /price/)
          await tap('close')
          await check(/13\.44/)
          break
        case 'W07':
          await steps('trip10', 'eff')
          await check(/No fuel readings/, /12 km/)
          await steps('close', 'history')
          await check(/Trip History/)
          break
        case 'W08':
        case 'W09':
          await check(/8\.40/, /13\.44/, /provisional/i, /inaccurate/)
          break
        case 'W10':
          await tap('price')
          await page.fill('#amount', '1.75')
          await tap('close')
          await check(/13\.44/)
          await tap('price')
          await page.fill('#amount', '0')
          await tap('save')
          assert.ok(await page.isVisible('#amount'))
          await page.fill('#amount', '1.75')
          await tap('save')
          await check(/14\.70/, /8\.40/)
          break
        case 'A01':
          await steps(
            'readInfo',
            'close',
            'actions',
            'history',
            'week',
            'estimate',
            'close'
          )
          await check(/13\.44/)
          break
        default:
          throw Error(id)
      }
      console.log(id, 'checked')
    }
    assert.deepEqual(errors, [])
  } finally {
    await browser.close()
  }
})()

const {chromium}=require("playwright-core"), fs=require('fs'),assert=require('node:assert/strict')
const file=require("node:url").pathToFileURL(__dirname+"/index.html").href
;(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME||'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'})
 try{
 const page=await browser.newPage({viewport:{width:1100,height:960}})
 const dir=process.env.EVIDENCE||__dirname+'/evidence'
 fs.mkdirSync(dir,{recursive:true})
 const click=id=>page.locator('[data-id="'+id+'"]:visible').click()
 const check=async t=>assert((await page.locator('#device').innerText()).includes(t),t)
 const start=id=>page.goto(file+'?state='+id)
 const snap=async id=>{
 const [x,y]=await page.locator('main').evaluate(el=>[el.scrollWidth-el.clientWidth,el.scrollHeight-el.clientHeight]);assert(x<=1,id);if(y)console.log(id,y,'scroll')
 await page.locator('#device').screenshot({path:dir+'/'+id+'.png'})
 }
 for(const id of 'G01 G02 G03 L01 L03 L04 W01 W02 W03 W04 W05 W08 W09 A01'.split(' ')){await start(id);await snap(id)}
 await start('G01');await page.check('#compact');await page.check('#light');await snap('compact')
 await click('readInfo');await snap('G05');await click('close')
 await click('cars');await snap('picker');await click('c1');await snap('manual');await click('cars');await click('c2');await snap('demo');await click('cars');await click('c0');await check('62%')
 await click('inspect');await snap('inspect');await click('inspect');await click('actions');await snap('menu');await click('history');await snap('history');await click('trip10');await snap('report');await click('eff');await snap('eff');await click('close');await click('history');await click('week');await snap('week-light')
 await click('habits');await snap('habits');await click('close');await click('estimate');await snap('W06');await click('close');await page.click('summary');await snap('details')
 await click('price');await page.fill('#amount','1.75');await snap('W10');await click('close');await check('$13.44');await click('price');await page.fill('#amount','1.75');await click('save');await check('$14.70');await snap('saved')
 await start('L01');await click('weather');await snap('consent');await click('close');await check('Set up');await click('weather');await click('consent');await snap('permission');await click('deny');await click('weather');await snap('denied');await click('os');await snap('settings');await click('allow');await snap('loading');await page.waitForTimeout(1400);await check('18 °C');await click('weather');await snap('L05');await click('off');await check('Set up')
 await start('L02');await click('weather');await click('consent');await click('allow');await check('Checking weather');await page.waitForTimeout(1400);await check('18 °C')
 await start('L04');await click('weather');await check('Checking weather');await page.waitForTimeout(1400);await check('18 °C')
 await start('W02');await click('estimate');await snap('partial-info');await click('close');await check('$8.96')
 await start('A01');await page.locator('main').evaluate(el=>el.scrollTop=el.scrollHeight);await snap('large-bottom');await click('readInfo');await snap('large-info');await click('close');await click('actions');await click('history');await click('week');await snap('large-week');await click('estimate');await snap('large-estimate')
 await page.click('#reset');await check('62%')
 console.log("passed")
 }finally{await browser.close()}
})()

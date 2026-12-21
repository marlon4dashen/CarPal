const {chromium}=require('playwright-core'),assert=require('assert')
;(async()=>{let b=await chromium.launch({executablePath:'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'});try{
let p=await b.newPage({viewport:{width:390,height:844}});p.setDefaultTimeout(2500)
await p.goto(require('url').pathToFileURL(__dirname+'/index.html').href)
let tap=t=>p.getByRole('button',{name:t}).first().click(),sc=t=>p.selectOption('#sc',{label:t}),shot=async(n,...w)=>{let s=await p.locator('body').innerText();for(let v of w)assert(s.includes(v),s);assert(await p.evaluate(()=>document.documentElement.scrollWidth<=innerWidth));await p.screenshot({path:__dirname+'/actual/'+n+'.png',fullPage:true});console.log(n)},letter=()=>p.locator('main').innerText(),back=()=>tap('Back'),details=()=>p.locator('summary').click(),archive=async()=>{await tap(/Driving insights/);await p.locator('.stamp').click()}
await shot('01a');await tap('Dismiss');await shot('01');await tap(/Driving insights/);await shot('02a','Unread');await p.locator('.stamp').click();await shot('02','10 minutes');let original=await letter()
await tap('Reset');await tap(/Read letter/);assert.equal(original,await letter());await back();await shot('03');assert(!(await letter()).includes('Read letter'))
await tap('Notification');await shot('04a');await tap(/weekly letter/);assert.equal(original,await letter());await shot('04');await back();await archive();await details();await shot('05','38 / 12');await details();await tap('Save for');await back();await p.locator('.stamp').click();await shot('06','Saved for');await tap('Saved for');assert.equal(original,await letter())
await sc('Fuel');await tap('Read letter');await details();await shot('07','64 cents','0.12 L');await tap('Save for');await tap('Reset');await shot('10','NEW LETTER');await tap('Read letter');assert.equal(original,await letter())
for(let [n,v,t] of [['08','Quiet','42 km'],['09','Limited','too little']]){await sc(v);await archive();await shot(n,t);assert(!await p.locator('#keep').count())}
await tap('Reset');await tap('Light');await p.setViewportSize({width:320,height:1050});let key=k=>p.keyboard.press(k)
await p.locator('#reset').focus();await key('Tab');await key('Enter');await shot('11a','10 minutes');await p.locator('summary').focus();await key('Enter');await key('Tab');await key('Enter');await shot('11','middle trip');await key('Escape');await key('Shift+Tab');await p.getByRole('button',{name:'Back'}).focus();await key('Enter');await shot('11b','Garage')
}finally{await b.close()}})()

const {chromium}=require('playwright-core'),assert=require('node:assert/strict')
const {pathToFileURL}=require('node:url')
;(async()=>{
 const b=await chromium.launch({channel:'chrome',args:['--no-sandbox']})
 try{
 await Promise.all(['light','dark'].map(async colorScheme=>{
 const width=colorScheme==='light'?390:320
 const p=await b.newPage({viewport:{width,height:width===390?844:640},colorScheme})
 await p.clock.install()
 await p.goto(pathToFileURL(__dirname+'/index.html').href)
 if(width===320)await p.addStyleTag({content:'html{font-size:125%}'})
 const snap=async name=>{
 assert(await p.evaluate(()=>document.documentElement.scrollWidth<=innerWidth))
 await p.screenshot({path:__dirname+'/ux/'+colorScheme+'-'+name+'.png'})}
 const click=t=>p.getByText(t,{exact:true}).click()
 const info=p.getByRole('button',{name:'How to compare dashboard range'})
 await snap('ready')
 await info.click();await snap('help');await click('Done')
 for(const state of ['Reply','No data','Unreadable','Declined','Timeout','Disconnected','Moving','Speed unknown','Other car','Stopped','Standard']){
 await p.selectOption('select',['Stopped','Standard'].includes(state)?'Reply':state)
 if(!['Other car','Standard'].includes(state))await p.getByRole('switch').click()
 await click('Start scan')
 if(state==='Stopped'){await snap('progress');await click('Stop')}
 await p.clock.fastForward(2100)
 await snap(state.replaceAll(' ','-'))
 if(state==='Reply'){
 await info.click();await snap('result-help');await click('Done')
 assert(await info.evaluate(el=>document.activeElement===el))
 await click('All readings');await snap('readings');await click('Hide readings')
 await p.evaluate(()=>scrollTo(0,document.body.scrollHeight));await snap('retry')
 await click('Export scan');await snap('export');await click('Cancel')
 }
 if(state==='Stopped'){
 await click('Scan again');await p.clock.fastForward(2100)
 assert(await p.getByRole('switch').isChecked())
 await snap('retried')
 }
 }
 }))
 }finally{await b.close()}
})()

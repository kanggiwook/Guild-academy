// node tools/verify-camera.cjs <url> [optional screenshot directory]
const {chromium}=require('playwright');
const {existsSync}=require('node:fs');
const assert=require('node:assert/strict');
(async()=>{
  const browser=await chromium.launch({executablePath:process.env.CHROMIUM_PATH||(existsSync('/usr/bin/chromium')?'/usr/bin/chromium':undefined)});
  try{
    const page=await browser.newPage({viewport:{width:1440,height:1120}});
    const errors=[];
    page.on('pageerror',e=>{if(!errors.length)console.error(e.stack.slice(0,350));errors.push(e.message)});
    const shot=async name=>{
      if(process.argv[3])await page.screenshot({path:process.argv[3]+'/'+name+'.png',fullPage:true});
    };
    const click=s=>page.locator(s).first().click();
    const camera=async()=>page.evaluate(()=>new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(()=>resolve(FieldCamera.view)))));
    page.setDefaultTimeout(6500);
    await page.goto(process.argv[2]);
    await click('#start');await click('#found');
    await page.evaluate(()=>{seed=100;applicants=Students.generate(seed);selected=[11,0,2];renderCandidates()});
    await click('#admit');await click('#guild');await click('#acceptJob');await click('[data-node="0"]');
    await page.selectOption('#maneuver','kite');
    const start=await camera();
    assert.equal(start.w,600);assert.equal(start.h,400);
    assert.deepEqual(await page.evaluate(()=>[layout.width,layout.height]),[2400,1600]);
    await shot('Orders');
    const bounds=await page.locator('.picture canvas').boundingBox();
    const point=(x,y)=>[bounds.x+x*bounds.width/600,bounds.y+y*bounds.height/400];
    await page.mouse.click(...point(470,310));
    const jumped=await camera();
    assert.ok(jumped.x<100&&jumped.y<70);
    assert.equal(await page.locator('#cameraMode').textContent(),'자유 시점');
    await page.mouse.move(...point(355,208));await page.mouse.down();
    await page.mouse.move(...point(211,125),{steps:5});await page.mouse.up();
    const panned=await camera();
    assert.ok(panned.x>jumped.x+130&&panned.y>jumped.y+70);
    await click('#zoomOut');assert.equal((await camera()).w,750);
    await click('#zoomIn');await click('#zoomIn');assert.equal((await camera()).w,480);
    await click('#zoomOut');
    await page.keyboard.press('d');
    assert.ok((await camera()).x>panned.x);
    await page.keyboard.press('f');assert.deepEqual(await camera(),start);
    await click('#next');
    const total=await page.evaluate(()=>{paused=true;tick=0;return battle.frames.length});
    const viewAt=async n=>{
      await page.evaluate(v=>{tick=v},n);
      return camera();
    };
    const first=await viewAt(0);
    let travelled=0;
    for(let i=5;i<total-1;i+=12){
      const v=await viewAt(i);
      const u=await page.evaluate(()=>battle.frames[Math.floor(tick)][0]);
      assert.ok(v.x>=0&&v.x+v.w<=2400&&v.y>=0&&v.y+v.h<=1600);
      if(u.hp)assert.ok(u.x>=v.x&&u.x<=v.x+v.w&&u.y>=v.y&&u.y<=v.y+v.h);
      travelled=Math.max(travelled,Math.hypot(v.x-first.x,v.y-first.y));
    }
    assert.ok(travelled>450,'camera should leave the deployment area');
    const moment=await page.evaluate(()=>battle.frames.findIndex(f=>f[0].intent==='거리 확보'));
    const n=moment>0?moment+2:Math.floor(total/2);
    const view=await viewAt(n);
    await shot('Kite');
    await click('[data-follow=vet]');await camera();
    assert.equal(await page.locator('#cameraMode').textContent(),'동행 추적');
    await click('[data-follow=leon]');await click('[data-follow=auto]');
    assert.deepEqual(await camera(),view);
    await page.setViewportSize({width:390,height:844});
    assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth));
    await shot('Mobile');
    await page.setViewportSize({width:1440,height:1120});
    await click('#skip');await shot('Report');
    assert.ok(await page.evaluate(()=>records[0].options.wide&&records[0].options.maneuver==='kite'));
    await click('#replay');await page.evaluate(()=>{paused=true});
    assert.deepEqual(await viewAt(n),view);
    assert.deepEqual(errors,[]);
    console.log('PASS manual pan, minimap, zoom, WASD/F, tracking, mobile, doctrine, replay. View displaced',Math.round(travelled));
  }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});

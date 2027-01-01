// Headless temporary campaign. Optionally save gameplay captures to a directory.
const {chromium}=require('playwright');
const assert=require('node:assert/strict');
const {existsSync}=require('node:fs');
(async()=>{
  const browser=await chromium.launch({executablePath:process.env.CHROMIUM_PATH||(existsSync('/usr/bin/chromium')?'/usr/bin/chromium':undefined)});
  try{
    const p=await browser.newPage({viewport:{width:1440,height:1040}});
    const errors=[];
    p.setDefaultTimeout(6000);
    p.on('pageerror',e=>{if(!errors.length)console.error(e.stack.slice(0,400));errors.push(e.message)});
    const at=s=>p.locator(s).first(), click=s=>at(s).click();
    const shot=async name=>{
      if(!process.argv[3])return;
      await p.waitForTimeout(180);
      await p.screenshot({path:process.argv[3]+'/'+name+'.png',fullPage:true});
    };
    const state=()=>p.evaluate(()=>school.year);
    await p.goto(process.argv[2]);
    await click('#start');await click('#found');
    await p.evaluate(()=>{
      seed=905;applicants=Students.generate(seed);
      selected=Students.keys.slice(0,3).map(k=>applicants.find(s=>s.best===k&&s.cost<=100).id);
      renderCandidates();
    });
    await click('#admit');await click('#guild');
    await shot('Guild');
    await click('[data-job="3"]');await click('[data-mentor="archer"]');
    await click('[data-job="1"]');await click('[data-mentor="guard"]');
    await click('#acceptJob');await shot('Route');
    const trip=(await state()).trip, id=trip.id;
    const before=(await state()).people[id];
    await p.reload();await click('#continue');
    assert.deepEqual((await state()).trip,trip);
    await click('[data-node="0"]');
    await shot('Field');
    const first=await p.evaluate(()=>playOptions.arenaSeed);
    await click('#next');
    assert.ok((await state()).trip.engaged);
    await p.reload();await click('#continue');
    assert.equal(await p.evaluate(()=>battle.arena.seed),first);
    await p.evaluate(()=>{paused=true;tick=Math.min(60,battle.frames.length-2)});
    await shot('Fight');
    await click('#skip');await shot('Outcome');
    assert.equal((await state()).trip.wins,1);
    const saved=await state();
    await click('#replay');await click('#skip');
    assert.deepEqual(await state(),saved);
    await click('#new');await shot('Branch');
    await p.setViewportSize({width:390,height:844});await shot('Phone');
    assert.ok(await p.evaluate(()=>document.documentElement.scrollWidth<=innerWidth));
    await p.setViewportSize({width:1440,height:1040});
    let last;
    for(let i=0;i<6&&!await at('#settle').count();i++){
      const next=await p.evaluate(()=>{
        const t=school.year.trip,choices=Expedition.available(t);
        return choices.find(i=>t.nodes[i].kind==='cache')??choices[0];
      });
      await click('[data-route="'+next+'"]');
      if(await at('#campus').isVisible()){
        assert.notEqual(await p.evaluate(()=>playOptions.arenaSeed),first);
        assert.ok(await p.evaluate(()=>playOptions.known.includes('chain')));
        await shot('Boss');await click('#next');await click('#skip');
        last=await p.evaluate(()=>({frames:battle.frames,events:battle.events}));
        await click('#new');
      }
    }
    const done=await state();
    assert.equal(done.trip.status,'cleared');
    const bank=await p.evaluate(()=>school.career.gold);
    await click('#settle');await shot('Loot');await click('#reportOk');
    const y=await state();
    assert.equal(y.week,1);assert.ok(!y.trip);
    assert.equal(y.people[id].history[0].what,'길드 의뢰');
    assert.equal(y.people[id].learning.lastRoom,done.trip.battles);
    assert.equal(y.people[id].exams.length,0);
    assert.ok(y.people[id].fatigue>before.fatigue);
    assert.ok(await p.evaluate(()=>school.career.world.tick===1));
    assert.ok(await p.evaluate(()=>school.career.gold)>bank);
    await click('[data-field]');await click('#book');await click('[data-load="0"]');
    await click('#skip');
    assert.deepEqual(await p.evaluate(()=>({frames:battle.frames,events:battle.events})),last);
    assert.deepEqual(await state(),y);await click('#new');
    await click('#next');await click('#skip');
    const mock=await p.evaluate(()=>battle.arena.seed);
    await click('#change');await click('#next');
    assert.notEqual(await p.evaluate(()=>battle.arena.seed),mock);
    await click('#skip');
    assert.deepEqual((await state()).people[id].learning,y.people[id].learning);
    assert.deepEqual(errors,[]);
    console.log('PASS board, branching, saved path, victory, 1 week, training, replay, terrain rotation and mobile');
  }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});

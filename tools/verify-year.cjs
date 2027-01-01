// Run two full school years with a fresh browser profile. Never use a player's save.
const assert = require('node:assert/strict');
const { chromium }=require('playwright');
const { existsSync }=require('node:fs');
(async()=>{
  const executablePath=process.env.CHROMIUM_PATH||(existsSync('/usr/bin/chromium')?'/usr/bin/chromium':undefined);
  const browser=await chromium.launch({executablePath});
  try {
    const page=await browser.newPage({viewport:{width:1400,height:890}});
    const errors=[];
    page.on('pageerror',e=>errors.push(e.message));
    page.setDefaultTimeout(4500);
    await page.goto(process.argv[2]);
    const click=s=>page.locator(s).first().click();
    async function admit(seed){
      await page.evaluate(value=>{seed=value;applicants=Students.generate(seed);renderCandidates()},seed);
      await page.selectOption('#sort','cost');
      for(let i=0;i<3;i++)await page.locator('.candidate').nth(i).click();
      await click('#admit');
    }
    await click('#start');await click('#found');
    await admit(919);
    await click('[data-field]');await click('#catalog');
    const skills=await page.evaluate(()=>{
      for(const s of Engine.skills){
        inspectSkill(s.id);
        for(const ms of [0,320,650,778,870,960,1200,1600])drawDemo(demoStart+ms);
      }
      return Engine.skills.length;
    });
    assert.equal(skills,230);
    await click('#close');await click('#home');
    for(let year=1;year<=2;year++){
      for(let q=0;q<4;q++){
        while(await page.locator('#four').count()){
          await click('#four');
          const choice=page.locator('.decision:enabled');
          if(await choice.count()){
            if(!q && year===1 && !await page.evaluate(()=>school.year.choices.length)){
              const before=await page.evaluate(()=>school.year.pending);
              await page.reload();await click('#continue');await click('#chooseEvent');
              assert.deepEqual(await page.evaluate(()=>school.year.pending),before);
            }
            await choice.first().click();await click('#ack');
          }
        }
        assert.equal(await page.evaluate(()=>school.year.week),q*13+12);
        for(let n=0;n<3;n++){
          await click('#examine');
          for(let attempt=0;attempt<6;attempt++){
            // Plan using only this pupil's acquired skills and actual regional bonuses.
            if(attempt && !await page.locator('#assist').isChecked())await click('#assist');
            const build=await page.evaluate(()=>{
              const known=school.year.people[student.id].learning.known.map(id=>skillById[id]);
              for(const stance of ['standard','front','rear']){
                for(const skill of known.filter(s=>s.group===choice)){
                  for(const spell of [null,...known.filter(s=>s.group==='magic')]){
                    const spellId=spell?.id??equipped.magic;
                    const opt={...playOptions,stance};
                    if(Engine.simulate(stats,choice,'guard',[skill.id,spellId],'normal',opt).success)
                      return {stance,id:skill.id,spell:spellId};
                  }
                }
              }
            });
            if(build){
              await page.selectOption('#stance',build.stance);
              for(const id of [build.id,build.spell].filter(Boolean)){
                await click('#catalog');await page.evaluate(id=>inspectSkill(id),id);await click('#equip');
              }
            }
            await click('#next');await click('#skip');
            assert.ok(await page.evaluate(()=>battle.casts.every(c=>playOptions.known.includes(c.skill))));
            if(await page.evaluate(()=>battle.success))break;
            await click('#change');
          }
          assert.equal(await page.evaluate(()=>battle?.success),true);
          await click('#home');
        }
        await click('#examine');
        assert.deepEqual(errors,[]);
        console.log('PASS',year,'기',q+1,'학기');
      }
      await click('[data-role="royal"]');
      await page.reload();await click('#continue');
      assert.equal(await page.locator('[data-role="royal"]').count(),1);
      await click('[data-role="royal"]');
      await click(year===1?'[data-role="north"]':'[data-role="teacher"]');
      await click('#ledger');
      assert.equal(await page.locator('[data-alum]').count(),3*year);
      await click('#close');
      await click('#nextYear');await admit(919+year);
    }
    const c=await page.evaluate(()=>school.career);
    assert.equal(c.world.tick,104);
    assert.ok(c.world.news.length>30);
    assert.equal(c.cohort,3);assert.equal(c.supply,4);
    assert.ok(c.alumni.slice(0,3).every(a=>a.log.length>=5));
    assert.ok(c.alumni.some(a=>a.role==='teacher'));
    await click('#ledger');await click('[data-alum]');await click('[data-hire="hero"]');await click('#close');
    await click('[data-field]');await page.selectOption('#escort',{index:1});
    await click('#next');await click('#skip');await click('#home');
    assert.deepEqual(errors,[]);
    console.log('PASS 230 skills, 104 weeks, 24 exams, 6 alumni, independence, third intake and alumni escort');
  } finally {await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});

'use strict';
// Run against the served game or a single-file build in a fresh Chromium context.
const assert = require('node:assert/strict');
const { chromium } = require('playwright');
const { existsSync } = require('node:fs');
const url = process.argv[2];
if (!url) {
  console.error('Usage: node tools/verify-intake.cjs <url>');
  process.exit(2);
}

const classKey = 'guild-academy.class.1';
const logKey = 'guild-academy.records.1';
const legacy = {
  name: '이전 기수', key: 1700000000048, active: 47, ids: [47, 1, 0],
  training: {
    47: { choice: 'bow', plan: ['sword', 'bow'], tactic: 'front', difficulty: 'hard',
      equipped: { sword: 'rush', spear: 'hook', bow: 'hunter', magic: 'wildfire' }, attempts: 0, wins: 0 },
    1: { choice: 'spear', plan: ['spear'], tactic: 'guard', difficulty: 'normal',
      equipped: { sword: 'cleave', spear: 'sweep', bow: 'rain', magic: 'chain' }, attempts: 0, wins: 0 },
    0: { choice: 'sword', plan: Array(4).fill('sword'), tactic: 'guard', difficulty: 'normal',
      equipped: { sword: 'cleave', spear: 'sweep', bow: 'rain', magic: 'chain' }, attempts: 1, wins: 1 }
  }
};
const oldResult = { school: legacy.key, student: 0, plan: legacy.training[0].plan,
  weapon: 'sword', tactic: 'guard', loadout: ['cleave', 'chain'], difficulty: 'normal' };

async function main() {
  const executablePath = process.env.CHROMIUM_PATH ||
    (existsSync('/usr/bin/chromium') ? '/usr/bin/chromium' : undefined);
  const browser = await chromium.launch({ executablePath, args: ['--no-sandbox'] });
  const errors = [];
  let phase = 'start';
  try {
    const page = await browser.newPage({ viewport: { width: 1440, height: 900 } });
    page.setDefaultTimeout(6000);
    page.on('pageerror', e => errors.push(e.stack || e.message));
    page.on('response', r => {
      if (r.status() >= 400 && !r.url().endsWith('/favicon.ico')) {
        errors.push(r.status() + ' ' + r.url().slice(0, 150));
      }
    });
    const at = selector => page.locator(selector);
    const click = selector => at(selector).click();
    const read = key => page.evaluate(k => JSON.parse(localStorage.getItem(k)), key);
    const state = () => page.evaluate(() => ({
      id: student.id, plan, choice, tactic, difficulty, equipped, stats
    }));
    const selectStudent = id => click('#classList [data-student="' + id + '"]');
    const weapon = key => click('#weaponList [data-weapon="' + key + '"]');
    const step = name => {
      assert.deepEqual(errors, [], 'Browser errors in ' + phase + ': ' + errors.join('\n'));
      console.log('✓ ' + phase);
      phase = name;
    };

    await page.goto(url, { waitUntil: 'load', timeout: 20000 });
    await page.evaluate(({ classKey, logKey, legacy, oldResult }) => {
      localStorage.setItem(classKey, JSON.stringify(legacy));
      localStorage.setItem(logKey, JSON.stringify([oldResult]));
    }, { classKey, logKey, legacy, oldResult });
    step('48-student save compatibility');
    await page.reload();
    await click('#continue');
    await click('[data-field="47"]');
    assert.equal(await at('#studentName').innerText(), '소피');
    const sophie = await state();
    assert.equal(Object.keys(sophie.stats).length,8);
    assert.equal(Object.keys(sophie.equipped).length,9);
    const original=(data,keys)=>Object.fromEntries(keys.map(k=>[k,data[k]]));
    assert.equal(sophie.equipped.magic,null);
    assert.equal(sophie.equipped.bow,'rain');
    assert.equal(sophie.equipped.sword,'cleave');
    assert.deepEqual(original(sophie.stats,['sword','spear','bow']),{ sword: 8.5, spear: 8, bow: 14.4 });
    assert.deepEqual(original(sophie,['id','choice','plan','tactic','difficulty']),
      { id:47, choice:'bow', plan:['sword','bow'], tactic:'front', difficulty:'hard' });
    await selectStudent(1);
    assert.equal(await at('#studentName').innerText(), '리아');
    assert.deepEqual((await state()).plan, ['spear']);
    await selectStudent(47);
    assert.deepEqual(await state(), sophie);
    const restored = await read(classKey);
    for (const k of ['key', 'ids', 'active', 'name']) assert.deepEqual(restored[k], legacy[k]);
    assert.equal(restored.training[0].wins, 1);
    assert.equal(restored.training[0].attempts, 1);
    assert.deepEqual(await read(logKey), [oldResult]);

    step('9 pages / 72 distinct candidates');
    await click('#campus .brand');
    await click('#start');
    await at('#academyName').fill('새벽 이슬');
    await click('#found');
    const firstRoll = await page.evaluate(() => applicants);
    await at('[data-scout]').first().click();
    assert.equal(await at('.attrGrid .line').count(),16);
    assert.equal(await at('#content .grades > div').count(),8);
    assert.doesNotMatch(await at('#content').innerText(),/[SABC] 확인|유망 추정|보통 추정/);
    await click('#close');
    await click('#totalApplicants');
    await click('[data-try="bow"]');
    await click('[data-action="attack"]');
    await click('#afterBatch');
    assert.equal(await at('#displayName').innerText(),firstRoll[12].name);
    await click('#close');
    await click('#candidates [data-id="0"]');
    await click('#reroll');
    await click('#close');
    assert.deepEqual(await page.evaluate(()=>applicants),firstRoll);
    await click('#reroll');
    await click('#confirmRoll');
    const nextRoll = await page.evaluate(() => applicants);
    assert.notDeepEqual(firstRoll.map(s=>s.name), nextRoll.map(s=>s.name));
    assert.notDeepEqual(firstRoll.map(s=>s.look), nextRoll.map(s=>s.look));
    assert.equal(await at('#chosen [data-id]').count(),0);
    const cards = [];
    for (let n = 1; n <= 9; n++) {
      assert.equal((await at('#pageNo').innerText()).replace(/\s+/g, ''), n + '/9');
      assert.equal(await at('#prevPage').isDisabled(), n === 1);
      assert.equal(await at('#nextPage').isDisabled(), n === 9);
      const row = await at('#candidates [data-id]').evaluateAll(nodes => nodes.map(node => ({
        id: Number(node.dataset.id), name: node.querySelector('.identity').textContent.trim(),
        cost: parseInt(node.querySelector('mark').textContent, 10)
      })));
      assert.equal(row.length, 8);
      for (const card of row) {
        assert.ok(card.name && card.cost > 0);
        cards.push({ ...card, page: n });
      }
      if (n !== 9) await click('#nextPage');
    }
    assert.deepEqual(cards.map(c => c.id).sort((a,b) => a-b), Array.from({ length: 72 }, (_, i) => i));
    assert.equal(new Set(cards.map(c => c.name)).size, 72);
    assert.deepEqual(cards.map(c=>c.name),nextRoll.map(s=>s.name));

    step('admit three new students within 300 G');
    // Prefer the last sprite ID, followed by two students from different pages.
    const fresh = cards.filter(c => c.id >= 48);
    const options = [];
    for (const a of fresh) for (const b of fresh) for (const c of fresh) {
      if (a.id <= b.id || b.id <= c.id || a.cost + b.cost + c.cost > 300) continue;
      options.push([a, b, c]);
    }
    const score = team => (team[0].id === 71 ? 10 : 0) + new Set(team.map(c => c.page)).size;
    const team = options.sort((a,b) => score(b)-score(a))[0];
    assert.ok(team, 'No valid team of three new students fits the admission budget');
    const ids = team.map(c => c.id);
    let current = 9;
    for (const card of team) {
      while (current !== card.page) {
        await click(current > card.page ? '#prevPage' : '#nextPage');
        current += current > card.page ? -1 : 1;
      }
      await click('#candidates [data-id="' + card.id + '"]');
    }
    assert.equal(await at('#chosen [data-id]').count(), 3);
    assert.equal(await at('#admit').isEnabled(), true);
    await click('#admit');
    assert.equal((await read(classKey)).key, legacy.key, 'Previous save overwritten before confirmation');
    await click('#replaceSchool');
    assert.deepEqual((await read(classKey)).ids, ids);
    assert.deepEqual((await read(classKey)).roster,nextRoll);
    assert.equal((await read(classKey)).name, '새벽 이슬');
    await click('[data-sheet="'+ids[0]+'"]');
    assert.equal(await at('.grades > div').count(),8);
    assert.equal(await at('.attrGrid .line').count(),16);
    assert.ok((await at('.grades').innerText()).split('미관찰').length===9);
    await click('#close');
    await click('[data-field="'+ids[0]+'"]');
    for (const card of team) {
      await selectStudent(card.id);
      assert.equal(await at('#studentName').innerText(), card.name);
      assert.deepEqual((await state()).plan, []);
    }
    await selectStudent(ids[0]);
    console.log('  team:', team.map(c => c.name + ' #' + c.id + ' (' + c.cost + ' G)').join(', '));

    step('four training weeks, weapon switch and student isolation');
    const training = ['sword', 'spear', 'bow', 'control'];
    const before=await state();
    await click('#home');
    await click('[data-plan="'+ids[0]+'"]');
    for(const [i,key] of training.entries())await page.selectOption('[data-week="'+i+'"]',key);
    await click('#savePlan');
    for(let i=0;i<4;i++){
      await click('#one');
      if(await at('.decision').count()){
        await at('.decision:enabled').first().click();
        await click('#ack');
      }
    }
    const year=(await read(classKey)).year;
    assert.equal(year.week,4);
    assert.deepEqual(year.people[ids[0]].history.map(h=>h.what),training);
    assert.ok(ids.every(id=>year.people[id].history.length===4));
    for(const key of training.slice(0,3))assert.ok(year.people[ids[0]].stats[key]>before.stats[key]);
    await click('[data-field="'+ids[0]+'"]');
    await weapon('bow');
    const trained = await state();
    assert.equal(trained.choice, 'bow');
    assert.deepEqual(trained.stats,year.people[ids[0]].stats);
    await selectStudent(ids[1]);
    assert.deepEqual((await state()).plan, []);
    await selectStudent(ids[0]);
    assert.deepEqual(await state(), trained);

    step('skill catalog and equipment persistence');
    await click('#catalog');
    await click('[data-group="bow"]');
    await click('#skillPages [data-index="1"]');
    assert.equal(await at('#skillGrid button').count(), 12);
    await click('#skillGrid [data-skill="beacon"]');
    assert.match(await at('#skillInfo').innerText(), /수호화살/);
    assert.equal(await at('#equip').count(),0);
    await click('#focusSkill');
    assert.equal((await read(classKey)).year.people[ids[0]].learning.target,'beacon');
    await click('#close');
    await click('[data-slot="magic"]');
    await click('[data-element="nature"]');
    assert.equal(await at('#skillGrid button').count(), 12);
    await click('#skillGrid [data-skill="lotus"]');
    assert.match(await at('#skillInfo').innerText(), /연꽃의 축복/);
    assert.equal(await at('#equip').count(),0);
    await click('[data-element="storm"]');
    await click('[data-skill="chain"]');
    await click('#equip');
    const equippedState = await state();
    const avatar=()=>page.evaluate(async()=>{
      await rosterReady;
      return document.querySelector('.avatar canvas').toDataURL();
    });
    const imageBefore = await avatar();
    assert.ok(imageBefore.length>1000);
    assert.equal(equippedState.equipped.bow, 'rain');
    assert.equal(equippedState.equipped.magic, 'chain');
    await page.reload();
    await click('#continue');
    await click('[data-field="'+ids[0]+'"]');
    assert.deepEqual(await state(), equippedState);

    assert.equal(await avatar(),imageBefore);
    step('battle, casts, replay and save');
    await click('#next');
    await page.waitForFunction(() => tick >= 3 && !paused);
    await click('#pause');
    await click('#speed');
    await click('#pause');
    await page.waitForFunction(() => document.querySelectorAll('#castList [data-cast]:enabled').length === 2);
    assert.deepEqual(await at('#castList [data-cast]').evaluateAll(nodes => nodes.map(b => b.dataset.cast)), ['rain', 'chain']);
    await click('#skip');
    await at('#replay').waitFor();
    assert.match(await at('#report h2').innerText(), /호위 (성공|실패)/);
    const result = await page.evaluate(() => ({ success: battle.success, casts: battle.casts.length }));
    assert.ok(result.casts >= 2);
    const completed = await read(classKey);
    const log = await read(logKey);
    assert.deepEqual(completed.year.people[ids[0]].learning,(await page.evaluate(()=>school.year.people[student.id].learning)));
    assert.equal(completed.year.people[ids[0]].learning.lastField,null);
    assert.equal(completed.training[ids[0]].attempts, 1);
    assert.equal(completed.training[ids[0]].wins, Number(result.success));
    assert.equal(log.length, 2);
    assert.deepEqual(log[1], oldResult);
    assert.equal(log[0].student, ids[0]);
    assert.deepEqual(log[0].snapshot,trained.stats);
    assert.deepEqual(log[0].loadout, ['rain', 'chain']);
    await click('#replay');
    await page.waitForFunction(() => !paused && tick > 1);
    await click('#skip');
    assert.deepEqual(await read(logKey), log);
    assert.deepEqual(await read(classKey), completed);

    step('previous class replay remains read-only');
    await click('#book');
    await click('[data-load="1"]');
    await at('#skip').waitFor();
    assert.equal(await at('#studentName').innerText(), '레온');
    await click('#skip');
    await click('#new');
    assert.deepEqual(await state(), equippedState);
    assert.deepEqual(await read(logKey), log);
    assert.deepEqual(await read(classKey), completed);
    step('replacing intake preserves generated students in archived replays');
    await click('#campus .brand');
    await click('#start');
    await click('#found');
    await page.selectOption('#sort','cost');
    for(let i=0;i<3;i++)await at('#candidates .candidate').nth(i).click();
    await click('#admit');
    await click('#replaceSchool');
    await page.reload();
    await click('#continue');
    await at('[data-field]').first().click();
    const savedTeam=await read(classKey);
    assert.notDeepEqual(savedTeam.roster,nextRoll);
    await click('#book');await click('[data-load="0"]');
    await at('#skip').waitFor();
    assert.deepEqual(await page.evaluate(()=>student),nextRoll[ids[0]]);
    assert.equal(await avatar(),imageBefore);
    await click('#skip');await click('#new');
    assert.deepEqual(await read(classKey),savedTeam);
    step('done');
    console.log('PASS', JSON.stringify(result));
  } catch (error) {
    console.error('FAILED:', phase, errors);
    throw error;
  } finally {
    await browser.close();
  }
}
main().catch(error => { console.error(error); process.exitCode = 1; });

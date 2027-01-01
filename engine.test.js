const { test } = require('node:test');
const assert = require('node:assert/strict');
const Engine = require('./engine.js');

const weapons = ['sword', 'spear', 'bow'];
const allWeapons = [...weapons, 'dagger', 'axe', 'hammer', 'shield', 'staff'];
const tactics = ['guard', 'front'];

test('개별 훈련은 선택한 숙련도만 올리고 원본을 보존한다', () => {
  const initial = Object.freeze(Engine.initial());
  assert.deepEqual(initial, { sword: 14, spear: 4, bow: 2, dagger: 6, axe: 5, hammer: 4, shield: 7, staff: 3 });
  const expected = { sword: 15.6, spear: 10, bow: 7.2 };
  for (const weapon of weapons) {
    let stats = initial;
    for (let i = 0; i < 4; i++) stats = Engine.train(stats, weapon);
    assert.deepEqual(stats, { ...initial, [weapon]: expected[weapon] });
  }
});

test('숙련 12 이후에도 S, A, C 순서대로 계속 성장한다', () => {
  for (const n of [0, 12, 80]) {
    const [sword, spear, bow] = weapons.map(w => Engine.train({ [w]: n }, w)[w]);
    assert.ok(spear > bow && bow > sword && sword > n);
    if (n >= 12) assert.ok(sword - n < 0.5 && spear - n < 1 && bow - n < 1);
  }
});

test('같은 입력에서 전투를 재현하며 후위 엄호 시 먼저 습격병을 공격한다', () => {
  const stats = Object.freeze(Engine.initial());
  const guard = Engine.simulate(stats, 'sword', 'guard');
  const front = Engine.simulate(stats, 'sword', 'front');
  assert.deepEqual(guard, Engine.simulate(stats, 'sword', 'guard'));
  assert.equal(guard.events.find(e => e.from === 'leon').to, 'g3');
  assert.equal(front.events.find(e => e.from === 'leon').to, 'g1');
  assert.equal(guard.success, true);
  assert.equal(front.success, false);
});

test('0~4주차의 모든 장비와 전술에서 위치, 공격, 체력과 승패가 일치한다', () => {
  for (const weapon of weapons) {
    let stats = Engine.initial();
    const reach = {
      leon: { sword: 44, spear: 78, bow: 175 }[weapon], vet: 63, g1: 41, g2: 122, g3: 40
    };
    for (let week = 0; week <= 4; week++) {
      for (const tactic of tactics) {
        const { frames, events, success, summary } = Engine.simulate(stats, weapon, tactic);
        assert.ok(frames.length >= 121 && frames.length <= 241);
        assert.ok(summary.length && events.length);
        const hp = Object.fromEntries(frames[0].map(u => [u.id, u.maxHp]));
        let attack = 0;
        for (const [tick, frame] of frames.entries()) {
          assert.equal(frame.length, 6);
          while (events[attack]?.tick === tick) {
            const { from, to, damage, text } = events[attack++];
            assert.ok(hp[from] > 0 && hp[to] >= damage && damage > 0 && text.length);
            const attacker = frame.find(u => u.id === from);
            // 공격자보다 나중에 움직이는 대상은 이전 프레임 위치에서 맞는다.
            const targetFrame = frame.indexOf(attacker) < frame.findIndex(u => u.id === to)
              ? frames[tick - 1] : frame;
            const target = targetFrame.find(u => u.id === to);
            const distance = Math.hypot(target.x - attacker.x, target.y - attacker.y);
            assert.ok(distance <= reach[from] + 0.15); // 좌표 반올림 허용 오차
            hp[to] -= damage;
          }
          for (const unit of frame) {
            assert.equal(unit.hp, hp[unit.id]);
            assert.ok(unit.x >= 40 && unit.x <= 440 && unit.y >= 150 && unit.y <= 222);
            for (const other of frame) {
              if (!unit.hp || !other.hp || other === unit) continue;
              assert.ok(Math.hypot(unit.x - other.x, unit.y - other.y) >= 32);
            }
          }
        }
        assert.equal(attack, events.length);
        assert.equal(success, hp.herb > 0 && hp.g1 + hp.g2 + hp.g3 === 0);
        if (week === 4) assert.ok(success);
        if (week === 0 && weapon !== 'sword') assert.ok(!success);
      }
      stats = Engine.train(stats, weapon);
    }
  }
});

const original = Engine.skills.filter(s => s.fx === s.id);
const group = key => original.filter(s => s.group === key);
test('v0.2 무기별 6개와 공통 마법 6개는 고유한 기술로 등록된다', () => {
  assert.equal(new Set(original.map(s => s.id)).size, 24);
  for (const key of [...weapons, 'magic']) {
    assert.equal(group(key).length, 6);
    for (const skill of group(key)) {
      assert.ok(skill.cd > 0 && skill.fx && skill.name && /[0-9]/.test(skill.desc));
    }
  }
  const stats = Engine.initial();
  const legacy = Engine.simulate(stats, 'sword', 'front');
  assert.deepEqual(legacy.casts, []);
  assert.deepEqual(Engine.simulate(stats, 'sword', 'front', ['double', 'pin']), legacy);
});

test('두 난이도와 전술의 모든 조합에서 발동 조건, 재사용 시간과 피해·회복 기록이 일치한다', () => {
  const victories = { normal: 0, hard: 0 };
  const statuses = new Set();
  for (const weapon of weapons) {
    let stats = Engine.initial();
    for (let i = 0; i < 4; i++) stats = Engine.train(stats, weapon);
    for (const difficulty of Object.keys(victories)) {
      for (const tactic of tactics) {
        for (const attack of group(weapon)) {
          for (const spell of group('magic')) {
            const loadout = [attack.id, spell.id];
            const result = Engine.simulate(stats, weapon, tactic, loadout, difficulty);
            const { frames, events, casts, success } = result;
            if (success) victories[difficulty]++;
            assert.ok(frames.length <= 241);
            for (const skill of [attack, spell]) {
              const uses = casts.filter(c => c.skill === skill.id);
              assert.ok(uses.length, skill.name);
              let ready = 0;
              for (const cast of uses) {
                assert.ok(cast.tick >= ready);
                ready = cast.tick + 10 * skill.cd;
                assert.ok(events.some(e => e.skill === cast.skill && e.tick === cast.tick
                  && e.from === cast.from && e.to === cast.to));
              }
            }
            const hp = Object.fromEntries(frames[0].map(u => [u.id, u.hp]));
            let index = 0;
            for (const [tick, frame] of frames.entries()) {
              while (events[index]?.tick === tick) {
                const e = events[index++];
                if (e.skill) assert.ok(loadout.includes(e.skill));
                assert.ok(e.damage >= 0 && hp[e.to] > 0);
                hp[e.to] += (e.heal || 0) - e.damage;
              }
              for (const u of frame) {
                assert.equal(u.hp, hp[u.id]);
                assert.ok(u.hp >= 0 && u.hp <= u.maxHp && u.shield >= 0);
                assert.ok(u.x >= 40 && u.x <= 440 && u.y >= 150 && u.y <= 222);
                statuses.add(u.status);
              }
            }
            assert.equal(index, events.length);
            assert.equal(success, hp.herb > 0 && hp.g1 + hp.g2 + hp.g3 === 0);
          }
        }
      }
    }
  }
  for (const state of ['기절', '속박', '표식', '출혈', '중독', '가속', '반격', '수호진']) {
    assert.ok(statuses.has(state), state);
  }
  assert.ok(victories.hard > 0 && victories.hard < victories.normal && victories.normal < 216);
});

test('기절 중인 적은 이동과 공격을 멈추고, 다른 보호막은 각각 소모된다', () => {
  const stats = Engine.initial();
  const stun = Engine.simulate(stats, 'bow', 'guard', ['snare', 'mend']);
  const cast = stun.casts.find(c => c.skill === 'snare');
  const target = frame => frame.find(u => u.id === cast.to);
  const { x, y } = target(stun.frames[cast.tick - 1]);
  for (let i = cast.tick; i < cast.tick + 20; i++) {
    const unit = target(stun.frames[i]);
    assert.equal(unit.status, '기절');
    assert.equal(unit.x, x);
    assert.equal(unit.y, y);
    assert.ok(!stun.events.some(e => e.tick === i && e.from === cast.to));
  }
  const shield = Engine.simulate(stats, 'spear', 'front', ['banner', 'aegis']);
  const vet = frame => frame.find(u => u.id === 'vet');
  const shields = shield.frames.map(f => vet(f).shield);
  assert.equal(Math.max(...shields), 26);
  const firstHit = shield.events.find(e => e.to === 'vet' && !e.skill);
  assert.equal(firstHit.damage, 0);
  assert.ok(shields[firstHit.tick] < shields[firstHit.tick - 1]);
});

test('같은 창술 훈련과 후위 엄호에서 공통 마법만 바꾸면 제한 시간 안에 호위할 수 있다', () => {
  const stats = Array(4).fill('spear').reduce(Engine.train, Engine.initial());
  const run = spell => Engine.simulate(stats, 'spear', 'guard', ['pin', spell], 'hard');
  const control = run('nova');
  const lightning = run('chain');
  assert.equal(control.success, false);
  assert.equal(control.frames.length, 241);
  assert.equal(lightning.success, true);
  assert.equal(lightning.frames.length, 221);
  assert.equal(lightning.frames.at(-1).find(u => u.id === 'herb').hp, 50);
});

test('문자열 적성만 기본값을 덮어쓰며 reduce의 인덱스는 무시한다', () => {
  const stats = { sword: 0, spear: 0, bow: 0 };
  for (const weapon of weapons) {
    for (const [grade, gain] of [['S', 1.5], ['A', 1.3], ['B', 1], ['C', 0.8]]) {
      assert.equal(Engine.train(stats, weapon, grade)[weapon], gain);
    }
    const base = Engine.train(stats, weapon);
    for (const ignored of [0, 1, 'E', 'toString', ['S'], null]) {
      assert.deepEqual(Engine.train(stats, weapon, ignored), base);
    }
    assert.deepEqual([weapon].reduce(Engine.train, stats), base);
  }
  assert.equal(Engine.train({ sword: 14 }, 'sword', 'B').sword, 14.5);
});

test('230개 기술은 기존 도감 168칸을 유지하고 검술 2개와 새 무기별 12개씩 추가한다', () => {
  const elements = [...weapons, 'fire', 'ice', 'storm', 'earth', 'wind', 'light', 'shadow', 'nature'];
  const skills = Engine.skills;
  assert.deepEqual(skills.map(s => s.element),
    [...elements.flatMap(key => Array(weapons.includes(key) ? 24 : 12).fill(key)),
      'sword','sword', ...allWeapons.slice(3).flatMap(key => Array(12).fill(key))]);
  for (const key of ['id', 'name', 'desc']) assert.equal(new Set(skills.map(s => s[key])).size, 230);
  for (const element of [...elements, ...allWeapons.slice(3)]) {
    const page = skills.filter(s => s.element === element);
    const old = original.filter(s => s.element === element);
    assert.deepEqual(page.slice(0, old.length), old);
    assert.equal(new Set(page.map(s => s.hue)).size, 1);
    for (const s of page) {
      assert.equal(s.group, allWeapons.includes(element) ? element : 'magic');
      assert.match(s.id, /^[a-zA-Z]+$/);
      assert.match(s.name, /[가-힣]/);
      assert.match(s.hue, /^#[a-f0-9]{6}$/i);
      assert.doesNotMatch(s.desc, /NaN|undefined/);
      assert.ok(original.some(base => base.id === s.fx) && s.cd > 0);
    }
  }
});

test('조합형 206개 기술이 각각 발동하고 피해와 후속 효과가 실제 전황을 바꾼다', () => {
  const signatures = new Set();
  for (const s of Engine.skills.filter(s => s.id !== s.fx)) {
    const magic = s.group === 'magic';
    const weapon = magic ? 'sword' : s.group;
    const stats = Array(4).fill(weapon).reduce(Engine.train, Engine.initial());
    const pair = magic ? ['cleave', s.id] : [s.id, 'chain'];
    const control = magic ? ['cleave', null] : [null, 'chain'];
    const trial = Engine.simulate(stats, weapon, 'guard', pair, 'hard');
    const uses = trial.casts.filter(c => c.skill === s.id);
    const events = trial.events.filter(e => e.skill === s.id);
    assert.ok(uses.length && events.some(e => e.damage > 0), s.name);
    let ready = 0;
    for (const cast of uses) {
      assert.ok(cast.tick >= ready);
      assert.ok(events.some(e => e.tick === cast.tick && e.to === cast.to && e.from === cast.from));
      ready = cast.tick + s.cd * 10;
    }
    const baseline = Engine.simulate(stats, weapon, 'guard', control, 'hard');
    assert.notDeepEqual(trial.frames, baseline.frames, s.name);
    // 같은 피해량이라도 강제 이동과 기절은 전장에 서로 다르게 나타난다.
    signatures.add(JSON.stringify(events.map(e => {
      const target = trial.frames[e.tick].find(u => u.id === e.to);
      return [e.tick, e.from, e.to, e.damage, e.heal, target.status, target.x, target.y];
    })));
  }
  assert.equal(signatures.size, 206);
});

test('속박과 지속 피해가 동시에 적용되고 예약된 회복은 생존 아군에게만 들어간다', () => {
  const stats = { ...Engine.initial(), bow: 7.2 };
  const { events, frames } = Engine.simulate(stats, 'bow', 'front', ['hunter', 'pyre']);
  const burn = events.filter(e => e.skill === 'pyre');
  assert.equal(burn[0].to, 'g1'); // 사거리 226 밖의 습격병보다 전사가 먼저 들어온다.
  assert.equal(burn[1].tick, burn[0].tick + 10);
  assert.equal(burn[1].damage, 6);
  assert.equal(frames[burn[0].tick].find(u => u.id === 'g1').status, '속박');
  assert.equal(burn[5].to, 'g3');
  const regen = Engine.simulate(stats, 'sword', 'guard', ['duel', 'nectar'], 'hard');
  const heals = regen.events.filter(e => e.skill === 'nectar' && e.heal);
  assert.ok(heals.length);
  for (const e of heals) assert.ok(regen.frames[e.tick - 1].find(u => u.id === e.to).hp > 0);
});

test('배치와 성장 보정은 기존 수로 전투의 기본값을 유지하며 허용 범위에서 적용된다', () => {
  const run = options => Engine.simulate(Engine.initial(), 'sword', 'guard', ['jab', 'chain'], 'normal', options);
  const base = run();
  assert.deepEqual(base, run({ mission:'canal', stance:'standard', magic:0, mentor:0, hp:0, power:0, speed:0, haste:0 }));
  assert.equal(run({ stance:'front' }).frames[0][0].x, 202);
  const rear = run({ stance:'rear', hp:-100, speed:-1 });
  assert.equal(rear.frames[0][0].x, 76);
  assert.equal(rear.frames[0][0].maxHp, 75);
  assert.ok(rear.frames[1][0].x - 76 < base.frames[1][0].x - 112);
  const high = run({ mentor:3, magic:8, hp:35, power:8, speed:1.2, haste:2 });
  assert.deepEqual(high, run({ mentor:4, magic:9, hp:99, power:9, speed:2, haste:3 }));
  assert.deepEqual(high.frames[0].slice(0, 2).map(u => u.maxHp), [135,156]);
  assert.ok(high.frames[1][0].x > base.frames[1][0].x);
  const hits = (r, id) => r.events.filter(e => e.from === id && !e.skill);
  const interval = a => a[1].tick - a[0].tick;
  assert.equal(hits(high, 'vet')[0].damage - hits(base, 'vet')[0].damage, 3);
  assert.equal(hits(high, 'leon')[0].damage - hits(base, 'leon')[0].damage, 8);
  assert.equal(interval(hits(base, 'leon')) - interval(hits(high, 'leon')), 2);
  assert.equal(Engine.cooldown('chain', 8), 4.8);
  assert.equal(Engine.cooldown(Engine.skills.find(s => s.id === 'jab'), 8), Engine.cooldown('jab'));
  assert.equal(interval(high.casts.filter(c => c.skill === 'chain')), 48);
});

test('유적의 연격, 산길의 밀치기, 성채의 교대 사격과 격노가 전투에 반영된다', () => {
  const run = mission => Engine.simulate({shield:12}, 'shield', 'front', ['bash','mend'], 'normal', {mission});
  const [canal, ruins, pass, citadel] = ['canal','ruins','pass','citadel'].map(run);
  const attacks = (r, from) => r.events.filter(e => e.from === from);
  const pair = attacks(ruins, 'g3');
  assert.equal(pair[1].tick - pair[0].tick, 4);
  assert.equal(pair[0].to, 'leon');
  assert.equal(attacks(ruins, 'g2')[0].to, 'herb');
  const shove = attacks(pass, 'g1')[0];
  assert.equal(shove.to, 'vet');
  assert.ok(pass.frames[shove.tick][1].x < pass.frames[shove.tick-1][1].x - 10);
  assert.equal(attacks(pass, 'g2')[0].to, 'leon');
  assert.ok(attacks(pass, 'g3')[0].tick < attacks(canal, 'g3')[0].tick);
  const arrows = attacks(citadel, 'g2');
  assert.deepEqual(arrows.slice(0,4).map(e => e.to), ['herb','vet','herb','vet']);
  assert.ok(citadel.frames.some(f => f.some(u => u.status === '격노')));
  assert.ok(arrows.at(-1).tick - arrows.at(-2).tick < arrows[1].tick - arrows[0].tick);
  assert.deepEqual([...new Set(attacks(citadel, 'g3').map(e => e.to))], ['herb','leon']);
});

test('상급 임무는 24초 안에 학생과 약초사가 생존하고 적이 전멸해야 통과한다', () => {
  for (const mission of ['ruins','pass','citadel']) {
    for (const w of allWeapons) {
      const move = Engine.skills.find(s => s.group === w).id;
      for (const level of [4, 25]) {
        const r = Engine.simulate({[w]:level}, w, 'guard', [move,'chain'], 'normal', {mission});
        const last = r.frames.at(-1);
        assert.ok(r.frames.length <= 241);
        assert.equal(r.success, last[0].hp > 0 && last[2].hp > 0 && last.slice(3).every(u => !u.hp));
      }
    }
  }
  const loss = Engine.simulate({dagger:4}, 'dagger', 'guard', ['knifeRush','chain'], 'normal', {mission:'ruins',hp:-25});
  assert.equal(loss.frames.at(-1)[0].hp, 0);
  assert.equal(loss.success, false);
  assert.ok(loss.frames.at(-1)[2].hp > 0);
  const win = Engine.simulate({bow:12}, 'bow', 'guard', ['hawk','squall'], 'normal', {mission:'citadel',stance:'front'});
  assert.ok(win.success);
});

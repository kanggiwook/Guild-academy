const { test } = require('node:test');
const assert = require('node:assert/strict');
const Engine = require('./engine.js');

const weapons = ['sword', 'spear', 'bow'];
const tactics = ['guard', 'front'];

test('개별 훈련은 선택한 숙련도만 올리고 원본을 보존한다', () => {
  const initial = Object.freeze(Engine.initial());
  assert.deepEqual(initial, { sword: 14, spear: 4, bow: 2 });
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

const group = key => Engine.skills.filter(s => s.group === key);
test('무기별 6개와 공통 마법 6개는 고유한 기술로 등록된다', () => {
  assert.equal(new Set(Engine.skills.map(s => s.id)).size, 24);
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

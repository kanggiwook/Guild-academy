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

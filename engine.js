// 한 주 단위 육성, 0.1초 단위 수로 실습
const Engine = (() => {
  const initial = () => ({ sword: 14, spear: 4, bow: 2 });
  const round = n => Math.round(n * 10) / 10;

  function train(stats, weapon) {
    const rate = { sword: 0.8, spear: 1.5, bow: 1.25 }[weapon];
    // 숙련 12부터 같은 진도를 나가는 데 두 배의 시간이 든다.
    const level = stats[weapon];
    const amount = level >= 12 ? rate / 2 : Math.min(rate, (12 - level + rate) / 2);
    return { ...stats, [weapon]: round(level + amount) };
  }

  const names = { leon: '레온', vet: '베테랑', herb: '약초사',
    g1: '고블린 전사', g2: '투석병', g3: '습격병' };
  const distance = (a, b) => Math.hypot(b.x - a.x, b.y - a.y);

  function simulate(stats, weapon, tactic) {
    const skill = stats[weapon];
    // 사거리, 기본 위력, 공격 간격(틱). 숙련은 위력과 재공격 속도에 반영한다.
    const [reach, power, delay] = {
      sword: [44, 4, 15], spear: [78, 8, 16], bow: [175, 9, 17]
    }[weapon];

    function unit(id, x, y, hp, speed, range, damage, interval) {
      return { id, x, y, hp, maxHp: hp, speed, range, damage, interval, ready: 0 };
    }
    const leon = unit('leon', 112, 187, 100, 3.6, reach,
      Math.round(power + skill * 0.7), Math.max(8, Math.round(delay - skill * 0.3)));
    const vet = unit('vet', 168, 152, 120, 2.3, 63, 10, 14);
    const herb = unit('herb', 52, 222, 50, 0, 0, 0, 0);
    const g1 = unit('g1', 326, 152, 96, 2.4, 41, 10, 15);
    const g2 = unit('g2', 430, 168, 86, 2.1, 122, 7, 15);
    const g3 = unit('g3', 382, 222, 84, 2.8, 40, 10, 16);
    const enemies = [g1, g2, g3];
    const units = [leon, vet, herb, ...enemies];
    const alive = u => u.hp > 0;
    const guard = tactic === 'guard';

    function target(u) {
      if (u === leon) return (guard ? [g3, g1, g2] : [g1, g3, g2]).find(alive);
      if (u === vet) return enemies.find(alive);
      if (u === g3) return herb;
      // 전열에 선 레온이 베테랑보다 가까우면 공격을 대신 받는다.
      return [vet, leon, herb].filter(alive).sort((a, b) => distance(u, a) - distance(u, b))[0];
    }

    const snapshot = () => units.map(({ id, x, y, hp, maxHp }) =>
      ({ id, x: round(x), y: round(y), hp, maxHp }));
    const frames = [snapshot()];
    const events = [];
    for (let tick = 1; tick <= 240; tick++) {
      for (const u of units) {
        if (!alive(u) || u === herb) continue;
        const t = target(u);
        if (!t) continue;
        const d = distance(u, t);
        if (d > u.range) {
          const step = Math.min(u.speed, d - u.range + 0.1) / d;
          u.x += (t.x - u.x) * step;
          u.y += (t.y - u.y) * step;
          // 레온은 두 전선 사이를 오가며 전열과 습격병의 이동로를 비운다.
          if (u === vet && alive(leon) && t !== g3) u.y = Math.min(153, u.y);
          if (u === leon) {
            if (alive(vet)) u.y = Math.max(185, u.y);
            if (alive(g3)) u.y = Math.min(188, u.y);
          }
        } else if (tick >= u.ready) {
          const damage = Math.min(t.hp, u.damage);
          t.hp -= damage;
          u.ready = tick + u.interval;
          events.push({ tick, from: u.id, to: t.id, damage,
            text: names[u.id] + ' → ' + names[t.id] + ' −' + damage });
        }
      }
      frames.push(snapshot());
      if (!alive(herb) || !enemies.some(alive)) break;
    }
    const success = alive(herb) && !enemies.some(alive);
    const summary = success
      ? '고블린을 모두 쓰러뜨렸습니다. 약초사는 체력 ' + herb.hp + '을 남기고 수로를 건넜습니다.'
      : !alive(herb) ? '약초사가 쓰러졌습니다. 후위로 파고든 적을 더 빨리 막아야 합니다.'
        : '제한 시간 안에 고블린을 모두 처치하지 못했습니다.';
    return { frames, events, success, summary };
  }

  return { initial, train, simulate };
})();

if (typeof module !== 'undefined' && module.exports) module.exports = Engine;

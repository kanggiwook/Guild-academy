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
  const hues = { sword: '#ff995e', spear: '#50dacc', bow: '#b9e666', magic: '#c79bff' };
  const skills = [
    ['sword', 'cleave', '횡베기', '근접 시 반경 95 안의 적 모두에게 22 피해', 4],
    ['sword', 'rush', '돌진참', '거리 110 이내에서 돌진하여 18 피해', 4],
    ['sword', 'riposte', '반격 태세', '3초간 아군 피격 시 피해 4 감소, 공격자에게 8 반격', 6],
    ['sword', 'execute', '마무리', '체력 45% 이하인 근접 적에게 36 피해', 4],
    ['sword', 'flurry', '연속참', '근접 적을 0.3초 간격으로 3회 베어 각 7 피해', 5],
    ['sword', 'rend', '열상', '근접 적에게 10 피해, 3초간 매초 5 출혈 피해', 5],
    ['spear', 'pierce', '관통창', '거리 100 이내 적과 그 뒤의 적 하나에 각 14 피해', 5],
    ['spear', 'sweep', '휩쓸기', '반경 110 안의 적에게 10 피해와 1초 기절', 6],
    ['spear', 'pin', '발 묶기', '습격병 우선, 거리 150 이내 적에게 14 피해와 2초 이동 봉쇄', 5],
    ['spear', 'skewer', '꿰뚫기', '거리 90 이내 적의 잔여 체력 20%만큼 피해 (최소 12)', 4],
    ['spear', 'thrust', '연속 찌르기', '거리 90 이내 적에게 11 피해, 0.5초 뒤 재공격', 5],
    ['spear', 'banner', '수호진', '아군 전원에게 보호막 10, 4초간 기본 공격에 4 추가 피해', 7],
    ['bow', 'double', '이연사', '사거리 내 적에게 9 피해, 0.3초 뒤 한 발 더 발사', 4],
    ['bow', 'rain', '화살비', '거리 220 이내 표적 주변 반경 140에 각 12 피해', 6],
    ['bow', 'snipe', '저격', '거리 300 이내에서 가장 먼 적에게 29 피해', 6],
    ['bow', 'venom', '독화살', '사거리 내 적에게 6 피해, 5초간 매초 5 중독 피해', 6],
    ['bow', 'snare', '덫 화살', '습격병 우선, 거리 240 이내 적에게 12 피해와 2초 기절', 6],
    ['bow', 'mark', '사냥 표식', '사거리 내 적에게 8 피해, 4초간 피격 시마다 5 추가 피해', 6],
    ['magic', 'mend', '치유', '체력 80% 이하인 아군 중 체력 비율이 가장 낮은 1명에게 28 회복', 5],
    ['magic', 'aegis', '결계', '적 접근 시 아군 모두에게 보호막 16 부여 (중첩 불가)', 7],
    ['magic', 'nova', '빙결파', '약초사와 가장 가까운 적 주변 반경 105에 8 피해와 1.5초 기절', 7],
    ['magic', 'chain', '연쇄 번개', '표적부터 가까운 적으로 번져 15, 10, 5 피해', 7],
    ['magic', 'haste', '가속', '전투 중 3초간 아군의 기본 공격 대기시간 절반', 10],
    ['magic', 'drain', '생명 흡수', '아군 부상 시 16 피해, 가장 위급한 아군 1명에게 피해량만큼 회복', 6]
  ].map(([group, id, name, desc, cd]) => ({ id, group, name, desc, cd, fx: id, hue: hues[group] }));
  const byId = new Map(skills.map(s => [s.id, s]));

  function simulate(stats, weapon, tactic, loadout, difficulty = 'normal') {
    const skill = stats[weapon];
    const equipped = [byId.get(loadout?.[0]), byId.get(loadout?.[1])]
      .filter((s, i) => s && s.group === (i ? 'magic' : weapon));
    // 기술을 사용하지 않은 기존 실습 기록은 원래 조건으로 재현한다.
    const hard = equipped.length > 0 && difficulty === 'hard';
    const hpScale = !equipped.length ? 1 : hard ? 1.66 : 1.48;
    const [reach, power, delay] = {
      sword: [44, 4, 15], spear: [78, 8, 16], bow: [175, 9, 17]
    }[weapon];

    function unit(id, x, y, hp, speed, range, damage, interval) {
      if (id.startsWith('g')) {
        hp = Math.round(hp * hpScale);
        if (equipped.length) damage += hard ? 3 : 1;
      }
      return { id, x, y, hp, maxHp: hp, speed, range, damage, interval, ready: 0,
        stunned: 0, rooted: 0, marked: 0, poisoned: 0, bleeding: 0, ward: 0, shield: 0 };
    }
    const leon = unit('leon', 112, 187, 100, 3.6, reach,
      Math.round(power + skill * 0.7), Math.max(8, Math.round(delay - skill * 0.3)));
    const vet = unit('vet', 168, 152, 120, 2.3, 63, 10, 14);
    const herb = unit('herb', 52, 222, 50, 0, 0, 0, 0);
    const g1 = unit('g1', 326, 152, 96, 2.4, 41, 10, 15);
    const g2 = unit('g2', 430, 168, 86, 2.1, 122, 7, 15);
    const g3 = unit('g3', 382, 222, 84, 2.8, 40, 10, 16);
    const allies = [leon, vet, herb];
    const enemies = [g1, g2, g3];
    const units = [...allies, ...enemies];
    const alive = u => u.hp > 0;
    const priority = tactic === 'guard' ? [g3, g1, g2] : [g1, g3, g2];
    const nearest = (u, list) => list.filter(alive).sort((a, b) => distance(u, a) - distance(u, b))[0];

    function target(u) {
      if (u === leon) return priority.find(alive);
      if (u === vet) return enemies.find(alive);
      if (u === g3) return herb;
      return nearest(u, [vet, leon, herb]);
    }

    let tick = 0, counterUntil = 0, hasteUntil = 0, bannerUntil = 0;
    function status(u) {
      if (!alive(u)) return '';
      if (u.stunned > tick) return '기절';
      if (u.rooted > tick) return '속박';
      if (u.marked > tick) return '표식';
      if (u.poisoned > tick) return '중독';
      if (u.bleeding > tick) return '출혈';
      if (allies.includes(u)) {
        if (counterUntil > tick) return '반격';
        if (u !== herb && hasteUntil > tick) return '가속';
        if (u !== herb && bannerUntil > tick) return '수호진';
      }
      return '';
    }
    const snapshot = () => units.map(u => {
      const { id, x, y, hp, maxHp } = u;
      const frame = { id, x: round(x), y: round(y), hp, maxHp };
      if (equipped.length) {
        frame.shield = u.ward + u.shield;
        frame.status = status(u);
      }
      return frame;
    });
    const frames = [snapshot()];
    const events = [], casts = [];
    const cooldown = new Map();
    const delayed = new Map();

    function log(u, t, id, damage, heal = 0) {
      const action = id ? byId.get(id).name : names[u.id];
      const amount = heal ? ' +' + heal : damage ? ' −' + damage : '';
      const event = { tick, from: u.id, to: t.id, damage, text: action + ' → ' + names[t.id] + amount };
      if (id) event.skill = id;
      if (heal) event.heal = heal;
      events.push(event);
    }

    function hit(u, t, amount, id) {
      if (!alive(t)) return 0;
      const reflect = allies.includes(t) && tick < counterUntil;
      if (reflect) amount = Math.max(0, amount - 4);
      for (const key of ['ward', 'shield']) {
        const blocked = Math.min(amount, t[key]);
        amount -= blocked;
        t[key] -= blocked;
      }
      const damage = Math.min(t.hp, amount);
      t.hp -= damage;
      log(u, t, id, damage);
      if (reflect && alive(leon)) hit(leon, u, 8, 'riposte');
      if (alive(t) && tick < t.marked && id !== 'mark') hit(leon, t, 5, 'mark');
      return damage;
    }

    function heal(t, amount, id) {
      const gain = Math.min(t.maxHp - t.hp, amount);
      t.hp += gain;
      log(leon, t, id, 0, gain);
    }

    function followUp(t, amount, id, interval, count) {
      for (let i = 1; i <= count; i++) {
        const at = tick + i * interval;
        if (!delayed.has(at)) delayed.set(at, []);
        delayed.get(at).push({ t, amount, id });
      }
    }

    function activate(s) {
      const { id, cd } = s;
      if (tick < (cooldown.get(id) || 0)) return;
      const foes = enemies.filter(alive);
      const inRange = (u, range) => alive(u) && distance(leon, u) <= range;
      const close = foes.some(u => inRange(u, 175));
      if (!close && !['rain', 'snipe', 'snare'].includes(id)) return;
      const weakest = allies.filter(alive).sort((a, b) => a.hp / a.maxHp - b.hp / b.maxHp)[0];
      const ranges = { rush: 110, pierce: 100, sweep: 110, pin: 150, skewer: 90,
        thrust: 90, rain: 220, snipe: 300, snare: 240 };
      const range = ranges[id] || reach;
      let t = priority.find(u => inRange(u, range));
      if ((id === 'pin' || id === 'snare') && inRange(g3, range)) t = g3;
      if (id === 'snipe') t = foes.filter(u => inRange(u, range))
        .sort((a, b) => distance(leon, b) - distance(leon, a))[0];
      if (id === 'execute') t = foes.find(u => inRange(u, reach) && u.hp <= u.maxHp * .45);
      if (id === 'nova') t = nearest(herb, foes);
      if (id === 'drain' && weakest.hp === weakest.maxHp) return;
      if (id === 'chain' || id === 'drain') t = priority.find(alive);
      if (id === 'mend') t = weakest.hp <= weakest.maxHp * .8 ? weakest : null;
      if (['banner', 'riposte', 'aegis', 'haste'].includes(id)) {
        if (id !== 'aegis' && !foes.some(u => inRange(u, reach + 12))) return;
        t = leon;
      }
      if (!t) return;
      casts.push({ tick, from: leon.id, to: t.id, skill: id });
      cooldown.set(id, tick + cd * 10);
      const strike = (enemy, amount) => hit(leon, enemy, amount, id);
      const area = (center, radius, amount, stun = 0) => {
        for (const enemy of foes) {
          if (distance(center, enemy) > radius) continue;
          enemy.stunned = Math.max(enemy.stunned, tick + stun);
          strike(enemy, amount);
        }
      };
      switch (id) {
        case 'cleave': area(leon, 95, 22); break;
        case 'rush': {
          const dx = t.x - leon.x;
          leon.x += Math.sign(dx) * Math.max(0, Math.abs(dx) - 36);
          strike(t, 18);
          break;
        }
        case 'riposte':
          counterUntil = tick + 30;
          log(leon, leon, id, 0);
          break;
        case 'execute': strike(t, 36); break;
        case 'flurry': strike(t, 7); followUp(t, 7, id, 3, 2); break;
        case 'rend': t.bleeding = tick + 30; strike(t, 10); followUp(t, 5, id, 10, 3); break;
        case 'pierce': {
          strike(t, 14);
          const behind = foes.find(u => (u.x - t.x) * (t.x - leon.x) > 0);
          if (behind) strike(behind, 14);
          break;
        }
        case 'sweep': area(leon, 110, 10, 10); break;
        case 'pin': t.rooted = tick + 20; strike(t, 14); break;
        case 'skewer': strike(t, Math.max(12, Math.round(t.hp / 5))); break;
        case 'thrust': strike(t, 11); followUp(t, 11, id, 5, 1); break;
        case 'banner':
        case 'aegis':
          if (id === 'banner') bannerUntil = tick + 40;
          for (const ally of allies.filter(alive)) {
            if (id === 'banner') ally.ward = 10;
            else ally.shield = 16;
            log(leon, ally, id, 0);
          }
          break;
        case 'double': strike(t, 9); followUp(t, 9, id, 3, 1); break;
        case 'rain': area(t, 140, 12); break;
        case 'snipe': strike(t, 29); break;
        case 'venom': t.poisoned = tick + 50; strike(t, 6); followUp(t, 5, id, 10, 5); break;
        case 'snare': t.stunned = Math.max(t.stunned, tick + 20); strike(t, 12); break;
        case 'mark': t.marked = tick + 40; strike(t, 8); break;
        case 'mend': heal(t, 28, id); break;
        case 'nova': area(t, 105, 8, 15); break;
        case 'chain': {
          let next = t;
          const remaining = new Set(foes);
          for (const amount of [15, 10, 5]) {
            if (!next) break;
            strike(next, amount);
            remaining.delete(next);
            next = nearest(next, [...remaining]);
          }
          break;
        }
        case 'haste':
          hasteUntil = tick + 30;
          for (const ally of allies.filter(alive)) {
            if (ally.ready > tick) ally.ready = tick + Math.ceil((ally.ready - tick) / 2);
          }
          log(leon, leon, id, 0);
          break;
        case 'drain': {
          const damage = strike(t, 16);
          if (weakest.hp < weakest.maxHp) heal(weakest, damage, id);
          break;
        }
      }
    }

    for (tick = 1; tick <= 240; tick++) {
      for (const { t, amount, id } of delayed.get(tick) || []) hit(leon, t, amount, id);
      for (const s of equipped) {
        if (!alive(leon) || tick < leon.stunned || !enemies.some(alive)) break;
        activate(s);
      }
      for (const u of units) {
        if (!alive(u) || u === herb || tick < u.stunned) continue;
        const t = target(u);
        if (!t) continue;
        const d = distance(u, t);
        if (d > u.range) {
          if (tick < u.rooted) continue;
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
          const ally = allies.includes(u);
          hit(u, t, u.damage);
          if (ally && tick < bannerUntil && alive(t)) hit(u, t, 4, 'banner');
          u.ready = tick + (ally && tick < hasteUntil ? Math.ceil(u.interval / 2) : u.interval);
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
    return { frames, events, casts, success, summary };
  }

  return { initial, train, simulate, skills };
})();

if (typeof module !== 'undefined' && module.exports) module.exports = Engine;

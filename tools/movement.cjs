// Compare only engaged movement. Time starts at the first damaging exchange in
// each run, and paired measurements stop after the same number of live ticks.
const {isDeepStrictEqual} = require('node:util');
const Engine = require('../engine.js');

const basics = {
  sword: 'cleave', spear: 'sweep', bow: 'rain', dagger: 'knifeRush',
  axe: 'chop', hammer: 'slam', shield: 'bash', staff: 'staffJab',
};
const missions = ['canal', 'ruins', 'pass', 'citadel'];
const profiles = [
  {level: 11, stance: 'standard', spell: 'chain', hp: 10, power: 2},
  {level: 14, stance: 'front', spell: 'aegis', hp: 17, power: 3},
  {level: 17, stance: 'rear', spell: 'mend', hp: 22, power: 5},
];
const rooms = [
  {monsters: ['wolf', 'slime', 'bat'], veteran: 'guard', rank: 1, boss: false},
  {monsters: ['orc', 'bat', 'shaman'], veteran: 'archer', rank: 2, boss: false},
  {monsters: ['golem', 'wolf', 'shaman'], veteran: 'healer', rank: 3, boss: true},
];
const escortWeapons = {guard: 'shield', archer: 'bow', healer: 'staff'};
const ticksPerSecond = 10;
const idleStep = 1;
const samePlace = 12;
const wallGap = 16;
const wallPause = ticksPerSecond;

function cases() {
  const rows = [];
  for (const [weaponIndex, [weapon, skill]] of Object.entries(basics).entries()) {
    for (const mode of ['호위', '던전']) {
      for (const [i, profile] of profiles.entries()) {
        const seed = 0x701000 + rows.length * 229;
        const mission = missions[(weaponIndex + i + (mode === '던전' ? 1 : 0)) % missions.length];
        const {level, stance, spell, hp, power} = profile;
        const stats = {...Engine.initial(), [weapon]: level};
        const loadout = [skill, spell];
        const options = {arenaSeed: seed, mission, stance, hp, power, known: loadout};
        if (mode === '던전') {
          const room = rooms[i];
          options.escortWeapon = escortWeapons[room.veteran];
          options.expedition = {...room, vitality: i === 2 ? .82 : 1, vetVitality: 1};
        }
        const tactic = (weaponIndex + i) % 2 ? 'guard' : 'front';
        rows.push({mode, weapon, stats, loadout, tactic, options});
      }
    }
  }
  return rows;
}

const isEnemy = id => /^g\d+$/.test(id);
const student = frame => frame.find(u => u.id === 'leon');

function sample(row, wide) {
  const {stats, weapon, tactic, loadout, options} = row;
  const battle = Engine.simulate(stats, weapon, tactic, loadout, 'normal', {...options, wide});
  const first = battle.events.find(e => e.damage > 0 && isEnemy(e.to) !== isEnemy(e.from))?.tick;
  const death = battle.frames.findIndex(frame => student(frame).hp <= 0);
  const last = death < 0 ? battle.frames.length - 1 : death - 1;
  return {battle, first, ticks: first === undefined ? 0 : Math.max(0, last - first)};
}

function distanceToBlock(point, block) {
  const dx = Math.max(block.x - point.x, 0, point.x - block.x - block.w);
  const dy = Math.max(block.y - point.y, 0, point.y - block.y - block.h);
  return Math.hypot(dx, dy);
}

function measure({battle, first, ticks}, limit = ticks) {
  const result = {
    win: Number(battle.success), first: first ?? null, ticks: limit,
    distance: 0, idle: 0, pairs: 0, samePlace: 0, wallTicks: 0, longestWall: 0,
  };
  if (!limit) return result;

  const frames = battle.frames;
  const distances = [0];
  const walls = battle.arena?.blocks ?? [];
  let wallRun = 0;
  for (let i = 1; i <= limit; i++) {
    const before = student(frames[first + i - 1]);
    const now = student(frames[first + i]);
    const step = Math.hypot(now.x - before.x, now.y - before.y);
    distances.push(distances[i - 1] + step);
    const still = step < idleStep;
    result.idle += Number(still);
    wallRun = still && walls.some(wall => distanceToBlock(now, wall) <= wallGap) ? wallRun + 1 : 0;
    result.longestWall = Math.max(result.longestWall, wallRun);
    if (wallRun === wallPause) result.wallTicks += wallPause;
    else if (wallRun > wallPause) result.wallTicks++;
  }
  result.distance = distances.at(-1);

  // Count sequences of ordinary, damaging student attacks. AoE, repeated
  // skill hits, damage over time and healing would inflate the denominator.
  const attacks = [...new Set(battle.events.filter(e => e.from === 'leon' && isEnemy(e.to)
    && !e.skill && e.damage > 0 && e.tick >= first && e.tick <= first + limit).map(e => e.tick))];
  for (let i = 1; i < attacks.length; i++) {
    const walked = distances[attacks[i] - first] - distances[attacks[i - 1] - first];
    result.pairs++;
    result.samePlace += Number(walked < samePlace);
  }
  return result;
}

const sum = (rows, key) => rows.reduce((total, row) => total + row[key], 0);
const pct = (part, total) => total ? (100 * part / total).toFixed(1) + '%' : '—';
const rate = (part, total) => total ? (part / total).toFixed(1) : '—';
function median(values) {
  if (!values.length) return '—';
  const sorted = values.slice().sort((a, b) => a - b);
  const mid = Math.floor(sorted.length / 2);
  return (sorted.length % 2 ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2).toFixed(1);
}

function summary(group, version, rows) {
  const ticks = sum(rows, 'ticks');
  return {
    조건: group, 환경: version, 전투: rows.length,
    '유효 전투': rows.filter(row => row.ticks > 0).length,
    승리: sum(rows, 'win'),
    '첫 타격 중앙값(s)': median(rows.flatMap(row => row.first === null ? [] : [row.first / ticksPerSecond])),
    '교전 관측(s)': (ticks / ticksPerSecond).toFixed(1),
    '정지 시간': pct(sum(rows, 'idle'), ticks),
    '제자리 연속 기본타': pct(sum(rows, 'samePlace'), sum(rows, 'pairs')),
    '기본타 쌍': sum(rows, 'pairs'),
    '벽 옆 1초 이상 정지': pct(sum(rows, 'wallTicks'), ticks),
    '벽 옆 정지 최장(s)': (Math.max(...rows.map(row => row.longestWall)) / ticksPerSecond).toFixed(1),
    '이동(단위/s)': rate(sum(rows, 'distance'), ticks / ticksPerSecond),
  };
}

const baselineOnly = process.argv.includes('--baseline-only');
const rows = cases().map(row => {
  const base = sample(row, false);
  const wide = baselineOnly ? null : sample(row, true);
  const span = wide ? Math.min(base.ticks, wide.ticks) : base.ticks;
  return {row, base: measure(base, span), wide: wide && measure(wide, span),
    differs: wide && !isDeepStrictEqual(base.battle, wide.battle)};
});

const table = [];
for (const group of ['전체', '호위', '던전']) {
  const groupRows = rows.filter(entry => group === '전체' || entry.row.mode === group);
  table.push(summary(group, 'wide:false', groupRows.map(entry => entry.base)));
  if (!baselineOnly) table.push(summary(group, 'wide:true', groupRows.map(entry => entry.wide)));
}

console.log('고정 시드 48건 · 무기 8종 × 호위/던전 × 설정 3종');
console.log(baselineOnly ? '기존 전투에서 첫 피해부터 학생 생존 중 교전이 끝날 때까지 측정합니다.' :
  '첫 피해부터 학생 생존 중 두 모드가 공통으로 관측 가능한 동일 시간만 비교합니다.');
console.log('정지: 0.1초 이동 <1 · 제자리: 연속 기본타 사이 누적 이동 <12 · 벽 옆: 내부 벽과 거리 ≤16에서 1초 이상 정지.');
console.table(table);
if (!baselineOnly && !rows.some(row => row.differs)) {
  console.log('48건 모두 wide:false와 wide:true의 엔진 출력이 동일합니다. wide 옵션을 확인하세요.');
}

// Progress is stored on the pupil. The curriculum and its requirements stay out of saves.
const Learning = (() => {
  const engine = typeof module === 'undefined' ? Engine : require('./engine.js');
  const weapons = {sword:'검', spear:'창', bow:'활', dagger:'단검', axe:'도끼', hammer:'망치', shield:'방패', staff:'지팡이'};
  const schools = {control:'마력 제어', spirit:'정령 교감', faith:'신앙 수련'};
  const elements = {fire:'control', storm:'control', ice:'control', wind:'spirit', nature:'spirit',
    shadow:'spirit', earth:'faith', light:'faith'};
  const introduction = {control:'chain', spirit:'squall', faith:'aegis'};
  const talents = {
    신체:['근력','민첩','지구력','회복력'], 기술:['정밀','균형','방어','기동'],
    정신:['판단','집중','협동','의지'], 마력:['마력량','제어','감응','신앙']
  };
  const core = {body:talents.신체, drill:['판단','협동','방어','기동'], trial:['균형','판단','집중']};

  // Each sequence is ordered from foundation to mastery, independently of the icon atlas.
  // The associated attribute speeds up practice but never blocks a student from learning.
  const syllabus = {
    sword: `cleave:근력 jab:정밀 rush:기동 pommel:판단 rend:정밀 flurry:민첩
      riposte:방어 wheel:균형 execute:판단 overhead:근력 rescue:협동 fang:민첩
      duel:의지 tide:균형 avenger:지구력 shred:근력 sentinel:방어 blitz:기동
      moon:정밀 vortex:지구력 scissor:정밀 oath:협동 fissure:근력 vamp:회복력 fervor:의지 verdict:집중`,
    spear: `sweep:균형 pierce:정밀 pin:판단 thrust:민첩 skewer:근력 banner:협동
      harpoon:정밀 palisade:방어 angler:판단 fork:균형 rampart:방어 lance:기동
      briar:의지 anchor:지구력 serpent:민첩 gale:기동 standard:협동 drill:정밀
      cast:근력 forked:집중 hook:판단 stomp:균형 vanguard:의지 trident:정밀`,
    bow: `rain:집중 double:민첩 snare:판단 snipe:정밀 mark:협동 venom:정밀
      hunter:기동 hawk:집중 burst:근력 ricochet:판단 barrage:지구력 signal:협동
      frostTip:감응 smoke:기동 needle:정밀 longbow:근력 toxic:정밀 resin:판단
      feint:민첩 bounty:협동 harrier:기동 windshot:집중 beacon:방어 corrode:정밀`,
    dagger: `knifeRush:기동 twinCut:민첩 ankle:판단 kidney:정밀 fade:기동 needleFan:균형
      viper:정밀 cutpurse:판단 stiletto:민첩 sidestep:방어 nightfall:기동 vendetta:의지`,
    axe: `chop:근력 crescent:균형 beard:판단 axeGuard:방어 cyclone:지구력 hew:정밀
      stump:기동 sunder:근력 wildFury:의지 redArc:회복력 splitRock:근력 timber:균형`,
    hammer: `slam:근력 tremor:균형 mallet:정밀 drive:판단 ram:기동 anvil:지구력
      blacksmith:의지 quakeRing:근력 rattle:집중 upheaval:균형 bell:협동 crusher:근력`,
    shield: `bash:방어 bulwark:협동 intercept:기동 provoke:의지 reboundGuard:판단 rim:정밀
      shieldWall:방어 shieldRush:근력 refuge:협동 ironLine:지구력 buckler:민첩 lastStand:의지`,
    staff: `staffJab:정밀 poleSweep:균형 vault:기동 willow:판단 windmill:민첩 staffLock:방어
      warding:협동 pressure:정밀 resonance:감응 flow:균형 focusStaff:집중 moonStaff:제어`,
    fire: `ember:제어 fireball:마력량 torch:협동 ash:정밀 flare:집중 forge:근력
      wildfire:감응 fuse:판단 pyre:의지 blaze:마력량 meteor:제어 phoenix:회복력`,
    ice: `icicle:정밀 nova:집중 rime:제어 shard:정밀 mirror:방어 hail:마력량
      glacier:방어 thaw:회복력 crystal:제어 winter:의지 permafrost:감응 iceberg:마력량`,
    storm: `chain:제어 maul:집중 static:감응 rod:협동 charge:지구력 thunder:마력량
      bolt:민첩 flash:제어 echo:감응 overload:의지 plasma:제어 tempest:마력량`,
    wind: `squall:감응 gust:기동 haste:협동 zephyr:회복력 draft:균형 tailwind:민첩
      razor:정밀 twister:제어 breeze:기동 vane:판단 vacuum:집중 whistle:감응`,
    nature: `vine:감응 nectar:회복력 thorn:방어 spores:제어 wolf:판단 forest:신앙
      oak:지구력 ivy:집중 swarm:마력량 sapling:협동 lotus:감응 fangs:정밀`,
    shadow: `drain:감응 curse:의지 shade:기동 assassin:정밀 shackle:제어 plague:마력량
      blood:회복력 nightmare:집중 specter:감응 omen:판단 eclipse:제어 void:마력량`,
    earth: `clay:방어 boulder:근력 wall:협동 quake:균형 sand:판단 spike:정밀
      fault:제어 sink:집중 obsidian:감응 golem:지구력 fort:의지 strata:마력량`,
    light: `aegis:신앙 mend:회복력 halo:방어 grace:협동 prism:제어 sunbeam:정밀
      oathLight:의지 judgment:판단 radiance:감응 sanctuary:마력량 crusade:신앙 dawn:신앙`
  };

  const rules = new Map();
  const catalogue = new Map(engine.skills.map(skill => [skill.id, skill]));
  const basics = {};
  const introductions = new Set(Object.values(introduction));
  for (const [element, list] of Object.entries(syllabus)) {
    const school = elements[element];
    const steps = list.split(/\s+/);
    steps.forEach((entry, i) => {
      const [id, attr] = entry.split(':');
      const skill = catalogue.get(id);
      if (skill?.element !== element || rules.has(id)) throw new Error('Invalid lesson for ' + id);
      const {group} = skill;
      const basic = !school && i === 0;
      if (basic) basics[group] = id;
      const tier = school ? i / 11 : Math.max(0, (i-1) / (steps.length-2));
      const family = Object.keys(talents).find(k => talents[k].includes(attr));
      const bonusAt = 8 + Math.round(8 * tier);
      // A trained weapon has its own foundation. Field practice also teaches four
      // introductory spells without requiring a term of formal magic lessons.
      const field = introductions.has(id) || id === 'maul';
      const level = basic || field ? 0 : school ? 7 * (1 + Math.floor(tier*9)) / 10 : 5 + Math.round(tier*13);
      const need = basic ? 1 : introductions.has(id) ? 24 : id === 'maul' ? 20 :
        school ? 22 + Math.round(tier*143) : 23 + Math.round(tier*229);
      rules.set(id, {id, group, element, school, attr, family, basic, bonusAt, level, need, field});
    });
  }

  function knows(p, id) {
    return rules.has(id) && !!p?.learning?.known.includes(id);
  }
  function equip(p, group, preferred) {
    if (rules.get(preferred)?.group === group && knows(p, preferred)) return preferred;
    return p?.learning?.known.find(id => rules.get(id)?.group === group) ?? null;
  }
  function target(p, id) {
    if (!p?.learning || (id !== null && (!rules.has(id) || knows(p, id)))) return false;
    p.learning.target = id;
    return true;
  }
  function acquire(state, id, week) {
    state.known.push(id);
    state.learned[id] = week;
    delete state.progress[id];
    if (state.target === id) state.target = null;
  }
  function init(p, s) {
    if (p.learning) return p.learning;
    const state = p.learning = {known:[], learned:{}, progress:{}, target:null, week:0, lastField:null};
    acquire(state, basics[s.best], 0);
    return state;
  }
  function levelOf(p, rule) {
    const value = rule.school ? p.mana : p.stats[rule.group];
    return Math.round((value || 0) * 10) / 10;
  }
  function status(p, id) {
    const r = rules.get(id);
    if (!r) return null;
    const state = p.learning, known = knows(p, id);
    const progress = known ? r.need : state?.progress[id] || 0;
    const current = levelOf(p,r);
    const course = r.school ? schools[r.school] : weapons[r.group] + ' 훈련';
    const attr = p.attrs[r.attr] || 0;
    const level = r.level;
    let requirement, hint;
    if (r.basic) {
      requirement = course + ' 또는 해당 무기 실전 1회';
      hint = '첫 수업에서 익히는 기본기';
    } else {
      if (introductions.has(id)) requirement = course + ' 1회 또는 실전 경험 누적';
      else if (id === 'maul') requirement = '실전 경험 누적 또는 마력 제어 훈련';
      else requirement = (r.school ? '마력 ' : '숙련 ') + current + '/' + level +
        ' · ' + r.attr + ' ' + attr + '/' + r.bonusAt + ' 달성 시 가속';
      hint = r.school ? course + ' · 집중 시 다른 마법 수업도 진척' : course + ' · 해당 무기 실전';
    }
    return {known, focused:state?.target === id, progress, need:r.need,
      percent:Math.floor(100*progress/r.need), requirement, hint, week:state?.learned[id] ?? null,
      talent:Math.max(state?.week || 0, p.history?.at(-1)?.week || 0) >= 8 ? p.talent : null,
      course, family:r.family, attr:r.attr, bonusAt:r.bonusAt, level, current};
  }

  // A fixed personal affinity for each technique. Looking at the catalogue or
  // changing focus does not consume randomness or alter future lessons.
  function affinity(seed, id) {
    let n = seed | 0;
    for (let i=0; i<id.length; i++) n = Math.imul(n ^ id.charCodeAt(i), 16777619);
    return (n ^ (n >>> 16)) & 3;
  }
  function practice(p, r, week, points) {
    const state = p.learning;
    const total = (state.progress[r.id] || 0) + points;
    if (total >= r.need && levelOf(p, r) >= r.level) acquire(state, r.id, week);
    else state.progress[r.id] = Math.min(total, r.need - 1);
  }
  function pace(p, r) {
    const personal = affinity(p.seed, r.id);
    const trained = p.attrs[r.attr] >= r.bonusAt ? 3 : 0;
    const talent = p.talent === r.family ? 2 : 0;
    return 4 + personal + trained + talent;
  }
  function train(p, s, what, week) {
    const state = init(p,s), before = state.known.length;
    state.week = Math.max(state.week, week);
    const weapon = Object.hasOwn(weapons, what);
    const magic = Object.hasOwn(schools, what);
    const foundation = weapon ? basics[what] : magic ? introduction[what] : null;
    if (foundation && !knows(p,foundation)) acquire(state,foundation,week);
    if (!weapon && !magic && !Object.hasOwn(core, what)) return [];
    for (const r of rules.values()) {
      if (r.basic || Object.hasOwn(state.learned,r.id)) continue;
      const focused = state.target === r.id;
      if ((weapon && r.group === what) || (magic && r.school === what)) {
        practice(p,r,week,pace(p,r) + (focused ? 16 : 0));
      } else if (magic && r.school && focused) {
        practice(p,r,week,12);
      } else if (core[what]?.includes(r.attr) && state.progress[r.id]) {
        // General training reinforces previous practice, never opens a new weapon.
        practice(p,r,week,focused ? 7 : 2);
      }
    }
    return state.known.slice(before);
  }
  function field(p, s, weapon, week, performance = {}, room = 0) {
    const state = init(p,s), before = state.known.length;
    // An expedition can teach consecutive encounters in the same calendar week.
    const previous=state.lastField;
    if (!Object.hasOwn(weapons,weapon) || (previous !== null && week < previous)) return [];
    if (week === previous && (!state.lastRoom || room !== state.lastRoom + 1)) return [];
    if (week !== previous && room > 1) return [];
    state.lastRoom = room;
    state.lastField = week;
    state.week = Math.max(state.week, week);
    const {damage, success, casts} = typeof performance === 'number' ? {damage:performance} : performance;
    const used = new Set((casts || []).filter(id => knows(p,id)).map(id => rules.get(id).element));
    const result = (success ? 3 : 0) + Math.min(4, Math.floor(Math.max(0, damage || 0)/80));
    if (!knows(p,basics[weapon])) acquire(state,basics[weapon],week);
    if (!equip(p,'magic')) acquire(state,'chain',week);
    for (const r of rules.values()) {
      if (r.basic || Object.hasOwn(state.learned,r.id)) continue;
      const focused = state.target === r.id;
      const practiced = used.has(r.element);
      const gain = points => practice(p,r,week,room ? Math.ceil(points*.55) : points);
      if (r.group === weapon) {
        gain(pace(p,r) + result + (practiced ? 3 : 0) + (focused ? 16 : 0));
      } else if (r.school && (practiced || r.field || focused)) {
        const base = r.id === 'maul' ? 10 : r.field ? 6 : 0;
        gain(base + (practiced ? 4 + result : 0) + (focused ? 10 : 0));
      }
    }
    return state.known.slice(before);
  }

  return {init, train, field, knows, status, equip, target};
})();
if (typeof module !== 'undefined') module.exports = Learning;

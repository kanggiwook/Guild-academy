// Student IDs are positions in a class. Only old saves use IDs as sprite indices.
const Students = (() => {
  const engine = typeof module === 'undefined' ? Engine : require('./engine.js');
  const keys = Object.keys(engine.initial());
  const oldKeys = keys.slice(0, 3);
  const addedKeys = keys.slice(3);
  const grades = ['S', 'A', 'B', 'C'];
  const origins = [
    '용병단 견습생', '숲지기의 딸', '항구의 심부름꾼', '탑의 서고지기',
    '산맥의 대장장이', '국경의 길잡이', '도시의 지도 제작자', '약초상 견습생',
    '여관의 심부름꾼', '설원의 사절', '투기장 수습생', '마구간의 기수',
    '호숫가의 사냥꾼', '왕도 경비대 견습생', '고원의 목동', '행상단 호위병',
    '수로지기 조수', '섬마을의 어부', '극단의 곡예사', '신전의 수련생',
    '은광의 광부', '동굴 탐사대 조수', '동부의 수습 기사', '남부의 궁정 악사',
    '북항의 세관 서기', '강변의 갈대 바구니 장인', '서쪽 초소의 전령', '대리석 채석장 견습생',
    '관측소의 별자리 기록원', '고개 마을의 우물지기', '운하의 나룻배 조타수', '양털 시장의 염색공',
    '석궁 공방 견습생', '상아탑의 문헌 복원사', '산사면의 송진 채집꾼', '왕립 극장의 의상 수선공',
    '해안 철새 관측원', '회색 성벽의 보초', '귀리 농장의 탈곡공', '유적지의 탁본 제작자',
    '북쪽 산길의 짐꾼', '향신료 항로의 회계원', '추모 정원의 석공', '구리 주화 감정원',
    '변두리 사과원의 접목공', '달무리 늪의 약초 감별사', '강 상류의 수달 조사원', '붉은 사구의 천막 재봉사',
    '황야 우편 기수', '수정등 공방 견습생', '북벽 봉화지기', '백사장 난파선 잠수부',
    '들판 수문 관리인', '유리온실 정원사', '서부 풍차 수리공', '갈대섬 뱃사공',
    '바람절벽 연 제작자', '월광 수도원 필사생', '화산재 평원 측량사', '안개항 등대지기',
    '붉은 협곡 밧줄 교관', '왕립 양봉원 관리인', '소금길 낙타몰이', '해안 신호탑 견습생',
    '난류 해협 구난대원', '청동 극장 무대감독', '얼음호수 썰매꾼', '남쪽 제방 도예가',
    '물푸레 숲 버섯 채집꾼', '황금 벌판 종자 감별사', '성문 자물쇠 장인', '별지도 인쇄소 견습생'
  ];

  const bestOf = stats => Object.keys(stats).reduce((a,b) => stats[a] > stats[b] ? a : b);
  const tuition = level => 70 + 10 * (level - 9);
  function oldTuition(level, grade) {
    return 70 + 5 * (level - 11) + (grade === 'S' ? 30 : grade === 'A' ? 15 : 5);
  }
  const byWeapon = list => Object.fromEntries(list.map((value, i) => [keys[i], value]));
  const genderFor = index => index % 2 ? 'female' : 'male';

  // Old saves have no seed for the five additional weapons. Rotate only the new entries
  // so that imported students keep their best weapon, training record and admission cost.
  function upgrade(s) {
    if (!s?.stats || !s.aptitude || addedKeys.some(k => Object.hasOwn(s.stats,k) || Object.hasOwn(s.aptitude,k))) return s;
    const stats = { ...s.stats }, aptitude = { ...s.aptitude };
    const offset = s.id + (s.look?.colors ?? 0);
    for (const [i, key] of addedKeys.entries()) {
      stats[key] = [6,5,4,7,3][(offset + i) % 5];
      aptitude[key] = ['A','B','C','B','A'][(offset + i) % 5];
    }
    return { ...s, stats, aptitude };
  }

  // v0.3 saves store a numeric ID in place of a full profile.
  const legacyNames = ('레온 리아 카이 루나 자이드 로제 테오 유리 로빈 셀린 이안 하나 '+
    '시온 프레야 도윤 나디아 루카 미아 에릭 레이나 휴고 아린 단테 노아 '+
    '에단 마리 니콜라이 엘라 반 세라 오웬 피오나 알렌 루비 진 카밀라 '+
    '가온 미라 카를 엘리오나 미겔 샤론 노엘 리브 타릭 에린 라울 소피').split(' ');
  const all = legacyNames.map((name, id) => {
    const start = id === 0 ? [14,4,2] : [5+id%3, 7+(id*3)%5, 11+(id*5)%4];
    const ranks = id === 0 ? ['C','S','A'] : ['S','A',id%2?'C':'B'];
    const stats = byWeapon(oldKeys.map((_,i) => start[(i+id+Math.floor(id/6))%3]));
    const aptitude = byWeapon(oldKeys.map((_,i) => ranks[(i+Math.floor(id/3))%3]));
    const best = bestOf(stats);
    return upgrade({id, name, origin:origins[id%24], gender:genderFor(id), stats, aptitude, best,
      cost:oldTuition(stats[best], aptitude[best])});
  });

  // Each stem has its own set of endings so that generated names read naturally in Korean.
  function namePool(lines) {
    const values = lines.flatMap(line => {
      const [stem, ...endings] = line.split(' ');
      return endings.map(end => stem + end);
    });
    return [...new Set(values)];
  }
  const maleNames = namePool([
    '레 온 이븐 이든 오넬 나르 도릭 빈 오니스', '카 일 이 덴 르딘 미르 이안 시우스 이렌',
    '루 카 켄 시안 시우스 벤 도빅 이스 카스', '에 릭 단 밀 덴 드윈 르빈 리온 이든',
    '테 오 른 온 이든 레온 리안 오도르 이온', '세 드릭 이든 바스 르반 바스찬 라딘 오 티스',
    '알 렌 빈 프레드 베르 비온 폰스 타이르 데온', '엘 리오 리안 빈 덴 드릭 로이 르반 라스',
    '아 렌 르만 실 반 벨 셀 드리안 르덴', '로 빈 웬 넌 이드 랑 디온 빈슨 안',
    '리 온 암 안 오 넬 카르 오넬 차드', '이 안 반 든 오스 그니스 사크 리온 스칸',
    '도 렌 윤 현 하 빈 미닉 리안 르만', '시 온 우 현 윤 안 리우스 몬 드',
    '유 진 안 리 엘 한 건 하 리안', '라 울 이안 비 르스 시드 미르 파엘 자르',
    '다 빈 니엘 리온 미안 렌 리우스 빗 니르', '오 웬 스카 르딘 르반 리온 딘 르페오 스틴',
    '마 일로 르코 르셀 테오 르틴 리우스 티아스 르크', '제 이스 이든 논 노 스퍼 라드 로드 르만',
    '벨 몬트 라드 카스 로스 딘 티안 탄 리온', '노 아 엘 아르 에르 르딘 르만 바 르덴',
    '바 실 스코 르토 로 르트 르크 스티안 이런', '하 준 란 칸 륜 민 루 진 온',
    '가 온 브리엘 빈 율 렌 람 윤 우스', '키 란 안 르 이스 리안 르안 로스 온',
    '브 란 라이언 렌든 루노 레넌 룩스 리안 리튼', '사 울 이먼 르곤 무엘 리온 샤 일러스 르딘'
  ]);
  const femaleNames = namePool([
    '엘 리아 리사 레나 리제 라 비아 리나 루아', '세 라 린 레나 레네 리아 나 리카 레아',
    '마 리 리사 야 렌 리엘 리나 틸다 리안', '유 리 나 진 라 리아 리엘 하 민',
    '아 린 리아 델라 나 이린 벨라 르미 사나', '리 아 나 사 안느 네아 오나 엘 베카',
    '루 나 비 시 시아 미 네아 아 시엘', '소 피 아 윤 레나 라 피아 민 렐',
    '레 아 나 이나 이라 베카 티아 티샤 오나', '로 제 사 지 아 젤 리아 웬나 젤린',
    '미 아 라 레나 유 카 엘라 리엘 라벨', '에 리카 미 리나 스텔 린 델 바 밀리',
    '시 아 온 은 리아 에나 벨 라 엘라', '이 리스 네스 사벨 리아 벨린 브 솔 라',
    '라 나 니아 비니아 키아 일라 엘 이아 라', '나 디아 라 민 레아 나 오미 윤 리',
    '카 밀라 티아 리나 렌 야 이아 멜리아 타리나', '클 라라 레아 로에 레오 라리스 라리사 레어 레멘스',
    '벨 라 리아 린다 로나 리나 베트 미아 리사', '오 필리아 리아 로라 데트 리비아 세아 팔 렐리아',
    '하 나 린 은 윤 니 루 나엘 영', '다 프네 혜 린 리아 나 빈 연 미아',
    '실 비아 베라 비 베나 비나 베린 라 레아', '프 레야 리아 란시스 리실라 리다 란카 레시아 리나',
    '티 아 나 아라 아나 엘라 파니 리아 나엘', '네 리사 리아 라 리나 아 베아 리 사',
    '피 오나 아 비 아나 엘라 오라 아라 아린', '비 비안 올레타 아 앙카 비아나 오라 비카 올라'
  ]).filter(name => !maleNames.includes(name));

  // An absent trait means a legacy profile with the exact original training rules.
  const traits = new Map([
    ['승부욕 · 검술 훈련 +0.2', w => w === 'sword' ? 0.2 : 0],
    ['침착함 · 창술 훈련 +0.2', w => w === 'spear' ? 0.2 : 0],
    ['집중력 · 궁술 훈련 +0.2', w => w === 'bow' ? 0.2 : 0],
    ['민첩함 · 단검 훈련 +0.2', w => w === 'dagger' ? 0.2 : 0],
    ['대담함 · 도끼 훈련 +0.2', w => w === 'axe' ? 0.2 : 0],
    ['뚝심 · 망치 훈련 +0.2', w => w === 'hammer' ? 0.2 : 0],
    ['책임감 · 방패 훈련 +0.2', w => w === 'shield' ? 0.2 : 0],
    ['유연함 · 지팡이 훈련 +0.2', w => w === 'staff' ? 0.2 : 0],
    ['끈기 · 같은 무기 연속 훈련 +0.2', (w,i,p) => p[i-1] === w ? 0.2 : 0],
    ['호기심 · 훈련 무기 변경 시 +0.3', (w,i,p) => keys.includes(p[i-1]) && p[i-1] !== w ? 0.3 : 0],
    ['적응력 · 무기별 첫 훈련 +0.3', (w,i,p) => p.indexOf(w) === i ? 0.3 : 0],
    ['열정 · 첫 2주 훈련 +0.2', (_,i) => i < 2 ? 0.2 : 0],
    ['대기만성 · 3주 차부터 +0.2', (_,i) => i >= 2 ? 0.2 : 0],
    ['성실함 · 매주 훈련 +0.1', () => 0.1],
    ['탐구심 · 숙련 10 미만 훈련 +0.2', (_,i,p,level) => level < 10 ? 0.2 : 0],
    ['완벽주의 · 숙련 10 이상 훈련 +0.2', (_,i,p,level) => level >= 10 ? 0.2 : 0],
    ['자신감 · 주특기 훈련 +0.2', (w,i,p,level,s) => w === s.best ? 0.2 : 0]
  ]);

  function lesson(student, stats, plan, i) {
    const w = plan[i];
    if (!keys.includes(w)) return stats;
    const next = engine.train(stats, w, student.aptitude[w]);
    const bonus = traits.get(student.trait);
    if (bonus) next[w] = Math.round((next[w] + bonus(w, i, plan, stats[w], student)) * 10) / 10;
    return next;
  }

  function train(profile, plan) {
    const student = upgrade(profile);
    return plan.reduce((stats, _, i) => lesson(student, stats, plan, i), student.stats);
  }

  // The calendar may already have applied fatigue, injuries or a teacher's bonus.
  // Use its current levels for the soft cap and the prior lessons only for traits.
  function gain(profile, stats, past, w) {
    if (!keys.includes(w)) return 0;
    const student = upgrade(profile);
    const current = { ...student.stats, ...stats };
    const next = lesson(student, current, [...past, w], past.length);
    return Math.round((next[w] - current[w]) * 10) / 10;
  }

  function generate(seed) {
    if (!Number.isInteger(seed) || seed < 0 || seed > 0xffffffff) throw new RangeError('Expected a uint32 seed');
    // Local Mulberry32 stream. Previewing another class cannot change this class's random sequence.
    let state = seed;
    function random(limit) {
      state = (state + 0x6d2b79f5) >>> 0;
      let x = Math.imul(state ^ (state >>> 15), state | 1);
      x ^= x + Math.imul(x ^ (x >>> 7), x | 61);
      return Math.floor(((x ^ (x >>> 14)) >>> 0) / 4294967296 * limit);
    }
    function shuffle(source) {
      const result = [...source];
      for (let i = result.length - 1; i > 0; i--) {
        const j = random(i + 1);
        [result[i], result[j]] = [result[j], result[i]];
      }
      return result;
    }
    const ids = Array.from({ length: 72 }, (_, i) => i);
    const heads = shuffle(ids);
    const bodies = [0,1].map(parity => shuffle(ids.filter(id => id % 2 === parity)));
    const names = [shuffle(maleNames), shuffle(femaleNames)];
    const backgrounds = shuffle(origins);
    const daughter = backgrounds.indexOf('숲지기의 딸');
    if (heads[daughter] % 2 === 0) {
      const other = ids.filter(i => heads[i] % 2)[random(36)];
      [backgrounds[daughter], backgrounds[other]] = [backgrounds[other], backgrounds[daughter]];
    }
    // Keep an affordable group, then roll each proficiency separately.
    const rolls=[],used=new Set(),kinds=[...traits.keys()];
    while(rolls.length<ids.length){
      const top=rolls.length<8?9:9+random(6);
      const levels=shuffle([top,5+random(4),5+random(4),5+random(4),
        2+random(3),2+random(3),2+random(3),2+random(3)]);
      const key=levels.join('/');
      if(used.has(key))continue;
      used.add(key);rolls.push(levels);
    }
    const profiles=shuffle(rolls);
    return ids.map(id => {
      const head = heads[id], parity = head % 2;
      const stats = byWeapon(profiles[id]);
      const aptitude = byWeapon(shuffle([...grades, ...grades]));
      const best = bestOf(stats);
      return {
        id, name: names[parity].pop(), origin: backgrounds[id], gender: genderFor(head),
        stats, aptitude, best, cost: tuition(stats[best]), trait: kinds[random(kinds.length)],
        look: { head, body: bodies[parity].pop(), colors: 1 + random(65535), gear: random(8) }
      };
    });
  }

  const integer = (n, min, max) => Number.isInteger(n) && n >= min && n <= max;
  const record = (x, fields) => !!x && typeof x === 'object' && !Array.isArray(x) &&
    Object.keys(x).length === fields.length && fields.every(key => Object.hasOwn(x, key));
  const fields = ['id','name','origin','gender','stats','aptitude','best','cost','trait','look'];
  function valid(s) {
    if (!record(s, fields) || !integer(s.id, 0, 71) || !record(s.look, ['head','body','colors','gear'])) return false;
    const schema = record(s.stats, oldKeys) ? oldKeys : keys;
    if (!record(s.stats, schema) || !record(s.aptitude, schema)) return false;
    const { head, body, colors, gear } = s.look;
    const levels = Object.values(s.stats);
    if (!levels.every(Number.isInteger)) return false;
    levels.sort((a,b) => a - b);
    const ranks = Object.values(s.aptitude);
    const safe = integer(head, 0, 71) && integer(body, 0, 71) && head % 2 === body % 2 &&
      integer(colors, 1, 65535) && integer(gear, 0, 7) && s.gender === genderFor(head) &&
      typeof s.name === 'string' && /^[가-힣]{2,4}$/u.test(s.name) && origins.includes(s.origin) &&
      traits.has(s.trait) && integer(levels[0], 2, 4) && integer(levels.at(-2), 5, 8) && integer(levels.at(-1), 9, 14) &&
      ranks.every(r => grades.includes(r)) && ranks.includes('S') && ranks.includes('A') && new Set(ranks).size >= 3 &&
      s.best === bestOf(s.stats);
    if (!safe) return false;
    if (schema === keys && s.cost === tuition(s.stats[s.best])) return true;
    // Only migrated profiles retain the original fee, even after a second save.
    if (!oldKeys.includes(s.best) || s.cost !== oldTuition(s.stats[s.best], s.aptitude[s.best])) return false;
    if (schema === oldKeys) return true;
    const migrated = upgrade({id:s.id, look:s.look, stats:{}, aptitude:{}});
    return addedKeys.every(k => s.stats[k] === migrated.stats[k] && s.aptitude[k] === migrated.aptitude[k]);
  }

  function eligible(ids, roster = all) {
    return Array.isArray(ids) && Array.isArray(roster) && ids.length === 3 && new Set(ids).size === 3 &&
      Array.from(ids).every(i => integer(i, 0, roster.length - 1) && roster[i]?.id === i && integer(roster[i].cost, 1, 300)) &&
      ids.reduce((n,i) => n + roster[i].cost, 0) <= 300;
  }
  return { all, keys, grades, generate, train, gain, eligible, valid, upgrade };
})();
if (typeof module !== 'undefined') module.exports = Students;

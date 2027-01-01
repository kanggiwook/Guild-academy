// 한 주 단위 육성, 0.1초 단위 수로 실습
const Engine = (() => {
  const initial = () => ({ sword: 14, spear: 4, bow: 2 });
  const round = n => Math.round(n * 10) / 10;

  function train(stats, weapon, grade) {
    const rates = { S: 1.5, A: 1.25, B: 1, C: 0.8 };
    const rank = typeof grade === 'string' && Object.hasOwn(rates, grade)
      ? grade : { sword: 'C', spear: 'S', bow: 'A' }[weapon];
    const rate = rates[rank];
    // 숙련 12부터 같은 진도를 나가는 데 두 배의 시간이 든다.
    const level = stats[weapon];
    const amount = level >= 12 ? rate / 2 : Math.min(rate, (12 - level + rate) / 2);
    return { ...stats, [weapon]: round(level + amount) };
  }

  const names = { leon: '레온', vet: '베테랑', herb: '약초사',
    g1: '고블린 전사', g2: '투석병', g3: '습격병' };
  const distance = (a, b) => Math.hypot(b.x - a.x, b.y - a.y);
  const hues = {
    sword: '#ff995e', spear: '#50dacc', bow: '#b9e666', fire: '#ff7958', ice: '#80d9ff',
    storm: '#bd9cff', earth: '#e7ab68', wind: '#6ef5d3', light: '#ffe38a', shadow: '#c78bff', nature: '#8fe57b'
  };
  const originalElement = { nova: 'ice', chain: 'storm', haste: 'wind', mend: 'light', aegis: 'light', drain: 'shadow' };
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
  ].map(([group, id, name, desc, cd]) => {
    const element = originalElement[id] || group;
    return { id, group, name, desc, cd, fx: id, element, hue: hues[element] };
  });

  // 속성, 식별자, 이름, 연출, 재사용 시간(초), 거리, 우선 대상, 순서대로 실행할 효과
  const techniques = [
    ['sword', 'duel', '결투', 'rush', 5, 96, 'strong', [['dash', 19], ['taunt', 20]]],
    ['sword', 'avenger', '보복검', 'riposte', 5, 78, 'near', [['wound', 14], ['brace', 9]]],
    ['sword', 'wheel', '회전참', 'cleave', 5, 78, 'near', [['splash', 13, 90], ['pulse', 7, 90, 8]]],
    ['sword', 'fang', '쌍아', 'flurry', 4, 58, 'focus', [['hit', 14], ['rebound', 10]]],
    ['sword', 'pommel', '자루치기', 'thrust', 4, 68, 'threat', [['hit', 13], ['stun', 12]]],
    ['sword', 'rescue', '구원참', 'rush', 6, 134, 'flank', [['dash', 17], ['escort', 15]]],
    ['sword', 'shred', '갑옷깨기', 'rend', 5, 60, 'strong', [['hit', 15], ['expose', 30, 5]]],
    ['sword', 'tide', '파도검', 'cleave', 5, 88, 'near', [['splash', 14, 85], ['push', 38]]],
    ['sword', 'oath', '맹세의 검', 'banner', 7, 72, 'near', [['hit', 14], ['party', 8], ['rally', 30, 3]]],
    ['sword', 'moon', '달빛베기', 'execute', 5, 80, 'weak', [['finish', 12], ['recover', 12]]],
    ['sword', 'blitz', '섬광참', 'rush', 5, 115, 'focus', [['dash', 10], ['combo', 5, 3, 2]]],
    ['sword', 'fissure', '균열검', 'rend', 6, 65, 'near', [['hit', 13], ['erupt', 22, 86, 14]]],
    ['sword', 'sentinel', '파수검', 'riposte', 6, 94, 'threat', [['hit', 11], ['thorn', 32, 8]]],
    ['sword', 'vortex', '소용돌이', 'sweep', 6, 105, 'crowd', [['splash', 12, 95], ['gather', 32]]],
    ['sword', 'vamp', '흡혈검', 'drain', 4, 68, 'focus', [['hit', 20], ['recover', 16]]],
    ['sword', 'scissor', '교차베기', 'flurry', 4, 85, 'weak', [['hit', 12], ['echo', 13, 7]]],
    ['sword', 'fervor', '투지', 'haste', 7, 86, 'near', [['hit', 15], ['empower', 45, 6]]],
    ['sword', 'verdict', '심판검', 'execute', 5, 78, 'weak', [['finish', 16], ['stun', 7]]],
    ['spear', 'harpoon', '작살', 'pierce', 5, 174, 'archer', [['hit', 19], ['pull', 50]]],
    ['spear', 'palisade', '방책', 'banner', 6, 120, 'threat', [['hit', 10], ['escort', 14], ['root', 20]]],
    ['spear', 'rampart', '철벽창', 'sweep', 6, 100, 'near', [['splash', 10, 100], ['repel', 34]]],
    ['spear', 'angler', '낚아채기', 'skewer', 5, 158, 'flank', [['hit', 16], ['pull', 35], ['stun', 7]]],
    ['spear', 'fork', '갈래창', 'pierce', 5, 130, 'focus', [['hit', 16], ['split', 8]]],
    ['spear', 'lance', '기병창', 'rush', 6, 150, 'strong', [['dash', 21], ['push', 40]]],
    ['spear', 'briar', '가시창', 'rend', 5, 112, 'near', [['hit', 10], ['bleed', 4, 3], ['slow', 25]]],
    ['spear', 'anchor', '닻내리기', 'pin', 6, 135, 'crowd', [['splash', 10, 90], ['bind', 90, 18]]],
    ['spear', 'serpent', '뱀의 창', 'venom', 6, 135, 'weak', [['hit', 8], ['poison', 5, 4]]],
    ['spear', 'gale', '질풍찌르기', 'thrust', 5, 118, 'near', [['combo', 6, 4, 3], ['empower', 24, 4]]],
    ['spear', 'standard', '진군의 깃발', 'banner', 6, 138, 'focus', [['hit', 14], ['reset', 1], ['protect', 11]]],
    ['spear', 'drill', '나선창', 'skewer', 5, 125, 'strong', [['ratio', 16], ['echo', 9, 7]]],
    ['spear', 'cast', '투창', 'snipe', 5, 248, 'far', [['distance', 9], ['delay', 8]]],
    ['spear', 'forked', '쌍룡창', 'double', 6, 149, 'far', [['hit', 18], ['rebound', 15], ['delay', 5]]],
    ['spear', 'hook', '갈고리창', 'pin', 5, 132, 'threat', [['hit', 13], ['root', 15], ['expose', 25, 4]]],
    ['spear', 'stomp', '땅울림', 'sweep', 6, 112, 'near', [['splash', 9, 112], ['pulse', 12, 112, 10], ['delay', 9]]],
    ['spear', 'vanguard', '선봉창', 'thrust', 4, 112, 'focus', [['hit', 14], ['reset', 0]]],
    ['spear', 'trident', '삼지창', 'pierce', 6, 144, 'crowd', [['hit', 14], ['blast', 11, 108]]],
    ['bow', 'ricochet', '도탄', 'double', 5, 225, 'near', [['hit', 13], ['rebound', 12], ['echo', 6, 6]]],
    ['bow', 'hunter', '추적화살', 'mark', 5, 230, 'flank', [['hit', 13], ['expose', 35, 4], ['root', 9]]],
    ['bow', 'hawk', '매의 눈', 'snipe', 5, 318, 'weak', [['finish', 16], ['delay', 8]]],
    ['bow', 'barrage', '집중사격', 'flurry', 6, 205, 'focus', [['combo', 6, 5, 4]]],
    ['bow', 'burst', '폭발화살', 'rain', 6, 220, 'crowd', [['hit', 11], ['erupt', 17, 92, 12]]],
    ['bow', 'frostTip', '서리깃', 'snare', 6, 220, 'strong', [['hit', 16], ['slow', 40], ['delay', 8]]],
    ['bow', 'signal', '신호탄', 'banner', 6, 235, 'focus', [['hit', 13], ['rally', 40, 3]]],
    ['bow', 'smoke', '연막탄', 'sweep', 6, 210, 'threat', [['splash', 9, 85], ['blind', 85, 25]]],
    ['bow', 'needle', '침묵의 화살', 'pin', 5, 325, 'archer', [['hit', 19], ['delay', 14], ['weaken', 20]]],
    ['bow', 'longbow', '장궁 저격', 'snipe', 6, 336, 'far', [['distance', 14], ['root', 14]]],
    ['bow', 'toxic', '독안개', 'venom', 7, 206, 'crowd', [['splash', 7, 100], ['cloud', 100, 4, 3]]],
    ['bow', 'resin', '송진화살', 'rend', 5, 215, 'focus', [['hit', 12], ['burn', 5, 3]]],
    ['bow', 'feint', '유인사격', 'rush', 5, 178, 'near', [['hit', 16], ['retreat', 42], ['slow', 25]]],
    ['bow', 'bounty', '포상화살', 'execute', 6, 236, 'weak', [['finish', 16], ['nurse', 15]]],
    ['bow', 'harrier', '견제사격', 'double', 4, 232, 'flank', [['hit', 10], ['echo', 9, 5], ['push', 24]]],
    ['bow', 'windshot', '바람깃', 'pierce', 5, 252, 'far', [['hit', 13], ['line', 14]]],
    ['bow', 'beacon', '수호화살', 'aegis', 6, 222, 'threat', [['hit', 16], ['escort', 13], ['protect', 9]]],
    ['bow', 'corrode', '부식화살', 'mark', 6, 236, 'strong', [['hit', 9], ['expose', 40, 4], ['poison', 3, 4]]],
    ['fire', 'fireball', '화염구', 'rain', 6, 208, 'crowd', [['splash', 13, 95], ['burn', 4, 3]]],
    ['fire', 'meteor', '유성낙하', 'nova', 8, 288, 'strong', [['hit', 9], ['erupt', 24, 118, 15]]],
    ['fire', 'forge', '불의 담금질', 'banner', 7, 169, 'focus', [['hit', 12], ['empower', 45, 7], ['burn', 3, 2]]],
    ['fire', 'wildfire', '들불', 'venom', 8, 206, 'crowd', [['splash', 5, 138], ['scorch', 138, 5, 4]]],
    ['fire', 'ash', '잿빛 칼날', 'rend', 6, 184, 'weak', [['finish', 10], ['burn', 5, 3]]],
    ['fire', 'ember', '불씨', 'double', 4, 222, 'near', [['hit', 10], ['bloom', 12, 8]]],
    ['fire', 'flare', '홍염탄', 'snipe', 6, 278, 'far', [['hit', 18], ['burn', 4, 3], ['push', 26]]],
    ['fire', 'pyre', '화형', 'pin', 7, 226, 'flank', [['hit', 10], ['root', 24], ['burn', 6, 4]]],
    ['fire', 'torch', '횃불', 'aegis', 6, 180, 'threat', [['hit', 13], ['escort', 12], ['thorn', 25, 5], ['burn', 2, 2]]],
    ['fire', 'blaze', '화염폭풍', 'sweep', 7, 210, 'crowd', [['splash', 9, 116], ['pulse', 10, 116, 7]]],
    ['fire', 'phoenix', '봉황의 날개', 'mend', 8, 205, 'weak', [['hit', 17], ['restore', 13]]],
    ['fire', 'fuse', '도화선', 'mark', 6, 224, 'focus', [['hit', 7], ['expose', 24, 3], ['erupt', 17, 76, 20]]],
    ['ice', 'icicle', '고드름', 'thrust', 5, 173, 'strong', [['hit', 11], ['echo', 13, 8], ['slow', 20]]],
    ['ice', 'glacier', '빙하벽', 'aegis', 7, 199, 'flank', [['hit', 12], ['escort', 17], ['push', 48]]],
    ['ice', 'hail', '우박', 'rain', 7, 250, 'crowd', [['splash', 7, 114], ['pulse', 7, 114, 6], ['chill', 114, 25]]],
    ['ice', 'winter', '동장군', 'nova', 7, 216, 'strong', [['ratio', 17], ['stun', 14]]],
    ['ice', 'rime', '서리사슬', 'chain', 6, 210, 'near', [['hit', 14], ['arc', 9, 14]]],
    ['ice', 'permafrost', '영구동토', 'snare', 7, 185, 'crowd', [['splash', 11, 108], ['bind', 108, 28], ['weaken', 22]]],
    ['ice', 'shard', '얼음파편', 'pierce', 5, 181, 'weak', [['hit', 13], ['split', 7], ['slow', 19]]],
    ['ice', 'mirror', '얼음거울', 'riposte', 7, 168, 'threat', [['hit', 9], ['party', 9], ['thorn', 36, 6]]],
    ['ice', 'crystal', '수정감옥', 'pin', 6, 245, 'archer', [['hit', 14], ['stun', 24], ['slow', 38]]],
    ['ice', 'thaw', '해빙', 'mend', 6, 190, 'near', [['hit', 11], ['slow', 30], ['nurse', 19]]],
    ['ice', 'iceberg', '빙산', 'skewer', 6, 258, 'far', [['hit', 17], ['erupt', 13, 90, 12], ['root', 15]]],
    ['storm', 'thunder', '낙뢰', 'chain', 5, 235, 'strong', [['ratio', 19], ['delay', 11]]],
    ['storm', 'static', '정전기', 'mark', 6, 211, 'focus', [['hit', 9], ['expose', 35, 5], ['delay', 6]]],
    ['storm', 'overload', '과부하', 'nova', 7, 195, 'crowd', [['splash', 12, 92], ['silence', 92, 14]]],
    ['storm', 'tempest', '뇌우', 'rain', 8, 274, 'crowd', [['splash', 9, 132], ['pulse', 9, 132, 10], ['pulse', 6, 132, 20]]],
    ['storm', 'bolt', '전광석화', 'rush', 6, 181, 'near', [['dash', 15], ['reset', 0], ['stun', 8]]],
    ['storm', 'rod', '피뢰침', 'pin', 6, 240, 'flank', [['hit', 11], ['root', 18], ['blast', 12, 104]]],
    ['storm', 'charge', '충전', 'haste', 6, 177, 'focus', [['hit', 9], ['reset', 1], ['refresh', 8]]],
    ['storm', 'plasma', '플라스마', 'pierce', 6, 290, 'far', [['hit', 19], ['line', 10], ['delay', 8]]],
    ['storm', 'flash', '뇌광', 'snipe', 5, 266, 'archer', [['hit', 18], ['blind', 69, 24]]],
    ['storm', 'echo', '잔류전류', 'double', 6, 234, 'weak', [['hit', 14], ['combo', 4, 3, 8], ['delay', 5]]],
    ['storm', 'maul', '뇌신의 망치', 'execute', 7, 224, 'weak', [['finish', 15], ['blast', 13, 100]]],
    ['earth', 'quake', '지진', 'sweep', 7, 195, 'crowd', [['splash', 14, 125], ['chill', 125, 26]]],
    ['earth', 'boulder', '낙석', 'skewer', 6, 239, 'strong', [['hit', 24], ['delay', 12], ['push', 25]]],
    ['earth', 'wall', '성벽', 'aegis', 7, 172, 'threat', [['hit', 10], ['party', 14], ['push', 25]]],
    ['earth', 'fault', '단층', 'pierce', 6, 232, 'far', [['hit', 14], ['line', 12], ['root', 21]]],
    ['earth', 'sand', '모래폭풍', 'rain', 7, 226, 'crowd', [['splash', 11, 121], ['blind', 121, 33]]],
    ['earth', 'clay', '점토갑옷', 'banner', 6, 178, 'near', [['hit', 12], ['brace', 19], ['recover', 11]]],
    ['earth', 'spike', '돌송곳', 'thrust', 5, 217, 'flank', [['hit', 12], ['echo', 14, 6], ['root', 9]]],
    ['earth', 'sink', '모래늪', 'snare', 7, 251, 'flank', [['hit', 9], ['root', 30], ['slow', 54]]],
    ['earth', 'obsidian', '흑요석 파편', 'rend', 6, 205, 'strong', [['hit', 12], ['bleed', 4, 4], ['split', 5]]],
    ['earth', 'fort', '완강한 요새', 'riposte', 7, 190, 'threat', [['hit', 12], ['taunt', 31], ['brace', 23]]],
    ['earth', 'golem', '바위주먹', 'cleave', 5, 184, 'near', [['hit', 19], ['push', 55], ['stun', 6]]],
    ['earth', 'strata', '지층붕괴', 'nova', 7, 223, 'focus', [['hit', 7], ['erupt', 22, 115, 20], ['slow', 25]]],
    ['wind', 'gust', '돌개바람', 'sweep', 6, 205, 'crowd', [['splash', 11, 114], ['repel', 39]]],
    ['wind', 'tailwind', '순풍', 'haste', 7, 179, 'focus', [['hit', 9], ['rally', 35, 3], ['reset', 1]]],
    ['wind', 'vacuum', '진공파', 'pierce', 5, 248, 'far', [['distance', 8], ['pull', 52]]],
    ['wind', 'zephyr', '산들바람', 'mend', 6, 181, 'threat', [['hit', 10], ['restore', 9], ['refresh', 8]]],
    ['wind', 'twister', '회오리', 'nova', 7, 231, 'crowd', [['splash', 12, 126], ['gather', 46], ['pulse', 6, 86, 9]]],
    ['wind', 'draft', '상승기류', 'thrust', 6, 211, 'strong', [['hit', 15], ['stun', 16], ['pull', 22]]],
    ['wind', 'razor', '칼바람', 'rend', 6, 238, 'near', [['hit', 11], ['line', 9], ['bleed', 4, 3]]],
    ['wind', 'breeze', '질풍보', 'rush', 5, 201, 'flank', [['dash', 12], ['brace', 11], ['reset', 0]]],
    ['wind', 'vane', '풍향전환', 'snare', 6, 230, 'archer', [['hit', 14], ['pull', 43], ['delay', 16]]],
    ['wind', 'squall', '소나기', 'rain', 7, 219, 'crowd', [['splash', 8, 122], ['pulse', 13, 95, 8], ['nurse', 11]]],
    ['wind', 'whistle', '휘파람', 'mark', 6, 211, 'weak', [['hit', 9], ['expose', 34, 3], ['reset', 1]]],
    ['light', 'halo', '광륜', 'banner', 7, 195, 'near', [['hit', 12], ['party', 9], ['restore', 7]]],
    ['light', 'judgment', '천벌', 'execute', 6, 238, 'weak', [['finish', 16], ['nurse', 18], ['reset', 0]]],
    ['light', 'prism', '빛의 굴절', 'chain', 6, 226, 'focus', [['hit', 15], ['rebound', 9], ['nurse', 9]]],
    ['light', 'sunbeam', '태양광선', 'pierce', 7, 289, 'far', [['hit', 18], ['line', 13], ['restore', 7]]],
    ['light', 'oathLight', '성기사의 서약', 'riposte', 7, 178, 'threat', [['hit', 10], ['taunt', 26], ['recover', 18], ['escort', 15]]],
    ['light', 'grace', '은총', 'mend', 6, 206, 'flank', [['hit', 14], ['herbHeal', 17], ['escort', 9]]],
    ['light', 'radiance', '눈부신 섬광', 'nova', 7, 224, 'crowd', [['splash', 12, 123], ['silence', 123, 9], ['brace', 12]]],
    ['light', 'sanctuary', '성역', 'aegis', 7, 187, 'threat', [['hit', 13], ['protect', 15], ['escort', 16]]],
    ['light', 'crusade', '성전', 'haste', 7, 199, 'strong', [['hit', 12], ['rally', 35, 4], ['nurse', 10]]],
    ['light', 'dawn', '여명', 'snipe', 6, 264, 'archer', [['hit', 21], ['reset', 1], ['protect', 8]]],
    ['shadow', 'curse', '저주', 'mark', 6, 243, 'strong', [['hit', 8], ['expose', 42, 5], ['weaken', 42]]],
    ['shadow', 'assassin', '암살', 'execute', 6, 251, 'weak', [['finish', 14], ['combo', 5, 2, 3]]],
    ['shadow', 'eclipse', '일식', 'nova', 8, 218, 'crowd', [['splash', 11, 142], ['blind', 142, 42], ['delay', 8]]],
    ['shadow', 'shade', '그림자걸음', 'rush', 5, 197, 'focus', [['dash', 15], ['delay', 9], ['retreat', 25]]],
    ['shadow', 'plague', '역병', 'venom', 7, 232, 'weak', [['hit', 6], ['poison', 5, 4], ['rebound', 8]]],
    ['shadow', 'shackle', '영혼족쇄', 'pin', 6, 243, 'flank', [['hit', 11], ['root', 24], ['weaken', 28]]],
    ['shadow', 'nightmare', '악몽', 'snare', 7, 265, 'archer', [['hit', 13], ['stun', 16], ['bleed', 4, 3]]],
    ['shadow', 'specter', '유령검', 'flurry', 6, 219, 'focus', [['combo', 7, 3, 5], ['recover', 12]]],
    ['shadow', 'blood', '흡혈고리', 'drain', 6, 202, 'crowd', [['splash', 10, 98], ['recover', 22]]],
    ['shadow', 'void', '공허의 구멍', 'sweep', 7, 246, 'crowd', [['splash', 9, 139], ['gather', 40], ['erupt', 13, 74, 11]]],
    ['shadow', 'omen', '죽음의 징조', 'rend', 6, 211, 'weak', [['finish', 12], ['bloom', 18, 10]]],
    ['nature', 'vine', '덩굴채찍', 'pin', 6, 239, 'flank', [['hit', 15], ['root', 18], ['pull', 36]]],
    ['nature', 'forest', '숲의 숨결', 'mend', 7, 188, 'threat', [['hit', 11], ['restore', 10], ['escort', 12]]],
    ['nature', 'thorn', '가시덤불', 'riposte', 7, 203, 'near', [['hit', 12], ['thorn', 40, 6], ['root', 15]]],
    ['nature', 'spores', '포자구름', 'venom', 7, 232, 'crowd', [['splash', 6, 125], ['cloud', 125, 3, 4], ['chill', 125, 20]]],
    ['nature', 'nectar', '생명의 이슬', 'mend', 6, 174, 'near', [['hit', 11], ['nurse', 14], ['regen', 5, 3]]],
    ['nature', 'wolf', '늑대의 추격', 'flurry', 5, 218, 'weak', [['hit', 12], ['combo', 6, 2, 4], ['recover', 8]]],
    ['nature', 'swarm', '벌떼', 'rain', 7, 211, 'strong', [['combo', 4, 5, 4], ['weaken', 28]]],
    ['nature', 'sapling', '묘목방벽', 'banner', 7, 183, 'flank', [['hit', 9], ['party', 12], ['herbHeal', 16]]],
    ['nature', 'oak', '참나무 껍질', 'aegis', 7, 187, 'threat', [['hit', 11], ['protect', 18], ['regen', 6, 3]]],
    ['nature', 'ivy', '담쟁이덩굴', 'snare', 6, 227, 'crowd', [['splash', 10, 95], ['bind', 95, 15], ['poison', 4, 3]]],
    ['nature', 'lotus', '연꽃의 축복', 'drain', 7, 203, 'focus', [['hit', 14], ['nurse', 17], ['refresh', 8]]],
    ['nature', 'fangs', '맹독니', 'skewer', 6, 243, 'strong', [['ratio', 14], ['poison', 4, 4]]]
  ];
  const aims = {
    near: '가장 가까운 적', far: '가장 먼 적', flank: '습격병 우선', archer: '투석병 우선',
    weak: '체력 비율 최저', strong: '체력 최다', focus: '전술 우선', crowd: '밀집한 적',
    threat: '약초사와 가까운 적'
  };
  // 효과 수치는 전투와 설명에 함께 쓰며 지속 시간은 시뮬레이션 틱으로 보관한다.
  const details = {
    hit: n => n + ' 피해',
    dash: n => '돌진 후 ' + n + ' 피해',
    wound: n => n + ' + 시전자 손실 체력의 25% 피해',
    finish: n => n + ' + 적 손실 체력의 20% 피해',
    ratio: n => '적 잔여 체력의 ' + n + '% 피해(최소 10)',
    distance: n => n + ' + 거리 15당 1 피해',
    splash: (n, r) => '반경 ' + r + '에 ' + n + ' 피해',
    blast: (n, r) => '반경 ' + r + ' 내 다른 적에게 ' + n + ' 피해',
    pulse: (n, r, t) => t/10 + '초 뒤 대상 주변 ' + r + '에 ' + n + ' 피해',
    erupt: (n, r, t) => t/10 + '초 뒤 적중 지점 반경 ' + r + '에 ' + n + ' 피해',
    combo: (n, times, t) => t/10 + '초 간격 ' + n + ' 피해 × ' + times,
    echo: (n, t) => t/10 + '초 뒤 ' + n + ' 추가 피해',
    bloom: (n, t) => t/10 + '초 후 생존한 적 중 체력이 가장 낮은 적에게 ' + n + ' 피해',
    rebound: n => '가까운 다른 적에게 ' + n + ' 피해',
    split: n => '나머지 적에게 각 ' + n + ' 피해',
    line: n => '경로의 다른 적에게 ' + n + ' 피해',
    arc: (n, t) => '인접 적 1명에게 ' + n + ' 피해와 ' + t/10 + '초 기절',
    burn: (n, t) => t + '초간 매초 화상 ' + n,
    bleed: (n, t) => t + '초간 0.5초마다 출혈 ' + n,
    poison: (n, t) => t + '초간 매초 중독 ' + n,
    cloud: (r, n, t) => '반경 ' + r + '에 ' + t + '초간 매초 중독 ' + n,
    scorch: (r, n, t) => '반경 ' + r + '에 ' + t + '초간 매초 화상 ' + n,
    stun: t => t/10 + '초 기절',
    root: t => t/10 + '초 속박',
    slow: t => t/10 + '초간 이동 속도 절반',
    delay: t => '다음 공격 ' + t/10 + '초 지연',
    taunt: t => '시전자가 ' + t/10 + '초 도발',
    weaken: t => t/10 + '초간 적 공격력 4 감소',
    expose: (t, n) => t/10 + '초간 기본 공격으로 받는 피해 +' + n,
    bind: (r, t) => '반경 ' + r + '에 ' + t/10 + '초 속박',
    chill: (r, t) => '반경 ' + r + '의 이동 속도 ' + t/10 + '초간 절반',
    blind: (r, t) => '반경 ' + r + '의 적 공격력 ' + t/10 + '초간 4 감소',
    silence: (r, t) => '반경 ' + r + '의 공격 ' + t/10 + '초 지연',
    push: n => n + ' 밀치기',
    pull: n => n + ' 당기기',
    retreat: n => '시전자가 ' + n + ' 후퇴',
    repel: n => '반경 110 내 적을 ' + n + ' 밀치기',
    gather: n => '모든 적을 표적 쪽으로 ' + n + ' 당기기',
    escort: n => '약초사 보호막 ' + n,
    protect: n => '베테랑 보호막 ' + n,
    brace: n => '시전자 보호막 ' + n,
    party: n => '아군 전원 보호막 ' + n,
    nurse: n => '체력 비율 최저 아군 ' + n + ' 회복',
    restore: n => '아군 전원 ' + n + ' 회복',
    herbHeal: n => '약초사 ' + n + ' 회복',
    recover: n => '시전자 ' + n + ' 회복',
    regen: (n, t) => t + '초간 매초 가장 위급한 아군 ' + n + ' 회복',
    empower: (t, n) => t/10 + '초간 시전자 기본 공격 +' + n,
    rally: (t, n) => t/10 + '초간 아군 기본 공격 +' + n,
    thorn: (t, n) => t/10 + '초간 아군 피격 시 ' + n + ' 반사',
    reset: n => (n ? '베테랑' : '시전자') + ' 기본 공격 대기 초기화',
    refresh: t => '아군 기본 공격 대기 ' + t/10 + '초 단축'
  };
  const rules = new Map();
  for (const [element, id, name, fx, cd, range, aim, effects] of techniques) {
    const group = ['sword', 'spear', 'bow'].includes(element) ? element : 'magic';
    const condition = '거리 ' + range + ' 이내 · ' + aims[aim];
    const desc = condition + ' · ' + effects.map(([op, ...values]) => details[op](...values)).join(', ');
    skills.push({ id, group, name, desc, cd, fx, element, hue: hues[element] });
    rules.set(id, { range, aim, effects });
  }
  const elements = Object.keys(hues);
  skills.sort((a, b) => elements.indexOf(a.element) - elements.indexOf(b.element));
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
        stunned: 0, rooted: 0, marked: 0, poisoned: 0, bleeding: 0, ward: 0, shield: 0,
        burned: 0, slowed: 0, taunted: 0, weakened: 0, delay: 0, buffs: [], barriers: new Map() };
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
      if (u.taunted > tick && alive(leon)) return leon;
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
      if (u.burned > tick) return '화상';
      if (u.taunted > tick && alive(leon)) return '도발';
      if (u.slowed > tick) return '둔화';
      if (u.weakened > tick) return '약화';
      if (u.delay) return '지연';
      const active = u.buffs.find(b => b.until > tick);
      if (active) return active.label;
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
        for (const strength of u.barriers.values()) frame.shield += strength;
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
      for (const [source, strength] of t.barriers) {
        const blocked = Math.min(amount, strength);
        amount -= blocked;
        t.barriers.set(source, strength - blocked);
      }
      const damage = Math.min(t.hp, amount);
      t.hp -= damage;
      log(u, t, id, damage);
      if (reflect && alive(leon)) hit(leon, u, 8, 'riposte');
      if (alive(t) && tick < t.marked && id !== 'mark') hit(leon, t, 5, 'mark');
      if (!id) {
        for (const b of u.buffs) {
          if (b.until > tick && b.key === 'attack') hit(u, t, b.power, b.id);
        }
        for (const b of t.buffs) {
          if (b.until <= tick) continue;
          if (b.key === 'expose') hit(u, t, b.power, b.id);
          if (b.key === 'thorn') hit(leon, u, b.power, b.id);
        }
      }
      return damage;
    }

    function heal(t, amount, id) {
      const gain = Math.min(t.maxHp - t.hp, amount);
      t.hp += gain;
      log(leon, t, id, 0, gain);
    }

    // 동시 효과는 기술별로 따로 유지한다. 같은 기술을 갱신해도 중첩되지 않는다.
    function buff(u, id, key, label, duration, power) {
      u.buffs = u.buffs.filter(b => b.id !== id || b.key !== key);
      u.buffs.push({ id, key, label, until: tick + duration, power });
    }

    function schedule(after, fn) {
      const at = tick + after;
      if (!delayed.has(at)) delayed.set(at, []);
      delayed.get(at).push(fn);
    }

    function followUp(t, amount, id, interval, count) {
      for (let i = 1; i <= count; i++) schedule(i * interval, () => hit(leon, t, amount, id));
    }

    const lowest = list => list.filter(alive).sort((a, b) => a.hp / a.maxHp - b.hp / b.maxHp)[0];
    const around = (center, radius) => enemies.filter(u => alive(u) && distance(center, u) <= radius);
    function pickTarget({ range, aim }) {
      const options = priority.filter(u => alive(u) && distance(leon, u) <= range);
      if (!options.length) return;
      switch (aim) {
        case 'near': return nearest(leon, options);
        case 'far': return options.sort((a, b) => distance(leon, b) - distance(leon, a))[0];
        case 'threat': return nearest(herb, options);
        case 'weak': return lowest(options);
        case 'strong': return options.sort((a, b) => b.hp - a.hp)[0];
        case 'flank': return options.includes(g3) ? g3 : options[0];
        case 'archer': return options.includes(g2) ? g2 : options[0];
        case 'crowd': return options.sort((a, b) => around(b, 100).length - around(a, 100).length)[0];
        default: return options[0];
      }
    }

    // 밀치기와 돌진은 다리의 가로축을 따르며 다른 유닛을 관통하지 않는다.
    function shift(u, amount) {
      let x = u.x + amount;
      for (const other of units) {
        if (other === u || !alive(other) || Math.abs(u.y - other.y) >= 30) continue;
        if (amount > 0 && other.x > u.x) x = Math.min(x, Math.max(u.x, other.x - 30));
        if (amount < 0 && other.x < u.x) x = Math.max(x, Math.min(u.x, other.x + 30));
      }
      u.x = Math.min(440, Math.max(40, x));
    }

    function perform(id, t, effects) {
      const strike = (u, amount) => hit(leon, u, amount, id);
      const others = () => enemies.filter(u => alive(u) && u !== t);
      const displace = (u, n) => shift(u, (u.x < leon.x ? -1 : 1) * n);
      const apply = (u, key, time) => { u[key] = Math.max(u[key], tick + time); };
      const shield = (u, amount) => {
        if (!alive(u)) return;
        u.barriers.set(id, amount);
        log(leon, u, id, 0);
      };
      const restore = (u, amount) => {
        if (u && alive(u) && u.hp < u.maxHp) heal(u, amount, id);
      };
      const dot = (u, key, amount, seconds, interval = 10) => {
        apply(u, key, seconds * 10);
        followUp(u, amount, id, interval, seconds * 10 / interval);
      };
      const damageArea = (center, n, radius) => {
        for (const u of around(center, radius)) strike(u, n);
      };
      for (const [op, n, a, b] of effects) {
        switch (op) {
          case 'hit': strike(t, n); break;
          case 'dash':
            shift(leon, Math.sign(t.x - leon.x) * Math.max(0, Math.abs(t.x - leon.x) - 36));
            strike(t, n);
            break;
          case 'wound': strike(t, n + Math.floor((leon.maxHp - leon.hp) / 4)); break;
          case 'finish': strike(t, n + Math.floor((t.maxHp - t.hp) / 5)); break;
          case 'ratio': strike(t, Math.max(10, Math.round(t.hp * n / 100))); break;
          case 'distance': strike(t, n + Math.floor(distance(leon, t) / 15)); break;
          case 'splash': damageArea(t, n, a); break;
          case 'blast':
            for (const u of around(t, a)) if (u !== t) strike(u, n);
            break;
          case 'pulse': schedule(b, () => damageArea(t, n, a)); break;
          case 'erupt': {
            const point = { x: t.x, y: t.y };
            schedule(b, () => damageArea(point, n, a));
            break;
          }
          case 'combo': strike(t, n); followUp(t, n, id, b, a - 1); break;
          case 'echo': followUp(t, n, id, a, 1); break;
          case 'bloom':
            schedule(a, () => {
              const foe = enemies.filter(alive).sort((x, y) => x.hp - y.hp)[0];
              if (foe) strike(foe, n);
            });
            break;
          case 'rebound':
          case 'arc': {
            const foe = nearest(t, others());
            if (foe) {
              if (op === 'arc') apply(foe, 'stunned', a);
              strike(foe, n);
            }
            break;
          }
          case 'split': for (const u of others()) strike(u, n); break;
          case 'line':
            for (const u of others()) {
              const k = (u.x - leon.x) / (t.x - leon.x);
              if (k > 0 && k < 1 && Math.abs(u.y - leon.y - k * (t.y - leon.y)) <= 46) strike(u, n);
            }
            break;
          case 'burn': dot(t, 'burned', n, a); break;
          case 'bleed': dot(t, 'bleeding', n, a, 5); break;
          case 'poison': dot(t, 'poisoned', n, a); break;
          case 'cloud':
          case 'scorch':
            for (const u of around(t, n)) dot(u, op === 'cloud' ? 'poisoned' : 'burned', a, b);
            break;
          case 'stun': apply(t, 'stunned', n); break;
          case 'root': apply(t, 'rooted', n); break;
          case 'slow': apply(t, 'slowed', n); break;
          case 'delay': t.delay += n; break;
          case 'taunt': apply(t, 'taunted', n); break;
          case 'weaken': apply(t, 'weakened', n); break;
          case 'expose': buff(t, id, 'expose', '약점', n, a); break;
          case 'bind': for (const u of around(t, n)) apply(u, 'rooted', a); break;
          case 'chill': for (const u of around(t, n)) apply(u, 'slowed', a); break;
          case 'blind': for (const u of around(t, n)) apply(u, 'weakened', a); break;
          case 'silence': for (const u of around(t, n)) u.delay += a; break;
          case 'push': displace(t, n); break;
          case 'pull': displace(t, -Math.min(n, Math.abs(t.x - leon.x))); break;
          case 'retreat': shift(leon, t.x > leon.x ? -n : n); break;
          case 'repel': for (const u of around(t, 110)) displace(u, n); break;
          case 'gather':
            for (const u of others()) shift(u, Math.sign(t.x - u.x) * Math.min(n, Math.abs(t.x - u.x)));
            break;
          case 'escort': shield(herb, n); break;
          case 'protect': shield(vet, n); break;
          case 'brace': shield(leon, n); break;
          case 'party': for (const u of allies) shield(u, n); break;
          case 'nurse': restore(lowest(allies), n); break;
          case 'restore': for (const u of allies) restore(u, n); break;
          case 'herbHeal': restore(herb, n); break;
          case 'recover': restore(leon, n); break;
          case 'regen':
            for (let i = 1; i <= a; i++) schedule(i * 10, () => restore(lowest(allies), n));
            break;
          case 'empower': buff(leon, id, 'attack', '강화', n, a); break;
          case 'rally': for (const u of [leon, vet]) buff(u, id, 'attack', '고무', n, a); break;
          case 'thorn': for (const u of allies) buff(u, id, 'thorn', '가시', n, a); break;
          case 'reset': allies[n].ready = tick; break;
          case 'refresh': for (const u of allies) u.ready = Math.max(tick, u.ready - n); break;
          default: throw new Error('Unknown skill effect ' + op);
        }
      }
    }

    function activate(s) {
      const { id, cd } = s;
      if (tick < (cooldown.get(id) || 0)) return;
      const rule = rules.get(id);
      if (rule) {
        const t = pickTarget(rule);
        if (!t) return;
        casts.push({ tick, from: leon.id, to: t.id, skill: id });
        cooldown.set(id, tick + cd * 10);
        perform(id, t, rule.effects);
        return;
      }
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
      for (const resolve of delayed.get(tick) || []) resolve();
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
          const step = Math.min(u.slowed > tick ? u.speed / 2 : u.speed, d - u.range + 0.1) / d;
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
          if (u.delay) {
            u.ready = tick + u.delay;
            u.delay = 0;
            continue;
          }
          hit(u, t, u.damage - (u.weakened > tick ? 4 : 0));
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

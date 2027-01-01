// Stable IDs index the portrait and animation sheets, independent of roster sorting.
const Students = (() => {
  const engine=typeof module==='undefined'?Engine:require('./engine.js');
  const names = ('레온 리아 카이 루나 자이드 로제 테오 유리 로빈 셀린 이안 하나 '+
    '시온 프레야 도윤 나디아 루카 미아 에릭 레이나 휴고 아린 단테 노아 '+
    '에단 마리 니콜라이 엘라 반 세라 오웬 피오나 알렌 루비 진 카밀라 '+
    '가온 미라 카를 엘리오나 미겔 샤론 노엘 리브 타릭 에린 라울 소피').split(' ');
  const origins = ['용병단 견습생','숲지기의 딸','항구의 심부름꾼','탑의 서고지기','산맥의 대장장이','국경의 길잡이',
    '도시의 지도 제작자','약초상 견습생','여관의 심부름꾼','설원의 사절','투기장 수습생','마구간의 기수',
    '호숫가의 사냥꾼','왕도 경비대 견습생','고원의 목동','행상단 호위병','수로지기 조수','섬마을의 어부',
    '극단의 곡예사','신전의 수련생','은광의 광부','동굴 탐사대 조수','동부의 수습 기사','남부의 궁정 악사'];
  const keys = ['sword','spear','bow'];
  const grades = ['S','A','B','C'];
  function create(name, id) {
    const start = id===0 ? [14,4,2] : [5+id%3, 7+(id*3)%5, 11+(id*5)%4];
    const ranks = id===0 ? ['C','S','A'] : ['S','A',id%2?'C':'B'];
    const stats={}, aptitude={};
    for (const [i,k] of keys.entries()) {
      stats[k]=start[(i+id+Math.floor(id/6))%3];
      aptitude[k]=ranks[(i+Math.floor(id/3))%3];
    }
    const best=keys.reduce((a,b)=>stats[a]>stats[b]?a:b);
    const cost=70+5*(stats[best]-11)+(aptitude[best]==='S'?30:aptitude[best]==='A'?15:5);
    return {id,name,origin:origins[id%origins.length],stats,aptitude,best,cost};
  }
  const all=names.map(create);
  const train=(student,plan)=>plan.reduce((stats,w)=>engine.train(stats,w,student.aptitude[w]),student.stats);
  function eligible(ids) {
    return ids.length===3 && new Set(ids).size===3 &&
      ids.every(i=>Number.isInteger(i)&&!!all[i]) && ids.reduce((n,i)=>n+all[i].cost,0)<=300;
  }
  return {all,keys,grades,train,eligible};
})();
if (typeof module!=='undefined') module.exports=Students;

const {test}=require('node:test');
const assert=require('node:assert/strict');
const Engine=require('./engine.js');
const Students=require('./students.js');
const Learning=require('./learning.js');

const skills=new Map(Engine.skills.map(s=>[s.id,s]));
const roster=Students.generate(57931);
const attrs='근력 민첩 지구력 회복력 정밀 균형 방어 기동 판단 집중 협동 의지 마력량 제어 감응 신앙'.split(' ');
function pupil(s,seed=123){
  const p={seed,stats:{...s.stats},mana:0,talent:'신체',history:[],
    attrs:Object.fromEntries(attrs.map(a=>[a,8]))};
  Learning.init(p,s);
  return p;
}

test('입학 시 주무기 기본기 하나만 알고 장착은 이미 습득한 같은 분류로 제한된다',()=>{
  const covered=new Set();
  for(const s of roster){
    const p=pupil(s);
    assert.equal(p.learning.known.length,1);
    const id=p.learning.known[0];
    covered.add(s.best);
    assert.equal(skills.get(id).group,s.best);
    assert.equal(Learning.status(p,id).week,0);
    assert.equal(Learning.status(p,id).percent,100);
    assert.equal(Learning.target(p,id),false);
    assert.equal(Learning.equip(p,s.best,'chain'),id);
    assert.equal(Learning.equip(p,'magic','mend'),null);
    for(const w of Students.keys.filter(w=>w!==s.best))assert.equal(Learning.equip(p,w,id),null);
    assert.equal(Learning.knows(p,'__proto__'),false);
    assert.equal(Learning.target(p,'constructor'),false);
    assert.equal(Learning.status(p,'?'),null);
  }
  assert.deepEqual(covered,new Set(Students.keys));
});

test('마법 수업마다 다른 입문 주문을 익히며 이미 배운 기술을 두 번 기록하지 않는다',()=>{
  const s=roster[0],p=pupil(s);
  for(const [i,[what,id]] of [['control','chain'],['spirit','squall'],['faith','aegis']].entries()){
    p.mana+=.7;
    assert.deepEqual(Learning.train(p,s,what,i+1),[id]);
    assert.equal(Learning.equip(p,'magic',id),id);
    assert.equal(Learning.status(p,id).week,i+1);
    assert.equal(Learning.train(p,s,what,i+4).includes(id),false);
  }
  assert.equal(Learning.equip(p,'magic','unknown'),'chain');
  assert.equal(new Set(p.learning.known).size,p.learning.known.length);
});

test('전향에는 해당 무기의 실습이나 훈련이 필요하며 휴식·공통 수업만으로는 개방되지 않는다',()=>{
  const s=Students.all[0],p=pupil(s);
  assert.ok(Learning.target(p,'staffJab'));
  for(const [i,w] of ['trial','body','drill','rest'].entries())assert.deepEqual(Learning.train(p,s,w,i+1),[]);
  assert.equal(Learning.equip(p,'staff'),null);
  assert.deepEqual(Learning.train(p,s,'staff',5),['staffJab']);
  assert.equal(p.learning.target,null);
  const learned=Learning.field(p,s,'bow',13,{damage:0,success:false,casts:[]});
  assert.ok(learned.includes('rain')&&learned.includes('chain'));
  const snapshot=JSON.stringify(p);
  assert.deepEqual(Learning.field(p,s,'hammer',13,500),[]);
  assert.equal(JSON.stringify(p),snapshot);
  assert.ok(Learning.field(p,s,'bow',26,0).includes('maul'));
});

test('실습 성과와 실제 시전한 계열이 다음 학습에 반영되고 같은 기술의 연타는 중복되지 않는다',()=>{
  const s=Students.all[0],p=pupil(s);
  p.mana=1;
  Learning.train(p,s,'control',1);
  const run=(damage,success,casts)=>{
    const copy=structuredClone(p);
    Learning.field(copy,s,'sword',13,{damage,success,casts});
    return copy;
  };
  const poor=run(0,false,[]), good=run(350,true,[]), cast=run(350,true,['chain','cleave']);
  assert.ok(Learning.status(good,'wheel').progress>Learning.status(poor,'wheel').progress);
  assert.ok(Learning.status(cast,'wheel').progress>Learning.status(good,'wheel').progress);
  assert.ok(Learning.status(cast,'static').progress>Learning.status(good,'static').progress);
  assert.deepEqual(cast,run(350,true,['chain','chain','cleave','cleave']));
});

test('개인차와 능력치, 재능은 학습량에 반영되며 재능 계열은 8주부터 표시된다',()=>{
  const s=Students.all[0];
  function run(seed,talent,agility){
    const p=pupil(s,seed);
    p.talent=talent;p.attrs.민첩=agility;
    Learning.train(p,s,'sword',7);
    assert.equal(Learning.status(p,'flurry').talent,null);
    p.history.push({week:8,what:'rest'});
    const result=Learning.status(p,'flurry');
    assert.equal(result.talent,talent);
    return result.progress;
  }
  const base=run(321,'마력',5);
  assert.ok(run(321,'마력',20)>base);
  assert.ok(run(321,'신체',5)>base);
  const variants=new Set(roster.map(s=>run(s.look.colors,'기술',10)));
  assert.ok(variants.size>=3);
});

test('집중 수련과 저장 복원은 재현되며 숙련·마력 조건을 무시하지 않는다',()=>{
  const s=Students.all[0],p=pupil(s),control=pupil(s);
  assert.ok(Learning.target(p,'verdict'));
  Learning.train(p,s,'sword',1);
  Learning.train(control,s,'sword',1);
  assert.ok(Learning.status(p,'verdict').progress>Learning.status(control,'verdict').progress);
  const restored=JSON.parse(JSON.stringify(p));
  Learning.init(restored,s);
  for(let i=2;i<=20;i++){
    assert.deepEqual(Learning.train(p,s,'sword',i),Learning.train(restored,s,'sword',i));
  }
  assert.deepEqual(restored,p);
  assert.equal(Learning.knows(p,'verdict'),false);
  assert.ok(Learning.status(p,'verdict').percent<100);
  p.stats.sword=18;
  assert.ok(Learning.train(p,s,'sword',21).includes('verdict'));
  assert.equal(p.learning.target,null);
  assert.ok(Learning.target(p,'meteor'));
  for(let i=22;i<=37;i++)Learning.train(p,s,'faith',i);
  assert.equal(Learning.knows(p,'meteor'),false);
  p.mana=8;
  assert.ok(Learning.train(p,s,'faith',38).includes('meteor'));
  assert.ok(Learning.target(p,'vanguard'));
  assert.ok(Learning.target(p,null));
  assert.equal(p.learning.target,null);
});

test('230개 기술 모두 최저 적성·낮은 능력치에서도 의도적으로 훈련하면 1년 안에 개별 습득할 수 있다',()=>{
  const subjects={fire:'control',storm:'control',ice:'control',nature:'spirit',wind:'spirit',shadow:'spirit',light:'faith',earth:'faith'};
  assert.equal(skills.size,230);
  for(const {id,group,element} of skills.values()){
    const s=Students.all[0],p=pupil(s);
    const info=Learning.status(p,id);
    assert.ok(info.requirement&&info.hint&&attrs.includes(info.attr)&&info.family,id);
    if(info.known)continue;
    const what=subjects[element]||group;
    if(group!=='magic')p.stats[group]=2;
    assert.ok(Learning.target(p,id));
    for(let week=1;week<=48&&!Learning.knows(p,id);week++){
      if(week%4===0)continue;
      if(group==='magic')p.mana=Math.min(8,Math.round((p.mana+.7)*10)/10);
      else p.stats=Engine.train(p.stats,what,'C');
      Learning.train(p,s,what,week);
    }
    assert.ok(Learning.knows(p,id),id);
    assert.equal(Learning.status(p,id).percent,100);
    assert.equal(Learning.equip(p,group,id),id);
  }
});

const {test}=require('node:test');
const assert=require('node:assert/strict');
const Attack=require('./attack.js');
const Engine=require('./engine.js');
const skills=Object.fromEntries(Engine.skills.map(s=>[s.id,s]));
test('공격 예비 동작, 타격과 회수는 재생 방향에 관계없이 같은 시각에 일치한다',()=>{
  for(const weapon of Object.keys(Engine.initial())){
    const at=time=>Attack.sample(weapon,time);
    assert.equal(at(-600),0);assert.equal(at(550),0);
    const contact=at(0);
    assert.ok(at(-100).x<contact.x);
    assert.equal(at(-100).trail,0);
    assert.deepEqual(at(0),contact);
    assert.equal(at(300)?.trail??0,0);
    if(weapon==='bow'){
      assert.ok(at(-1).drawn);
      assert.equal(contact.drawn,false);
      for(let ms=-320;ms<=330;ms+=5)assert.ok(Math.abs(at(ms).angle)<90);
    }else{
      assert.equal(contact.trail,1);
      assert.equal(at(40).x,contact.x);
      assert.ok(at(115).trail<contact.trail);
    }
  }
  assert.equal(Attack.recoil(-1),0);
  assert.equal(Attack.recoil(36),1);
  assert.equal(Attack.recoil(180),0);
});

test('활시위를 놓은 뒤 화살이 도착하고 지속 피해는 새 공격을 만들지 않는다',()=>{
  const shot={tick:10,skill:'venom',from:'leon',to:'g1'};
  const repeated={...shot,tick:20};
  const at=t=>Attack.active('bow',t,[shot,repeated],[shot],skills);
  assert.ok(at(6).pose.drawn);
  assert.equal(at(7.3).pose.drawn,false);
  assert.equal(at(10).pose.time,270);
  assert.equal(at(20),undefined);
  assert.equal(Attack.flight('bow','snipe'),80);
  assert.equal(Attack.flight('bow'),200);
  assert.equal(Attack.flight('spear'),0);
});

test('장착 스킬 전체의 발동과 실습 재생에서 모든 동작 값이 유효하다',()=>{
  for(const skill of Engine.skills){
    const spell=skill.group==='magic';
    const weapon=spell?'bow':skill.group;
    const ids=spell?['double',skill.id]:[skill.id,'chain'];
    const {events,casts}=Engine.simulate(Engine.initial(),weapon,'guard',ids);
    const log=JSON.stringify([events,casts]);
    for(const cast of casts){
      const pose=Attack.active(weapon,cast.tick,events,casts,skills)?.pose;
      if(pose)for(const value of Object.values(pose))
        assert.ok(typeof value==='boolean'||Number.isFinite(value),skill.id);
    }
    assert.equal(JSON.stringify([events,casts]),log);
  }
});

test('모든 기술은 고유한 동작을 갖고, 각 타격 시점과 역재생이 일치한다',()=>{
  const paths=new Map();
  for(const skill of Engine.skills){
    const {id,group}=skill;
    const weapon=group==='magic'?'sword':group;
    const p=Attack.profile(id);
    assert.ok(p,id);
    assert.equal(p.group,group);
    assert.equal(Attack.name(skill),p.label);
    assert.ok(p.label&&p.windup>0&&p.hits[0]===0,id);
    const travel=Attack.flight(group,skill.fx);
    const at=ms=>Attack.motion(weapon,skill,ms);
    assert.equal(at(-travel-p.windup-1),0,id);
    const path=[];
    for(let t=-700;t<=p.hits.at(-1)+580;t+=20){
      const pose=at(t);
      if(!pose)continue;
      for(const [key,value] of Object.entries(pose)){
        assert.ok(typeof value==='boolean'||Number.isFinite(value),id+' '+key);
      }
      // Compare actual spatial trajectories, excluding identity and palette.
      const {x,y,dx,dy,angle,turn,lift,handX,handY}=pose;
      path.push([x,y,dx,dy,Math.round(angle),turn,lift,handX,handY]);
    }
    const signature=JSON.stringify(path);
    assert.ok(!paths.has(signature),id+' repeats '+paths.get(signature));
    paths.set(signature,id);
    assert.equal(at(p.hits.at(-1)+600),0,id);
    for(const [index,t] of p.hits.entries()){
      const contact=at(t-travel);
      assert.ok(contact,id);
      assert.equal(contact.time,0,id);
      assert.equal(contact.hit,index,id);
      if(group==='bow'){
        assert.ok(at(t-travel-1).drawn,id);
        assert.equal(contact.drawn,false,id);
      } else if(group==='magic')assert.equal(contact.cast,1,id);
      at(t+60);
      assert.deepEqual(at(t-travel),contact,id);
    }
  }
  assert.equal(paths.size,Engine.skills.length);
});

test('검 찌르기는 수평 직선, 내려찍기는 머리 위, 회전 베기는 전신 한 바퀴',()=>{
  const at=(id,t)=>Attack.motion('sword',skills[id],t);
  const jab=[-110,-65,-25,0].map(t=>at('jab',t));
  for(const p of jab){
    assert.equal(p.angle,0);
    assert.ok(Math.abs(p.y-jab.at(-1).y)<=3);
    assert.ok(p.linear);
  }
  for(let i=1;i<jab.length;i++)assert.ok(jab[i].x+jab[i].dx>jab[i-1].x+jab[i-1].dx);
  const high=at('overhead',-135);
  assert.ok(high.angle< -90);
  assert.ok(high.y+46*Math.sin(high.angle*Math.PI/180)< -60);
  assert.ok(at('overhead',0).angle>0);
  const turn=[-470,-340,-190,-65,0].map(t=>at('wheel',t).turn);
  assert.deepEqual(turn,turn.slice().sort((a,b)=>a-b));
  assert.ok(Math.cos(turn[2]*Math.PI/180)<0);
  assert.equal(turn.at(-1)-turn[0],360);
});

test('공격 로그가 없는 방어·회복 시전과 연타, 지속 피해를 구별한다',()=>{
  for(const [weapon,id] of [['sword','riposte'],['spear','banner'],['shield','aegis'],['dagger','mend']]){
    const cast={tick:10,from:'leon',to:'leon',skill:id};
    const pose=Attack.active(weapon,10,[],[cast],skills);
    assert.equal(pose.event,cast);
    assert.ok(pose.pose.guard||pose.pose.cast,id);
  }
  for(const [weapon,id,times] of [
    ['sword','flurry',[0,300,600]],['dagger','stiletto',[0,200,400,600]],
    ['bow','barrage',[0,400,800,1200,1600]],['staff','flow',[0,300,600]]
  ]){
    const cast={tick:20,from:'leon',to:'g3',skill:id};
    assert.deepEqual(Attack.profile(id).hits,times);
    for(const [i,t] of times.entries()){
      const tick=cast.tick+(t-Attack.flight(weapon,skills[id].fx))/100;
      const {pose}=Attack.active(weapon,tick,[],[cast],skills);
      assert.equal(pose.hit,i,id);
      assert.ok(Math.abs(pose.time)<1e-6,id);
    }
    assert.equal(Attack.active(weapon,60,[{...cast,tick:60}],[cast],skills),undefined);
  }
});

test('한 틱에 검술과 마법을 함께 쓰면 무기 궤도와 빈손의 마법을 모두 그린다',()=>{
  const hit={tick:12,from:'leon',to:'g1',skill:'jab'};
  const heal={...hit,skill:'mend',to:'leon'};
  const both=Attack.active('sword',12,[],[hit,heal],skills);
  assert.equal(both.event,hit);
  assert.equal(both.pose.linear,true);
  assert.equal(both.pose.cast,1);
  assert.equal(both.pose.handX,Attack.motion('sword',skills.mend,0).handX);
});

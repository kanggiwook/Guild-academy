const {test}=require('node:test');
const assert=require('node:assert/strict');
const Attack=require('./attack.js');
const Engine=require('./engine.js');
const skills=Object.fromEntries(Engine.skills.map(s=>[s.id,s]));
test('공격 예비 동작, 타격과 회수는 재생 방향에 관계없이 같은 시각에 일치한다',()=>{
  for(const weapon of ['sword','spear','bow']){
    const at=time=>Attack.sample(weapon,time);
    assert.equal(at(-400),0);assert.equal(at(450),0);
    const contact=at(0);
    assert.ok(at(-100).x<contact.x);
    assert.equal(at(-100).trail,0);
    assert.deepEqual(at(0),contact);
    assert.equal(at(300).trail,0);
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

test('장착 스킬 168개의 발동과 실습 재생에서 모든 동작 값이 유효하다',()=>{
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

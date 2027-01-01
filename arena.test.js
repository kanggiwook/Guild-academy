const {test}=require('node:test');
const assert=require('node:assert/strict');
const Arena=require('./arena.js');
const Engine=require('./engine.js');
const Contracts=require('./contracts.js');

const missions=['canal','ruins','pass','citadel'];
const within=(u,r)=>u.x>=r.x&&u.x<=r.x+r.w&&u.y>=r.y&&u.y<=r.y+r.h;
const distance=(u,v)=>Math.hypot(u.x-v.x,u.y-v.y);
const expedition={rank:1,veteran:'guard',monsters:['orc','shaman','wolf'],vitality:1,vetVitality:1};
const duel=(options,tactic='guard')=>Engine.simulate({sword:18},'sword',tactic,['cleave','chain'],'normal',options);

test('시드와 지형, 배치로 초기 위치를 재현하고 구형 리플레이에는 새 전장을 적용하지 않는다',()=>{
  const old=duel({});
  assert.equal(old.arena,undefined);
  assert.deepEqual(old,duel({attrs:{근력:20,지구력:18}}));
  const options={arenaSeed:0,mission:'ruins',stance:'rear'};
  const battle=duel(options);
  assert.deepEqual(battle,duel(JSON.parse(JSON.stringify(options))));
  const preview=Arena.generate(0,'ruins','rear');
  assert.deepEqual(battle.arena,preview);
  for(const {id,x,y} of battle.frames[0])assert.deepEqual({x,y},preview.starts[id]);
  const front=Arena.generate(0,'ruins','front');
  assert.ok(front.starts.leon.x>preview.starts.leon.x);
  assert.deepEqual(front.blocks,preview.blocks);
  assert.notDeepEqual(Arena.generate(1,'ruins').starts,preview.starts);
  assert.notDeepEqual(duel(options,'front').events,battle.events);
});

test('512개 배치의 시작 지점에 장애물이나 다른 유닛이 겹치지 않으며 측면 진입이 존재한다',()=>{
  let flank=0;
  for(let i=0;i<512;i++){
    const a=Arena.generate(i,missions[i%4],['front','rear','standard'][i%3]);
    assert.ok(a.mud.length&&a.cover.length&&a.blocks.length>=2);
    const people=Object.values(a.starts);
    for(const [j,u] of people.entries()){
      assert.ok(u.x>=30&&u.x<=570&&u.y>=60&&u.y<=370);
      assert.ok(a.blocks.every(r=>!within(u,r)));
      for(const v of people.slice(j+1))assert.ok(distance(u,v)>=46);
    }
    if(a.starts.g3.x<202)flank++;
  }
  assert.ok(flank>0&&flank<512);
});

test('시야가 차단되면 모퉁이를 경유하고 돌진이나 밀치기는 벽·다른 유닛 앞에서 멈춘다',()=>{
  const map={blocks:[{x:245,y:135,w:80,h:155}],mud:[],cover:[]};
  const nav=Arena.navigation(map);
  const u={hp:100,x:135,y:215},goal={x:470,y:215};
  assert.equal(nav.clear(u,goal),false);
  assert.equal(nav.clear(goal,u),false);
  nav.move(u,goal,300,[u],true);
  assert.ok(u.x<245);
  for(let i=0;i<200&&distance(u,goal)>1;i++){
    const previous={...u};
    nav.move(u,goal,5,[u]);
    assert.ok(nav.clear(previous,u));
  }
  assert.ok(distance(u,goal)<1);
  const blocker={hp:1,x:400,y:215};
  nav.move(u,blocker,180,[u,blocker],true);
  assert.ok(u.x>=428&&u.x<432);
  nav.move(u,blocker,-300,[u,blocker],true);
  assert.ok(u.x<=570);
});

test('모든 기술을 순환하는 실습과 원정에서 이동, 충돌, 생존, 시간 제한을 지킨다',()=>{
  const types=Object.keys(Contracts.monsters);
  const weapons=Object.keys(Engine.initial());
  for(const [i,skill] of Engine.skills.entries()){
    const w=skill.group==='magic'?weapons[i%8]:skill.group;
    const pair=skill.group==='magic'?[Engine.skills.find(s=>s.group===w).id,skill.id]:[skill.id,'chain'];
    const options={arenaSeed:31*i,mission:missions[i%4]};
    if(i%3)options.expedition={...expedition,rank:i%3+1,veteran:['guard','archer','healer'][i%3],
      monsters:[0,1,2].map(j=>types[(i+j)%types.length]),boss:i%2===0};
    const r=Engine.simulate({[w]:18},w,i%2?'guard':'front',pair,'normal',options);
    assert.ok(r.frames.length>1&&r.frames.length<=241);
    const end=r.frames.at(-1);
    const survived=id=>end.find(u=>u.id===id)?.hp>0;
    assert.equal(r.success,!end.some(u=>u.id.startsWith('g')&&u.hp>0)&&
      (options.expedition?survived('leon'):survived('herb')&&(options.mission==='canal'||survived('leon'))));
    for(const f of r.frames){
      const living=f.filter(u=>u.hp>0);
      for(const [j,u] of living.entries()){
        assert.ok(u.x>=30&&u.x<=570&&u.y>=60&&u.y<=370&&u.hp<=u.maxHp,skill.id);
        assert.ok(r.arena.blocks.every(rect=>!within(u,rect)),skill.id);
        for(let k=0;k<j;k++)assert.ok(distance(u,living[k])>=27.8,skill.id);
      }
    }
    assert.ok(r.events.every(e=>end.some(u=>u.id===e.from)&&end.some(u=>u.id===e.to)));
  }
});

test('실전에서 지형과 학생 능력치, 교관 지원이 이동과 전투에 반영된다',()=>{
  const options={arenaSeed:35,mission:'pass'};
  const base=duel(options),m=base.metrics;
  assert.ok(m.blockedTicks>0&&m.mudTicks>0&&m.coverBlocked>0&&m.distance>0);
  const improved=duel({...options,attrs:{근력:19,민첩:18,지구력:20,방어:18,기동:17}});
  assert.ok(improved.metrics.damage>m.damage&&improved.metrics.maxHp>m.maxHp&&improved.metrics.speed>m.speed);
  const assisted=duel({...options,assist:4});
  assert.ok(assisted.frames[0][3].maxHp<base.frames[0][3].maxHp);
  assert.deepEqual(assisted.arena,base.arena);
  assert.ok(assisted.success);
});

test('원정은 체력을 계승하고 약초사 없이 동행자 역할과 우두머리, 학생 생존을 판정한다',()=>{
  const options={arenaSeed:10,expedition:{...expedition,vitality:.62,vetVitality:.47},escort:{name:'동행자'}};
  const r=duel(options),[student,vet,first]=r.frames[0];
  assert.deepEqual(r.frames[0].map(u=>u.id),['leon','vet','g1','g2','g3']);
  assert.equal(student.hp,Math.round(student.maxHp*.62));
  assert.equal(vet.hp,Math.round(vet.maxHp*.47));
  assert.ok(r.events.some(e=>e.text.includes('동행자')));
  assert.ok(r.events.some(e=>e.text.includes(Contracts.monsters.orc.name)));
  const boss=duel({...options,expedition:{...expedition,boss:true}});
  assert.ok(boss.frames[0][2].boss&&boss.frames[0][2].maxHp>first.maxHp);
  const healer=duel({...options,expedition:{...options.expedition,veteran:'healer'}});
  assert.ok(healer.events.some(e=>e.from==='vet'&&e.heal>0));
  const archer=duel({...options,expedition:{...options.expedition,veteran:'archer'}});
  assert.ok(archer.events.some(e=>e.from==='vet'&&!e.heal));
  const absent=duel({...options,expedition:{...expedition,vetVitality:0}});
  assert.ok(absent.frames.every(f=>f[1].hp===0));
  const defeated=duel({...options,expedition:{...expedition,vitality:0}});
  assert.equal(defeated.success,false);
});

test('원정은 네 방향과 양면 매복으로 시작하고 제목·장애물 아래에 유닛을 배치하지 않는다',()=>{
  const formations=new Set();
  for(let seed=0;seed<256;seed++){
    const a=Arena.generate(seed,missions[seed%4],['front','standard','rear'][seed%3],expedition);
    const {leon,vet,g1,g2,g3}=a.starts;
    formations.add(a.formation);
    for(const [i,u] of Object.values(a.starts).entries()){
      assert.ok(u.y>=110&&u.y<=370);
      assert.ok(a.blocks.every(r=>!within(u,r)));
      assert.ok(Object.values(a.starts).slice(i+1).every(v=>distance(u,v)>=46));
    }
    if(a.formation==='ambush')assert.ok(g1.x<leon.x&&g1.x<vet.x&&g2.x>leon.x&&g3.x>vet.x);
    if(a.formation==='north')assert.ok(Math.min(leon.y,vet.y)>Math.max(g1.y,g2.y,g3.y));
    if(a.formation==='south')assert.ok(Math.max(leon.y,vet.y)<Math.min(g1.y,g2.y,g3.y));
    if(a.formation==='east')assert.ok(leon.x<g1.x);
    if(a.formation==='west')assert.ok(leon.x>g1.x);
  }
  assert.deepEqual(formations,new Set(['east','west','north','south','ambush']));
});

test('905번 기수의 첫 주 수호자 원정은 입학 장비로 야영과 연속 전투 경로를 모두 돌파한다',()=>{
  const Students=require('./students.js'),Year=require('./year.js'),Expedition=require('./expedition.js');
  const seed=905,roster=Students.generate(seed),ids=[0,1,2];
  for(const path of ['camp','fight']){
    const training=ids.map(i=>({choice:roster[i].best,plan:[],difficulty:'normal',equipped:{}}));
    const school={ids,seed,roster,training};
    Year.begin(school);
    assert.ok(Expedition.accept(school,1,0,'guard'));
    const trip=school.year.trip,t=training[0],p=school.year.people[0];
    let selected=false;
    while(trip.status==='active'){
      const exits=Expedition.available(trip);
      const room=exits.find(i=>trip.nodes[i].kind===path)??exits[0];
      if(exits.length>1&&trip.nodes[room].kind===path)selected=true;
      assert.ok(Expedition.enter(school,room));
      if(trip.room===null)continue;
      const options=Expedition.options(school),skills=[t.equipped[t.choice],t.equipped.magic];
      const result=Engine.simulate(p.stats,t.choice,'guard',skills,t.difficulty,options);
      assert.ok(result.success);
      assert.ok(Expedition.resolve(school,room,result));
    }
    assert.ok(selected);
    assert.equal(trip.status,'cleared');
  }
});

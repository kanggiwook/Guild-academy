const {test}=require('node:test');
const assert=require('node:assert/strict');
const World=require('./world.js');
const catalog=require('./world-events.js');

const save=data=>JSON.parse(JSON.stringify(data));
const ids=['canal','ruins','pass','citadel'];
function start(seed=42){
  const c={gold:99,cohort:1,alumni:[]};
  World.init(c,seed);
  return c;
}
function step(c,allowEvent=true){
  const week=c.world.tick%52+1;
  c.cohort=Math.floor(c.world.tick/52)+1;
  return World.tick(c,{week,cohort:c.cohort,allowEvent,exam:week%13===0});
}

test('지역 안건과 후속 사건은 자금이 없어도 진행할 수 있다',()=>{
  function check(e){
    assert.ok(e.title&&e.story&&e.choices.length>=2);
    assert.ok(e.choices.some(x=>(x.gold||0)>=0),e.title);
    for(const ch of e.choices){
      assert.ok(ch.name&&ch.result);
      for(const key of ['danger','trade','trust']){
        if(ch[key]!==undefined)assert.ok(Number.isInteger(ch[key])&&Math.abs(ch[key])<=18);
      }
      if(ch.follow)check(ch.follow);
    }
  }
  assert.equal(new Set(catalog.map(e=>e.id)).size,catalog.length);
  for(const region of ids){
    const local=catalog.filter(e=>e.region===region);
    assert.ok(local.length>=4);
    assert.ok(local.some(e=>e.choices.some(ch=>ch.follow)));
  }
  for(const e of catalog){
    assert.ok(ids.includes(e.region));
    check(e);
  }
});

test('시드에 따라 첫 안건의 시점과 지역, 사건이 달라진다',()=>{
  const weeks=new Set(),titles=new Set(),regions=new Set();
  for(let seed=0;seed<32;seed++){
    const c=start(seed);
    let e;
    for(let i=0;i<5&&!e;i++)e=step(c);
    assert.ok(e);
    weeks.add(c.world.week);titles.add(e.title);regions.add(e.region);
  }
  assert.ok(weeks.size>=3&&titles.size>6&&regions.size===4);
});

test('여러 기수에 걸쳐 저장 복원해도 난수와 후속 사건, 정세가 유지된다',()=>{
  const initial=JSON.stringify(catalog),a=start(0xffffffff),roots=[];
  let b=save(a);
  for(let i=0;i<260;i++){
    const e=step(a,i%13!==7),restored=step(b,i%13!==7);
    assert.deepEqual(e,restored);
    if(e){
      assert.notEqual(a.world.week%13,0);
      assert.notEqual(a.world.week%13,8);
      if(!e.followup)roots.push(e.id);
      const index=e.choices.findIndex(ch=>(ch.gold||0)>=0);
      b=save(b);
      assert.ok(World.resolve(a,e,index));
      assert.ok(World.resolve(b,restored,index));
    }
    if(i%13===12){
      const id=ids[Math.floor(i/13)%4];
      for(const c of [a,b])World.outcome(c,id,3,5);
      b=save(b);
      assert.equal(World.init(b,1234),b.world);
      assert.deepEqual(b,a);
    }
    for(const r of Object.values(a.world.regions)){
      for(const value of [r.danger,r.trade,r.trust])assert.ok(value>=0&&value<=100);
    }
  }
  assert.ok(roots.length>catalog.length);
  assert.equal(new Set(roots.slice(0,catalog.length)).size,catalog.length);
  assert.equal(a.world.tick,260);
  assert.ok(a.world.news.length<=120);
  assert.equal(JSON.stringify(catalog),initial);
});

test('선택한 갈래만 다음 기수로 이월되고 결산일과 학내 안건은 편지를 소모하지 않는다',()=>{
  const c=start(81),w=c.world;
  const branch=catalog.find(e=>e.choices.some(x=>x.follow)&&e.choices.some(x=>!x.follow));
  w.tick=50;w.nextEvent=51;
  w.seen=catalog.map(e=>e.id).filter(id=>id!==branch.id);
  const event=save(step(c));
  assert.equal(event.id,branch.id);
  const i=event.choices.findIndex(x=>x.follow),other=save(c),snapshot=save(c);
  assert.equal(World.resolve(c,{...event,token:'stale'},i),false);
  assert.equal(World.resolve(c,event,-1),false);
  assert.deepEqual(c,snapshot);
  assert.ok(World.resolve(c,event,i));
  assert.ok(World.resolve(other,event,event.choices.findIndex(x=>!x.follow)));
  assert.equal(other.world.queue.length,0);
  assert.equal(w.queue.length,1);
  assert.equal(c.gold,99);
  assert.notDeepEqual(w.regions[event.region],other.world.regions[event.region]);
  const after=save(c);
  assert.equal(World.resolve(c,event,i),false);
  assert.deepEqual(c,after);

  const loaded=save(c);
  // Make the letter due on the graduation exam itself.
  loaded.world.queue[0].due=52;
  assert.equal(step(loaded),null);
  assert.equal(step(loaded,false),null);
  assert.equal(loaded.world.queue.length,1);
  const letter=step(loaded);
  assert.equal(loaded.world.cohort,2);
  assert.equal(loaded.world.week,2);
  assert.equal(letter.title,event.choices[i].follow.title);
  assert.equal(letter.origin,event.title);
  assert.equal(letter.followup,true);
  assert.equal(loaded.world.queue.length,0);
  assert.equal(World.resolve(loaded,event,i),false);
  assert.ok(World.resolve(loaded,save(letter),0));
  assert.equal(loaded.world.pending,null);
});

test('상류 위험이 교역로를 막고 길드는 안건이 없는 주에도 움직인다',()=>{
  const a=start(),b=save(a);
  a.world.regions.canal.danger=67;
  b.world.regions.canal.danger=80;
  for(const c of [a,b])step(c,false);
  assert.equal(a.world.regions.pass.trade,b.world.regions.pass.trade+1);
  for(let i=1;i<4;i++)step(a,false);
  const headlines=a.world.news.filter(x=>['guild','trade'].includes(x.kind));
  assert.equal(new Set(headlines.map(x=>x.region)).size,4);
  for(const {text,region} of headlines)assert.ok(text.includes(a.world.regions[region].action));
});

test('부상자는 쉬고 졸업생의 현지 활동과 지역 효과가 양쪽 기록에 함께 남는다',()=>{
  const a=start(),baseline=save(a);
  a.alumni=[
    {person:{name:'로안'},cohort:1,role:'north',recovering:true,log:[]},
    {person:{name:'린'},cohort:1,role:'teacher',log:[]},
    {person:{name:'에단'},cohort:1,role:'east',log:[]}
  ];
  for(let i=0;i<3;i++)for(const c of [a,baseline])step(c,false);
  const news=a.world.news.find(x=>x.kind==='alumni');
  assert.ok(news.text.includes('린'));
  assert.equal(a.world.regions[news.region].trust,baseline.world.regions[news.region].trust+3);
  for(let i=0;i<3;i++)step(a,false);
  const eastern=a.world.news.find(x=>x.kind==='alumni');
  assert.equal(eastern.region,'ruins');
  assert.ok(eastern.text.includes('에단'));
  assert.deepEqual(a.alumni.map(x=>x.log.length),[0,1,1]);
  assert.ok(a.alumni[2].log[0].includes('동부 유적'));
});

test('교역과 평판이 실습·이적·수업 조건을 바꾸고 실습 성적은 다시 지역에 반영된다',()=>{
  const a=start(),b=save(a);
  for(const r of Object.values(a.world.regions))Object.assign(r,{danger:90,trade:10,trust:10});
  for(const r of Object.values(b.world.regions))Object.assign(r,{danger:10,trade:90,trust:90});
  const before=save(a);
  for(const id of ids){
    const low=World.modifiers(a,id),high=World.modifiers(b,id);
    for(const stat of ['hp','power','alumni'])assert.ok(low[stat]<high[stat]);
  }
  for(const role of ['east','north','royal'])assert.ok(World.market(a,role)<World.market(b,role));
  for(const role of ['teacher','hero','free'])assert.equal(World.market(b,role),0);
  for(const stat of ['rest','training'])assert.ok(World.school(a)[stat]<World.school(b)[stat]);
  assert.deepEqual(a,before);
  const poor=save(a);
  World.outcome(a,'canal',3,3);
  World.outcome(poor,'canal',3,12);
  assert.ok(a.world.regions.canal.danger<poor.world.regions.canal.danger);
  assert.ok(World.modifiers(a,'canal').hp>World.modifiers(poor,'canal').hp);
  assert.equal(a.world.news[0].kind,'outcome');
});

test('같은 학생의 실제 휴식·숙련·실습 조건과 이적 제안에 지역 보정이 적용된다',()=>{
  const Year=require('./year.js'),Students=require('./students.js');
  const ids=[0,1,2],training=ids.map(id=>({plan:[],choice:Students.all[id].best}));
  const school={ids,training,seed:13};
  Year.begin(school);
  school.year.people[0].schedule[0]='rest';
  school.year.people[0].fatigue=75;
  const poor=save(school),rich=save(school);
  for(const r of Object.values(poor.career.world.regions))Object.assign(r,{danger:100,trade:0,trust:0});
  for(const r of Object.values(rich.career.world.regions))Object.assign(r,{danger:0,trade:100,trust:100});
  assert.ok(Year.options(poor,1).hp<Year.options(rich,1).hp);

  // Compare fees with identical transcripts, before any lesson changes merit.
  for(const s of [poor,rich])s.year.signing=true;
  const offers=[Year.offers(poor,1),Year.offers(rich,1)];
  for(const role of ['east','north']){
    const difference=World.market(rich.career,role)-World.market(poor.career,role);
    assert.equal(offers[1][role]-offers[0][role],difference);
  }
  for(const s of [poor,rich]){
    s.year.signing=false;
    assert.equal(Year.advance(s,1),1);
  }
  assert.ok(poor.year.people[0].fatigue>rich.year.people[0].fatigue);
  const weapon=training[1].choice;
  assert.ok(poor.year.people[1].stats[weapon]<rich.year.people[1].stats[weapon]);
});

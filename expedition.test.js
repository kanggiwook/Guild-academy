const {test}=require('node:test');
const assert=require('node:assert/strict');
const Students=require('./students.js'), Year=require('./year.js');
const Engine=require('./engine.js'), X=require('./expedition.js');
function enroll(seed=905){
  const roster=Students.generate(seed),ids=[0,1,2];
  const training=Object.fromEntries(ids.map(i=>[i,{choice:roster[i].best,plan:[],equipped:{},tactic:'guard'}]));
  const s={ids,seed,roster,training};
  Year.begin(s);
  return s;
}
function battle(s){
  const t=s.year.trip,id=t.id,p=s.year.people[id],a=s.training[id];
  const o=X.options(s),pair=[a.equipped[a.choice],a.equipped.magic];
  return Engine.simulate(p.stats,a.choice,a.tactic,pair,'normal',o);
}
test('주간 의뢰 600건의 경로가 모두 연결되고 지역, 전리품, 적, 지형, 보수가 바뀐다',()=>{
  const s=enroll(),seeds=new Set(),types=new Set(),items=new Set(),paths=new Set(),rewards=new Set();
  for(let tick=0;tick<200;tick++){
    s.career.world.tick=tick;
    const board=X.board(s);
    assert.deepEqual(board,X.board(structuredClone(s)));
    assert.equal(new Set(board.map(j=>j.mission)).size,3);
    for(const j of board){
      const {nodes,levels}=X.generate(j),seen=new Set([0]);
      assert.deepEqual(nodes,X.generate(j).nodes);
      assert.equal(levels.length,j.length);
      assert.equal(nodes[0].kind,'fight');
      assert.equal(nodes.at(-1).kind,'boss');
      for(const n of nodes){
        assert.ok(seen.has(n.id));
        if(n.kind!=='boss')assert.ok(n.next.length);
        for(const k of n.next){assert.equal(nodes[k].depth,n.depth+1);seen.add(k)}
        if(n.monsters.length){
          assert.equal(n.monsters.length,3);
          seeds.add(n.seed);
          for(const m of n.monsters)types.add(m);
        }
        if(n.value)items.add(n.loot);
      }
      rewards.add(j.bonus.label);
      paths.add(JSON.stringify(nodes.map(n=>n.next)));
    }
  }
  assert.equal(types.size,6);assert.equal(items.size,24);
  assert.ok(paths.size>12);assert.equal(rewards.size,6);assert.ok(seeds.size>1500);
});
test('수락·시작·철수·정산에 따른 시간 및 보상 처리, 치료와 평가 기간 제한',()=>{
  const s=enroll(),y=s.year,p=y.people[0],gold=s.career.gold;
  p.injury=1;assert.equal(X.accept(s,1,0,'archer'),false);p.injury=0;
  y.week=12;assert.equal(X.accept(s,1,0,'archer'),false);y.week=0;
  y.pending=0;assert.equal(X.accept(s,1,0,'archer'),false);y.pending=null;
  const board=X.board(s);
  assert.ok(X.accept(s,2,1,'healer'));
  assert.equal(Year.advance(s,4),0);
  assert.equal(X.accept(s,2,1,'archer'),false);
  assert.ok(X.settle(s).cancelled);
  assert.equal(y.week,0);assert.equal(s.career.gold,gold);
  assert.deepEqual(X.board(s),board);
  X.accept(s,1,0,'guard');
  assert.equal(X.enter(s,2),false);
  X.enter(s,0);y.trip.engaged=true;
  assert.equal(X.settle(s),false);
  const r=battle(s),t=y.trip;
  assert.deepEqual(battle(structuredClone(s)),r);
  assert.ok(X.resolve(s,0,r));assert.equal(X.resolve(s,0,r),false);
  const sum=X.payout(t).items;
  assert.equal(X.settle(s).gold,sum);
  assert.equal(X.settle(s),false);assert.equal(s.career.gold,gold+sum);
  assert.equal(y.week,1);assert.equal(s.career.world.tick,1);
  assert.notDeepEqual(X.board(s),board);
  assert.equal(p.history[0].what,'길드 의뢰');
  assert.equal(y.people[1].history[0].what,y.people[1].schedule[0]);
  assert.equal(p.exams.length,0);
  assert.ok(p.learning.known.includes('chain'));
  assert.equal(p.seen[s.training[0].choice],1);
});
test('한 주의 여러 전투는 각각 학습되며 재개 시 체력·경로를 보존하고 완료 보수는 한 번만 더한다',()=>{
  const s=enroll(),id=0,w=s.training[id].choice,p=s.year.people[id],initial=p.stats[w];
  const before=s.career.gold;
  X.accept(s,1,id,'guard');
  const t=s.year.trip;
  // Supply a controlled won battle so the economy is independent of balance patches.
  const win={success:true,casts:[],events:[{from:'leon',damage:50}],
    frames:[[{id:'leon',hp:35,maxHp:100},{id:'vet',hp:50,maxHp:100}]]};
  while(t.status==='active'){
    const open=X.available(t);
    const room=open.find(i=>t.nodes[i].monsters.length)??open[0];
    assert.ok(X.enter(s,room));
    if(t.room===null)continue;
    if(t.battles){
      const saved=JSON.parse(JSON.stringify(s));Year.restore(saved);
      assert.deepEqual(X.options(saved),X.options(s));
      assert.ok(X.options(s).expedition.vitality<1);
    }
    const old=p.learning.progress.maul||0;
    X.resolve(s,room,win);
    assert.ok((p.learning.progress.maul||0)>old||p.learning.known.includes('maul'));
    assert.equal(p.learning.lastRoom,t.battles);
  }
  assert.ok(t.battles>=2);
  assert.equal(t.status,'cleared');
  assert.ok(p.stats[w]>initial);
  const receipt=X.payout(t),expected=receipt.items+t.job.reward;
  const trust=s.career.world.regions[t.job.mission].trust;
  X.settle(s);
  assert.equal(s.career.gold,before+expected);
  assert.ok(s.career.world.news.some(n=>n.kind==='expedition'&&n.week===1));
  assert.ok(s.career.world.regions[t.job.mission].trust>=trust);
  assert.equal(s.year.week,1);
  assert.equal(p.history.length,1);assert.equal(p.history[0].route.length,t.job.length);
  assert.equal(X.settle(s),false);
});
test('패배하면 보수 없이 전리품 절반 환금, 부상, 한 주 진행 및 이벤트 처리',()=>{
  const s=enroll(),p=s.year.people[0],c=s.career;
  X.accept(s,1,0,'healer');
  c.world.nextEvent=1;
  p.fatigue=85;X.enter(s,0);
  s.year.trip.bag.push({name:'검증용 전리품',value:11});
  const r=battle(s);
  X.resolve(s,0,{...r,success:false});
  assert.equal(s.year.trip.status,'failed');
  assert.equal(X.settle(s).gold,5);
  assert.equal(p.injury,1);
  assert.ok(s.year.pending);assert.equal(Year.advance(s,1),0);
  assert.equal(s.year.week,1);
});

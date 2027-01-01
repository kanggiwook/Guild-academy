const {test}=require('node:test');
const assert=require('node:assert/strict');
const Arena=require('./arena.js');
const distance=(a,b)=>Math.hypot(a.x-b.x,a.y-b.y);
const generate=(seed,stance='standard',trip=true)=>Arena.generate(seed,['canal','ruins','pass','citadel'][seed%4],stance,trip,true);

test('넓은 전장은 16개 기본 화면 크기이며 진형만 바꿔도 같은 지형과 적을 유지한다',()=>{
  const formations=new Set();
  for(let seed=0;seed<200;seed++){
    const map=generate(seed),front=generate(seed,'front'),rear=generate(seed,'rear');
    const nav=Arena.navigation(map);
    assert.deepEqual([map.width,map.height],[2400,1600]);
    assert.equal(map.landmarks.length,12);
    assert.ok(map.blocks.length>=34);
    assert.deepEqual(map.blocks,front.blocks);
    assert.deepEqual(map.mud,rear.mud);
    assert.deepEqual(map.cover,rear.cover);
    assert.deepEqual(map.starts.g2,front.starts.g2);
    assert.ok(distance(front.starts.leon,rear.starts.leon)>145);
    for(const point of [front.starts.leon,rear.starts.leon,...Object.values(map.starts)]){
      assert.ok(nav.walkable(point));
    }
    assert.ok(distance(map.starts.g2,map.starts.leon)>720);
    formations.add(map.formation);
  }
  assert.equal(formations.size,5);
});

test('200개 전장에서 세 적 위치를 순서대로 방문해도 모서리에서 정체되거나 장애물을 통과하지 않는다',()=>{
  for(let seed=0;seed<200;seed++){
    const map=generate(seed,'front',seed%2===0),nav=Arena.navigation(map);
    const u={...map.starts.leon,hp:1};
    for(const id of ['g2','g3','g1']){
      const target=map.starts[id];
      for(let tick=0;tick<370&&distance(u,target)>12;tick++){
        const from={...u};
        assert.ok(nav.move(u,target,11,[u])>0,'정체 '+seed);
        assert.ok(nav.walkable(u)&&nav.clear(from,u,10));
      }
      assert.ok(distance(u,target)<=12,seed+'번 지도 '+id);
    }
  }
});

test('넓은 지도 외곽과 석벽에 닿으면 강제 이동이 멈춘다',()=>{
  const map=generate(1),nav=Arena.navigation(map);
  const r=map.blocks[0],u={x:r.x-42,y:r.y+9};
  nav.move(u,{x:r.x+100,y:u.y},300,[],true);
  assert.ok(u.x<r.x-10&&u.x>r.x-14);
  const edge={x:50,y:100};
  nav.move(edge,{x:-999,y:100},300,[],true);
  assert.equal(edge.x,32);
});

test('기존 원정은 진행 중이던 방을 마치고 새 전장으로 전환한다',()=>{
  const Year=require('./year.js'),Students=require('./students.js'),Expedition=require('./expedition.js');
  const seed=905,roster=Students.generate(seed),ids=[0,1,2];
  const s={seed,roster,ids,training:ids.map(i=>({choice:roster[i].best,plan:[],equipped:{}}))};
  Year.begin(s);
  Expedition.accept(s,1,0,'guard');Expedition.enter(s,0);
  const t=s.year.trip;
  assert.equal(Expedition.options(s).wide,true);
  t.engaged=true; // v0.7 saved without a wide flag
  assert.equal(Expedition.options(s).wide,false);
  const opts=Expedition.options(s),p=s.year.people[0],a=s.training[0];
  const r=require('./engine.js').simulate(p.stats,a.choice,'guard',[a.equipped[a.choice],null],'normal',opts);
  assert.equal(r.arena.width,600);
  Expedition.resolve(s,0,r);
  assert.equal(t.status,'active');
  Expedition.enter(s,t.nodes[0].next.find(i=>t.nodes[i].kind==='fight'));
  assert.equal(Expedition.options(s).wide,true);
});

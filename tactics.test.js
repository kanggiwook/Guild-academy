const {test}=require('node:test');
const assert=require('node:assert/strict');
const Engine=require('./engine.js');
const Arena=require('./arena.js');
const Tactics=require('./tactics.js');

const distance=(a,b)=>Math.hypot(a.x-b.x,a.y-b.y);
const run=(options={})=>Engine.simulate({sword:15},'sword','guard',['cleave','chain'],'normal',
  {wide:true,arenaSeed:935,...options});

test('넓은 전장만 기동 규칙을 적용하고 준비 화면과 저장 후 재생의 모든 프레임이 일치한다',()=>{
  const opts={wide:true,arenaSeed:0,mission:'pass',maneuver:'flank'};
  const battle=run(opts);
  assert.deepEqual(battle,run(JSON.parse(JSON.stringify(opts))));
  assert.deepEqual(battle.arena,Arena.generate(0,'pass',undefined,undefined,true));
  assert.deepEqual([battle.arena.width,battle.arena.height],[2400,1600]);
  assert.deepEqual(run(),run({maneuver:'adaptive'}));
  const old=run({wide:false}),archive=run({wide:undefined,arenaSeed:undefined});
  assert.equal(old.arena.width,600);
  assert.equal(archive.arena,undefined);
  for(const replay of [old,archive]){
    assert.ok(replay.frames.length<=241);
    assert.equal(replay.frames[0][0].intent,undefined);
    assert.equal(replay.metrics?.marchDistance,undefined);
  }
  assert.deepEqual(old,run({wide:false,maneuver:'kite'}));
});

test('교전 중 측면 이동과 거리 확보는 실제 이동이며, 후열 순찰은 전투 합류로 이어진다',()=>{
  const flank=run({maneuver:'flank'}),kite=run({maneuver:'kite'}),hold=run({maneuver:'hold'});
  assert.ok(flank.metrics.flanks>0);
  assert.ok(kite.metrics.retreats>0);
  assert.ok(flank.metrics.tacticalDistance>hold.metrics.tacticalDistance+60);
  assert.ok(kite.metrics.tacticalDistance>hold.metrics.tacticalDistance+60);
  assert.ok(hold.frames.some(f=>f[0].intent==='진형 유지'));
  const rear=flank.frames.map(f=>f.find(u=>u.id==='g2'));
  assert.ok(rear.some(u=>u.intent==='순찰'));
  assert.ok(rear.some(u=>u.intent==='조준 사격'));
  assert.ok(distance(rear[0],rear.at(-1))>300);
  const escort=flank.frames.map(f=>f[2]);
  assert.ok(distance(escort[0],escort.at(-1))>200);
  assert.ok(escort.some(u=>u.intent==='대열 합류'&&u.target));
  assert.ok(flank.metrics.marchSpeed>flank.metrics.speed);
});

function trainingRange(cover=[]){
  const arena={seed:0,width:2400,height:1600,blocks:[],mud:[],cover};
  const unit=(id,x,y,range)=>({id,x,y,range,speed:5.5,hp:80,maxHp:80,damage:10,ready:12,swings:1});
  const units=[unit('leon',500,500,175),unit('vet',405,605,63),unit('herb',410,410,0),
    unit('g1',572,500,45),unit('g2',1870,850,155),unit('g3',1380,1300,45)];
  const metrics={mudTicks:0,blockedTicks:0};
  const ai=Tactics.create({arena,nav:Arena.navigation(arena),units,allies:units.slice(0,3),
    enemies:units.slice(3),metrics,tactic:'guard',options:{maneuver:'kite'}});
  return {ai,units,metrics};
}

test('활을 재장전할 때 가까운 적과 거리를 벌리고, 사선이 열린 엄폐 지대가 있으면 이동한다',()=>{
  for(const covered of [true,false]){
    const cover=covered?[{x:426,y:470,w:52,h:60}]:[];
    const {ai,units:[archer,,,foe],metrics}=trainingRange(cover);
    const start=distance(archer,foe);
    for(let tick=1;tick<=7;tick++)assert.equal(ai.act(archer,tick,foe),undefined);
    assert.ok(distance(archer,foe)>start+14);
    if(covered){
      assert.ok(archer.x<=478);
      assert.equal(metrics.repositions,1);
    }else assert.equal(metrics.retreats,1);
    assert.equal(ai.act(archer,12,foe),foe);
  }
});

test('모든 무기와 임무에서 시간·이동 경계를 지키며 교전 중 벽에 장시간 멈추지 않는다',()=>{
  const weapons=Object.keys(Engine.initial());
  let extended=0;
  for(let i=0;i<32;i++){
    const weapon=weapons[i%8],skill=Engine.skills.find(s=>s.group===weapon).id;
    const o={wide:true,mission:['canal','ruins','pass','citadel'][Math.floor(i/8)],arenaSeed:i*80329,
      maneuver:['adaptive','flank','kite','hold'][i%4]};
    if(i%3===1)o.expedition={rank:2,veteran:'guard',monsters:['wolf','shaman','orc'],boss:true};
    const r=Engine.simulate({[weapon]:16},weapon,'guard',[skill,'chain'],'normal',o);
    const nav=Arena.navigation(r.arena);
    assert.ok(r.frames.length<=601);
    if(r.frames.length>241)extended++;
    let idle=0;
    for(const [tick,f] of r.frames.entries()){
      for(const u of f){
        assert.ok(u.intent&&(!u.target||f.some(v=>v.id===u.target)));
        assert.ok(u.x>=31.9&&u.x<=2368.1&&u.y>=61.9&&u.y<=1568.1);
        assert.ok(nav.clear(u,u,9.8));
      }
      const hero=f[0];
      if(tick&&hero.hp>0&&nav.wallDistance(hero)<17&&distance(hero,r.frames[tick-1][0])<1)idle++;
      else idle=0;
      assert.ok(idle<35,'wall pause: '+o.arenaSeed);
    }
    assert.ok(r.events.some(e=>e.damage>0&&e.tick<100));
    assert.ok(r.metrics.marchDistance>100);
  }
  assert.ok(extended);
});

test('엄호 학생이 약초사에게 향하는 적을 가로막으며 속박되면 접근을 중단한다',()=>{
  const {ai,units:[hero,,civilian,foe],metrics}=trainingRange();
  Object.assign(hero,{x:460,y:575,range:45});
  Object.assign(civilian,{x:460,y:500});
  Object.assign(foe,{x:680,y:500,target:civilian.id});
  const oldDistance=distance(hero,foe);
  for(let tick=1;tick<=5;tick++)ai.act(hero,tick,foe);
  assert.equal(hero.intent,'진로 차단');
  assert.equal(hero.target,foe.id);
  assert.equal(metrics.intercepts,1);
  assert.ok(distance(hero,foe)<oldDistance-15);
  const previous={...hero};
  hero.rooted=10;
  ai.act(hero,6,foe);
  assert.equal(hero.intent,'속박');
  assert.equal(distance(previous,hero),0);
});

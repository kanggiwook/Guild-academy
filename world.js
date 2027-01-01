// One simulation per career. All clocks (including delayed choices) are elapsed
// weeks so a graduation, save, or unavailable agenda slot cannot lose a letter.
const World=(()=>{
  const events=typeof module==='undefined'?WorldEvents:require('./world-events.js');
  // Quarterly destination order and the atlas's trade circuit differ.
  const routes=[
    {id:'canal',name:'서부 수로',role:'canal',guild:'수로 조합',actor:'갑문장 세린',
      goods:'약초',hazard:'제방 붕괴',patrol:'제방 보강',project:'공동 약초밭 개간'},
    {id:'ruins',name:'동부 유적',role:'east',guild:'동부 탐사단',actor:'조사관 라울',
      goods:'마정석',hazard:'봉인 균열',patrol:'봉인 보수',project:'고대 비문 공개 강독'},
    {id:'pass',name:'북부 산길',role:'north',guild:'북부 길드',actor:'정찰대장 미라',
      goods:'철광석',hazard:'산적 습격',patrol:'산적 소탕',project:'산길 이정표 교체'},
    {id:'citadel',name:'왕도',role:'royal',guild:'왕립 길드',actor:'군수관 브란',
      goods:'훈련 장비',hazard:'외성 돌파',patrol:'성벽 복구',project:'시민 방어 훈련'}
  ];
  const circuit=['canal','pass','ruins','citadel'];
  const warnings={
    canal:['수로에 짙은 안개','제방 균열'],ruins:['발굴장 낙석','회랑 일부 침하'],
    pass:['산길 통행 지연','호위대 실종'],citadel:['외성 경계 강화','성문 봉쇄']
  };
  const bounds=(n,min=0,max=100)=>Math.max(min,Math.min(max,n));
  const bonus=(n,max)=>bounds(Math.round(n),-max,max)||0;
  // Mulberry32. UI queries never consume random draws.
  function draw(w,n){
    let a=w.rng=(w.rng+0x6d2b79f5)>>>0;
    a=Math.imul(a^(a>>>15),a|1);
    a^=a+Math.imul(a^(a>>>7),a|61);
    return Math.floor(((a^(a>>>14))>>>0)/4294967296*n);
  }
  function init(c,seed=0){
    if(c.world)return c.world;
    const w=c.world={seed:seed>>>0,rng:seed>>>0,tick:0,week:0,cohort:c.cohort||1,
      regions:{},news:[],seen:[],queue:[],initiative:[],lastRegion:'',pending:null,graduate:0};
    for(const r of routes){
      const town=w.regions[r.id]={...r,danger:30+draw(w,36),trade:35+draw(w,36),trust:40+draw(w,21)};
      town.action=town.danger>=55?r.patrol+' 인원 모집':town.trade<=45?r.goods+' 재고 조사':r.project+' 준비';
    }
    w.nextEvent=2+draw(w,4);
    return w;
  }
  function report(w,r,kind,text){
    w.news.unshift({week:w.week,cohort:w.cohort,region:r.id,kind,text});
    if(w.news.length>120)w.news.length=120;
  }
  // Return the actual change, including at the limits of the scale.
  function adjust(r,delta){
    const changes=[];
    for(const [stat,label] of [['danger','위험'],['trade','교역'],['trust','신뢰']]){
      const before=r[stat];
      r[stat]=bounds(before+(delta[stat]||0));
      const n=r[stat]-before;
      if(n)changes.push(label+' '+(n>0?'+':'')+n);
    }
    return changes.length?' · '+changes.join(' / '):'';
  }
  function pulse(w,local){
    const towns=circuit.map(id=>w.regions[id]);
    // Condition at the start of the week governs all shipments this week.
    const supply=towns.map(r=>r.danger>=70?-1:r.danger<40&&r.trade>=65?1:0);
    for(const [i,r] of towns.entries()){
      const exposure=r===local?66:45;
      const demand=51+(50-r.danger)*.6;
      adjust(r,{
        danger:draw(w,3)-1+bonus((exposure-r.danger)/24,1),
        trade:draw(w,3)-1+bonus((demand-r.trade)/24,1)+supply[(i+3)%4],
        // Old favours fade, particularly when the guild has few recent contacts.
        trust:draw(w,34)<Math.abs(50-r.trust)?Math.sign(50-r.trust):0
      });
    }
    // A local emergency interrupts the next market down the route.
    if(draw(w,100)<30){
      const r=draw(w,3)?local:towns[draw(w,4)], next=towns[(towns.indexOf(r)+1)%4];
      const shock=adjust(r,{danger:7+draw(w,7),trade:-6,trust:-1});
      const shortage=adjust(next,{trade:-3});
      const cause=r.danger>=70?r.hazard:warnings[r.id][r.danger>=50?1:0];
      report(w,r,'hazard',cause+shock+' · '+next.name+'행 '+r.goods+' 운송 중단'+shortage);
    }
    // One guild takes the initiative each week. Relief and patrols consume
    // supplies, trade convoys expose a road to danger and link both markets.
    if(!w.initiative.length)w.initiative=routes.map(r=>r.id);
    const r=w.regions[w.initiative.splice(draw(w,w.initiative.length),1)[0]];
    const next=towns[(towns.indexOf(r)+1)%4];
    const need=draw(w,100);
    let result,kind='guild';
    if(r.danger>=65||need<r.danger-16){
      r.action=r.patrol;
      result=adjust(r,{danger:-8,trade:-2});
    }else if(r.trade<40||need<60+Math.floor(r.trust*.3)){
      kind='trade';
      r.action=next.name+'행 '+r.goods+' 수송';
      result=adjust(r,{trade:4,danger:2})+' · '+next.name+adjust(next,{trade:3});
    }else{
      r.action=r.project;
      result=adjust(r,{trust:3,danger:-2,trade:-1});
    }
    report(w,r,kind,r.actor+' · '+r.action+result);
  }
  function graduate(w,alumni){
    if(!alumni?.length||w.tick%3)return;
    // Round-robin prevents early graduates monopolising the news forever.
    let a;
    for(let i=0;i<alumni.length;i++){
      const person=alumni[w.graduate++%alumni.length];
      if(!person.recovering){a=person;break}
    }
    if(!a)return;
    const towns=Object.values(w.regions),teacher=a.role==='teacher';
    const r=towns.find(r=>r.role===a.role)||towns.reduce((b,x)=>x.danger>b.danger?x:b);
    const chance=60+(a.stats?.[a.weapon]||0)+(a.attrs?.판단||0)-r.danger/2;
    const win=teacher||draw(w,100)<bounds(chance,25,95);
    const task=teacher?'현지 강습':r.danger>=50?r.patrol:r.goods+' 호위';
    const result=adjust(r,teacher?{trust:3}:!win?{danger:3,trade:-2}:
      r.danger>=50?{danger:-5,trust:2}:{trade:4,trust:1});
    const note=task+(win?' 완료':' 중 철수')+result;
    (a.log??=[]).unshift(w.cohort+'기 '+w.week+'주 · '+r.name+' · '+note);
    report(w,r,'alumni',a.person.name+'('+a.cohort+'기) · '+note);
  }
  function pick(w,local){
    // Exhaust the pool before reusing a story, favouring current needs.
    let choices=events.filter(e=>!w.seen.includes(e.id));
    if(!choices.length){
      const previous=w.seen.at(-1);
      w.seen=[];
      choices=events.filter(e=>e.id!==previous);
    }
    const weights=choices.map(e=>{
      const r=w.regions[e.region];
      const need=e.trigger==='trade'?100-r.trade:e.trigger==='trust'?100-r.trust:r.danger;
      return (20+need)*(r===local?3:1)*(r.id===w.lastRegion?1:3);
    });
    let n=draw(w,weights.reduce((a,b)=>a+b,0));
    const e=choices[weights.findIndex(v=>(n-=v)<0)];
    w.seen.push(e.id);
    w.nextEvent=w.tick+7+draw(w,4);
    return e;
  }
  function tick(c,ctx={}){
    const w=init(c);
    if(w.pending)return w.pending;
    w.tick++;
    w.week=ctx.week??(w.tick-1)%52+1;
    w.cohort=ctx.cohort??c.cohort??Math.ceil(w.tick/52);
    const local=w.regions[routes[Math.floor((w.week-1)/13)].id];
    pulse(w,local);
    graduate(w,c.alumni);
    if(ctx.exam||ctx.allowEvent===false)return null;
    const due=w.queue.findIndex(q=>q.due<=w.tick);
    if(due<0&&w.nextEvent>w.tick)return null;
    const e=due<0?pick(w,local):w.queue.splice(due,1)[0].event;
    w.lastRegion=e.region;
    // Copy the full branch into the save to insulate it from catalogue changes.
    w.pending={...JSON.parse(JSON.stringify(e)),token:w.seed+'-'+w.tick,followup:due>=0};
    return w.pending;
  }
  function resolve(c,event,index){
    const w=c.world,p=w?.pending;
    if(!p||event?.token!==p.token||event.id!==p.id||!Number.isInteger(index)||!p.choices[index])return false;
    const ch=p.choices[index],r=w.regions[p.region];
    let delta=adjust(r,ch);
    if(ch.follow){
      const e={...ch.follow,id:p.id+'-'+index,region:r.id,origin:p.title};
      const wait=2+draw(w,3);
      w.queue.push({due:w.tick+wait,event:e});
      delta+=' · 약 '+wait+'주 뒤 회신 예정';
    }
    report(w,r,'choice',p.title+' · '+ch.name+delta);
    w.pending=null;
    // Leave a teaching week between decisions even if a letter took a root slot.
    w.nextEvent=Math.max(w.nextEvent,w.tick+2);
    return true;
  }
  // Quarter results feed back into the place that hosted the expedition.
  function outcome(c,mission,wins,attempts){
    const w=c.world,r=w?.regions[mission];
    if(!r||!attempts)return;
    const score=bonus((wins/attempts-.5)*12,6);
    const delta=adjust(r,{danger:-score,trade:Math.round(score/2),trust:Math.sign(score)*3});
    report(w,r,'outcome','분기 실습 '+attempts+'회 중 '+wins+'회 성공'+delta);
  }
  function expedition(c,mission,note,win,failed,week){
    const w=c.world,r=w.regions[mission];
    const delta=adjust(r,win?{danger:-4,trust:2,trade:1}:failed?{danger:2}:{});
    report(w,r,'expedition',note+delta);
    Object.assign(w.news[0],{week,cohort:c.cohort});
  }
  function modifiers(c,mission){
    const r=c.world?.regions[mission];
    if(!r)return {hp:0,power:0,reward:0,alumni:0};
    return {
      hp:bonus((50-r.danger)/5,10),
      power:bonus((r.trade+r.trust-100)/32,2),
      reward:bonus((r.danger+r.trust-100)/10,6),
      alumni:bonus((r.trust-r.danger)/3,16)
    };
  }
  function market(c,role){
    if(!['royal','east','north'].includes(role)||!c.world)return 0;
    const r=Object.values(c.world.regions).find(r=>r.role===role);
    return bonus((r.trade-50)*.8+(r.trust-50)*.6+(r.danger-50)*.3,50);
  }
  function school(c){
    if(!c.world)return {rest:0,training:0};
    const {canal,ruins,pass,citadel}=c.world.regions;
    return {
      rest:bonus((canal.trade+canal.trust-canal.danger-50)/12,4),
      training:bonus((ruins.trade+pass.trade+citadel.trust-150)/8,8)
    };
  }
  return {init,tick,resolve,expedition,outcome,modifiers,market,school};
})();
if(typeof module!=='undefined')module.exports=World;

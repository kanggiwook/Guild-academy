// A notice board and its floor plans depend only on the week and world.
// Previewing a contract or loading a checkpoint never rerolls a route.
const Expedition=(()=>{
  const year=typeof module==='undefined'?Year:require('./year.js');
  const people=typeof module==='undefined'?Students:require('./students.js');
  const data=typeof module==='undefined'?Contracts:require('./contracts.js');
  const learning=typeof module==='undefined'?Learning:require('./learning.js');
  const fixed=people.generate(489322);
  const veterans=Object.fromEntries(['guard','archer','healer'].map((key,i)=>{
    const weapon=['shield','bow','staff'][i], info=data.veterans[key];
    const person={...fixed.find(s=>s.best===weapon),name:info.name};
    return [key,{...info,person,weapon}];
  }));
  const round=n=>Math.round(n*10)/10;
  function random(seed){
    return limit=>{
      seed=(seed+0x9e3779b9)>>>0;
      let h=Math.imul(seed^seed>>>16,0x21f0aaad);
      h=Math.imul(h^h>>>15,0x735a2d97);
      return Math.floor(((h^h>>>15)>>>0)/4294967296*limit);
    };
  }
  const bonuses=[
    {label:'회복약 · 피로 −12',rest:12},
    {label:'마력 결정 · 마력 +0.4',mana:.4},
    {label:'추천장 · 명성 +2',renown:2},
    {label:'조준 교본 · 정밀 +0.5',attr:'정밀'},
    {label:'행군 교본 · 지구력 +0.5',attr:'지구력'},
    {label:'협공 교본 · 협동 +0.5',attr:'협동'}
  ];
  function board(s){
    const w=s.career.world;
    const roll=random(w.seed^Math.imul(w.tick+1,0x9e3779b1));
    const pool=[...year.missions];
    return [1,2,3].map(rank=>{
      const mission=pool.splice(roll(pool.length),1)[0], region=w.regions[mission];
      const d=data.regions[mission],seed=roll(2**32);
      const length=3+roll(2)+(rank===3?1:0);
      return {mission,rank,seed,length,bonus:bonuses[seed%bonuses.length],place:d.places[roll(d.places.length)],
        ...d.requests[roll(d.requests.length)],guild:region.guild,
        reward:9*rank+roll(8)+Math.floor(region.danger/12)+length, danger:region.danger};
    });
  }
  function generate(job){
    const {seed,mission,length,rank}=job, roll=random(seed);
    const d=data.regions[mission],names=d.rooms.slice();
    const types=Object.keys(data.monsters);
    const pick=items=>items[roll(items.length)];
    const levels=[],nodes=[];
    for(let i=0;i<length;i++){
      const last=i===length-1;
      const kinds=i===0?['fight']:last?['boss']:i===1?['fight',pick(['cache','camp'])]:
        [pick(['fight','cache']),'camp'];
      if(i>0&&!last&&roll(3)===0)kinds.push(kinds[0]==='cache'?'fight':'cache');
      if(roll(2))kinds.reverse();
      const level=[];
      for(const kind of kinds){
        const combat=['fight','boss'].includes(kind);
        const name=names.length?names.splice(roll(names.length),1)[0]:pick(d.rooms);
        const node={id:nodes.length,kind,name,depth:i,seed:roll(2**32),next:[],
          loot:pick(d.loot),value:kind==='camp'?0:rank+roll(4)+(kind==='cache'?5:1),
          monsters:combat?[pick(types),pick(types),pick(types)]:[]};
        nodes.push(node);level.push(node.id);
      }
      // Join neighbouring paths. Every node can be entered and can reach the boss.
      const prev=levels.at(-1);
      if(prev){
        for(let j=0;j<prev.length;j++){
          const exits=nodes[prev[j]].next;
          for(let k=0;k<level.length;k++){
            if(prev.length===1||level.length===1||j===k||roll(3)===0)exits.push(level[k]);
          }
          if(!exits.length)exits.push(level.at(-1));
        }
        for(const id of level)if(!prev.some(n=>nodes[n].next.includes(id)))nodes[prev.at(-1)].next.push(id);
      }
      levels.push(level);
    }
    return {levels,nodes};
  }
  function accept(s,rank,id,veteran){
    const y=s.year,p=y.people[id];
    if(y.trip||y.signing||year.exam(y)||y.pending!==null||!s.ids.includes(id)||p.injury||
       !Object.hasOwn(veterans,veteran)||![1,2,3].includes(rank))return false;
    const job=board(s)[rank-1];
    y.trip={job,id,veteran,...generate(job),path:[],room:null,bag:[],vitality:1,vetVitality:1,
      battles:0,wins:0,damage:0,learned:[],gains:{},status:'active',note:'첫 방을 선택해 탐험을 시작하세요.'};
    return true;
  }
  const available=t=>t.status!=='active'||t.room!==null?[]:t.path.length?t.nodes[t.path.at(-1)].next:[0];
  function collect(t,n){
    if(n.value)t.bag.push({name:n.loot,value:n.value});
    t.path.push(n.id);t.room=null;
  }
  function recover(t,amount){
    for(const key of ['vitality','vetVitality'])t[key]=Math.min(1,t[key]+amount);
  }
  function enter(s,room){
    const t=s.year.trip;
    if(!t||!available(t).includes(room))return false;
    const n=t.nodes[room];
    if(n.monsters.length){t.room=room;return true}
    collect(t,n);
    if(n.kind==='camp'){
      recover(t,.45);t.note=n.name+'에서 야영했습니다. 두 사람의 체력을 최대 45%p 회복했습니다.';
    }else t.note=n.name+'에서 '+n.loot+' 획득 · 환금가 '+n.value+' G';
    return true;
  }
  function options(s){
    const t=s.year.trip,n=t.nodes[t.room],v=veterans[t.veteran];
    const o=year.options(s,t.id,t.job.mission);
    // An interrupted 0.7 fight still has its old arena when resumed.
    if(t.engaged)o.wide=t.wide===true;
    return {...o,arenaSeed:n.seed,escort:v.person,escortWeapon:v.weapon,assist:0,
      expedition:{monsters:n.monsters,rank:t.job.rank,boss:n.kind==='boss',veteran:t.veteran,
        vitality:t.vitality,vetVitality:t.vetVitality,place:t.job.place,room:n.name}};
  }
  function resolve(s,room,result){
    const y=s.year,t=y.trip;
    if(!t||t.status!=='active'||room===null||t.room!==room)return false;
    const p=y.people[t.id],profile=people.upgrade((s.roster||people.all)[t.id]),w=s.training[t.id].choice;
    const n=t.nodes[room],end=result.frames.at(-1);
    const ratio=id=>{const u=end.find(u=>u.id===id);return u.hp/u.maxHp};
    const damage=result.events.reduce((a,e)=>a+(e.from==='leon'?e.damage:0),0);
    t.engaged=false;
    t.battles++;t.damage+=damage;
    t.vitality=ratio('leon');t.vetVitality=ratio('vet');
    const growth=people.gain(profile,p.stats,p.history.map(h=>h.what),w);
    const gain=Math.max(.1,round(growth*(result.success?.36:.19)*(1-p.fatigue/170)));
    p.stats[w]=round(p.stats[w]+gain);p.seen[w]++;
    t.gains[w]=round((t.gains[w]||0)+gain);
    const learned=learning.field(p,profile,w,y.week+1,{damage,success:result.success,
      casts:result.casts.map(c=>c.skill)},t.battles);
    t.learned.push(...learned);
    year.autoEquip(p,s.training[t.id]);
    const summary=n.name+' · '+(result.success?'돌파':'패배')+' · '+damage+' 피해';
    if(result.success){
      t.wins++;collect(t,n);
      recover(t,.18+p.attrs.회복력/100);
      t.note=summary+' · '+n.loot+' 획득';
      if(n.kind==='boss')t.status='cleared';
    }else{
      t.note=summary;t.room=null;t.status='failed';
    }
    return {learned,gain};
  }
  function payout(t){
    const items=t.bag.reduce((sum,b)=>sum+b.value,0);
    return {items:t.status==='failed'?Math.floor(items/2):items,fee:t.status==='cleared'?t.job.reward:0};
  }
  function settle(s){
    const t=s.year.trip;
    if(!t||t.engaged)return false;
    if(!t.battles){delete s.year.trip;return {cancelled:true}}
    if(t.status==='active')t.status='retreated';
    const {fee,items}=payout(t);
    return year.returnTrip(s,fee+items);
  }
  return {board,generate,veterans,accept,available,enter,options,resolve,settle,payout};
})();
if(typeof module!=='undefined')module.exports=Expedition;

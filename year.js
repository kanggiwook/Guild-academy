// One clock for the entire cohort. Each quarter has 12 teaching weeks and one field exam.
const Year = (() => {
  const pupils=typeof module==='undefined'?Students:require('./students.js');
  const events=typeof module==='undefined'?YearEvents:require('./events.js');
  const learning=typeof module==='undefined'?Learning:require('./learning.js');
  const realm=typeof module==='undefined'?World:require('./world.js');
  const groups={
    신체:['근력','민첩','지구력','회복력'], 기술:['정밀','균형','방어','기동'],
    정신:['판단','집중','협동','의지'], 마력:['마력량','제어','감응','신앙']
  };
  const classes={body:'체력 단련',drill:'전술 훈련',control:'마력 제어',spirit:'정령 교감',faith:'신앙 수련',trial:'교차 실습',rest:'휴식'};
  const lessons={body:groups.신체,drill:['판단','협동','방어','기동'],control:['마력량','제어','집중'],
    spirit:['감응','마력량','정밀'],faith:['신앙','의지','회복력'],trial:['균형','판단','집중']};
  const specialties={sword:['균형','정밀'],spear:['정밀','기동'],bow:['집중','정밀'],axe:['근력','균형'],
    dagger:['민첩','기동'],hammer:['근력','지구력'],shield:['방어','의지'],staff:['제어','감응']};
  const missions=['canal','ruins','pass','citadel'];
  const seasons=['봄','여름','가을','겨울'];
  const jobs=[
    ['수로 난민 호위','제방 보수','식수 정화'],
    ['마정석 운반','지하 회랑 정찰','고대 봉인 해제'],
    ['상단 호위','산적 소굴 급습','봉화 복구'],
    ['왕도 성벽 방어','보급로 탈환','방어 결계 유지']
  ];
  const paths={royal:'왕립 길드',north:'북부 길드',east:'동부 탐사단',teacher:'아카데미 교관',hero:'소속 모험가',free:'자유 모험가'};
  const target=4;
  const round=n=>Math.round(n*10)/10;
  const clamp=(n,lo=0,hi=100)=>Math.min(hi,Math.max(lo,n));
  function roll(seed,n){
    let x=Math.imul(seed+n*31,0x45d9f3b);
    x=Math.imul(x^(x>>>16),0x45d9f3b);
    return ((x^(x>>>16))>>>0)%100;
  }
  function profile(s){
    const seed=(s.look?.colors||300)+s.id*71;
    const base=Object.fromEntries(Object.values(groups).flat().map((k,i)=>[k,5+roll(seed,i)%10]));
    const talent=Object.keys(groups)[roll(seed,22)%4];
    return {seed,base,talent,attrs:{...base},stats:{...s.stats},fatigue:5,mood:75,injury:0,
      seen:Object.fromEntries(pupils.keys.map(k=>[k,0])),schedule:[],history:[],exams:[],path:'control',mana:0};
  }
  function curriculum(weapon,type='balanced'){
    if(type==='scout')return ['trial',weapon,'trial','rest'];
    if(type==='magic')return ['control','spirit',weapon,'rest'];
    if(type==='focus')return [weapon,weapon,weapon,'rest'];
    if(type==='fitness')return ['body','drill','body','rest'];
    return [weapon,'body',weapon,'rest',weapon,'drill','control','rest',weapon,weapon,'drill','rest'];
  }
  function setPlan(p,from,weapon,type,count=12){
    const cycle=curriculum(weapon,type);
    for(let i=from;i<Math.min(48,from+count);i++)p.schedule[i]=cycle[(i-from)%cycle.length];
  }
  function found(gold){
    return {cohort:1,gold,renown:0,supply:0,alumni:[],log:[],date:0,buildings:{gym:0,ward:0,library:0}};
  }
  const person=(school,id)=>pupils.upgrade((school.roster||pupils.all)[id]);
  // Keep the world clock and pending choices in the same save as the class.
  function restore(school){
    const {career:c,year:y}=school;
    if(!c.world){
      const w=realm.init(c,(school.seed??school.key??person(school,school.ids[0]).look?.colors??1)>>>0);
      w.tick=(c.cohort-1)*52+y.week;
      w.nextEvent+=w.tick;
    }
    for(const id of school.ids){
      const p=y.people[id],s=person(school,id),t=school.training[id];
      if(!p.learning){
        learning.init(p,s);
        // Reconstruct practice from completed lessons on pre-v0.6 transcripts.
        for(const h of p.history){
          if(h.what==='입학 전 수업'){
            for(const k of t.plan)learning.train(p,s,k,0);
          }else if(h.what==='실습 통과'){
            const e=p.exams[Math.floor((h.week-1)/13)];
            if(e)learning.field(p,s,e.weapon,h.week,{damage:e.damage,success:true,casts:[]});
          }else if(h.what!=='rest')learning.train(p,s,h.what,h.week);
        }
      }
      autoEquip(p,t);
    }
  }
  function autoEquip(p,t){
    t.equipped??={};
    for(const g of [...pupils.keys,'magic'])t.equipped[g]=learning.equip(p,g,t.equipped[g]);
  }
  function begin(school,campaign){
    const people={};
    for(const id of school.ids){
      const s=pupils.upgrade((school.roster||pupils.all)[id]),p=people[id]=profile(s);
      setPlan(p,0,s.best,'balanced',48);
      const t=school.training[id];
      // Pre-calendar saves carry their old lessons as preparatory study.
      if(t.plan.length){
        p.stats=pupils.train(s,t.plan);
        for(const w of t.plan)p.seen[w]++;
        p.history.push({week:0,what:'입학 전 수업',note:t.plan.length+'주 훈련 이수'});
      }
      t.stance='standard';
    }
    school.year={week:0,people,pending:null,signing:false,priority:[],choices:[]};
    school.career=campaign||found(300-school.ids.reduce((n,id)=>n+(school.roster||pupils.all)[id].cost,0));
    restore(school);
  }
  const quarter=y=>Math.floor(y.week/13);
  const index=y=>y.week-quarter(y);
  const exam=y=>y.week<52&&y.week%13===12;
  const staff=(c,role)=>c.alumni.filter(a=>a.role===role);
  function assessment(s,p,w){
    const n=p.seen[w];
    if(n<2)return n?'관찰 중':'미관찰';
    if(n<5)return ['S','A'].includes(s.aptitude[w])?'유망 추정':'보통 추정';
    return s.aptitude[w]+' 확인';
  }
  function lesson(s,p,w,week,c){
    const a=p.attrs,b=c.buildings,local=realm.school(c);
    let note='',gain=0;
    if(p.injury){p.injury--;w='rest';note='부상 치료 · '}
    const efficiency=clamp(1-(p.fatigue>40?(p.fatigue-40)*.009:0)+(p.mood-70)*.003+(a.집중-10)*.012,.35,1.3);
    if(w==='rest'){
      p.fatigue=round(clamp(p.fatigue-29-a.회복력-4*b.ward-local.rest));
      p.mood=clamp(p.mood+9);
      note+='피로 회복';
    }else{
      const exercise=specialties[w]||lessons[w];
      for(const k of exercise){
        const rate=groups[p.talent].includes(k)?1.45:1;
        a[k]=round(Math.min(20,a[k]+(specialties[w]?.24:.53)*rate*efficiency*(a[k]>=15?.5:1)));
      }
      if(specialties[w]){
        const past=p.history.map(h=>h.what);
        const baseGain=pupils.gain(s,p.stats,past,w);
        const teacher=staff(c,'teacher').some(x=>x.weapon===w);
        gain=round(baseGain*efficiency*(1+b.gym*.06+(teacher?.18:0)+local.training/100));
        p.stats[w]=round(p.stats[w]+gain);
        p.seen[w]++;
        note='숙련 +'+gain+(teacher?' · 졸업생 지도':'');
      }else if(w==='trial'){
        const keys=pupils.keys.slice().sort((x,y)=>p.seen[x]-p.seen[y]).slice(0,4);
        for(const k of keys)p.seen[k]++;
        note='관찰 · '+keys.map(k=>['검','창','활','단검','도끼','망치','방패','지팡이'][pupils.keys.indexOf(k)]).join('·');
      }else if(['spirit','faith','control'].includes(w)){
        p.mana=round(Math.min(8,p.mana+.7+.1*b.library));
        if(w!=='control')p.path=w;
        note='마력 수련 '+p.mana+'단계';
      }else note=exercise.join(' · ')+' 성장';
      p.fatigue=clamp(Math.round(p.fatigue+(w==='body'?20:specialties[w]?16:11)-a.지구력*.38-b.ward));
      p.mood=clamp(Math.round(p.mood+(p.fatigue>60?-8:1)+(a.의지-10)*.2));
      if(p.fatigue>=75&&roll(p.seed,week+60)<(p.fatigue-65)*2){
        p.injury=p.fatigue>=90?2:1;
        note+=' · 부상 '+p.injury+'주';
      }
    }
    const learned=w==='rest'?[]:learning.train(p,s,w,week);
    p.history.push({week,what:w,note,fatigue:p.fatigue,mood:p.mood,stats:{...p.stats},learned});
    return learned;
  }
  function pendingEvent(y){
    return typeof y.pending==='number'?events[y.pending]:y.pending;
  }
  function tickWorld(school,examWeek){
    const {year:y,career:c}=school;
    const q=Math.floor((y.week-1)/13);
    // Keep one local school dilemma per season. Other weeks belong to the evolving world.
    const key=c.world.seed+(c.cohort*67);
    const local=!examWeek&&y.week===q*13+6+roll(key,q+314)%5;
    const incident=realm.tick(c,{week:y.week,cohort:c.cohort,exam:examWeek,allowEvent:!local&&!examWeek});
    if(local)y.pending=q*3+roll(key,q+126)%3;
    else if(incident)y.pending=incident;
  }
  function returnTrip(school,gold){
    const {year:y,career:c}=school,t=y.trip;
    if(!t||!t.battles||y.pending!==null||exam(y)||y.signing)return false;
    const p=y.people[t.id],win=t.status==='cleared',failed=t.status==='failed';
    const result=win?'완수':failed?'패배':'철수';
    const bonus=win?t.job.bonus:{};
    if(bonus.attr)p.attrs[bonus.attr]=round(Math.min(20,p.attrs[bonus.attr]+.5));
    if(bonus.mana)p.mana=round(Math.min(8,p.mana+bonus.mana));
    const before=p.fatigue;
    p.fatigue=round(clamp(before-(bonus.rest||0)+14+t.battles*5+t.job.rank*2-p.attrs.지구력*.4));
    p.mood=clamp(p.mood+(win?6:failed?-5:0));
    if(failed&&p.fatigue>=75)p.injury=1;
    const attr=win?'판단':'의지';
    p.attrs[attr]=round(Math.min(20,p.attrs[attr]+.2*t.battles));
    const note=t.job.place+' '+result+' · '+t.wins+'/'+t.battles+'승 · '+t.damage+' 피해 · +'+gold+' G'+(win?' · '+bonus.label:'');
    p.history.push({week:y.week+1,what:'길드 의뢰',note,stats:{...p.stats},learned:t.learned,
      fatigue:p.fatigue,mood:p.mood,gains:t.gains,route:t.path.map(i=>t.nodes[i].name),veteran:t.veteran});
    c.gold+=gold;
    if(win)c.renown+=t.job.rank+(bonus.renown||0);
    y.choices.unshift({week:y.week+1,title:t.job.title,name:person(school,t.id).name,result:note});
    realm.expedition(c,t.job.mission,person(school,t.id).name+' · '+note,win,failed,y.week+1);
    delete y.trip;
    runWeeks(school,1,t.id);
    return {note,attr,gold,learned:t.learned,fatigue:round(p.fatigue-before),injury:p.injury};
  }
  function advance(school,n){return runWeeks(school,n,null)}
  function runWeeks(school,n,returning){
    const {year:y,career:c}=school;
    if(y.trip)return 0;
    let done=0;
    if(n>0&&y.pending===null&&y.week<52&&!exam(y))y.discoveries=[];
    while(done<n&&!exam(y)&&y.week<52&&y.pending===null){
      const i=index(y);
      for(const id of school.ids){
        const p=y.people[id];
        const learned=id===returning?p.history.at(-1).learned:lesson(person(school,id),p,p.schedule[i],y.week+1,c);
        if(learned.length){
          autoEquip(p,school.training[id]);
          y.discoveries.push({id,week:y.week+1,learned});
        }
      }
      y.week++;done++;
      tickWorld(school,false);
    }
    return done;
  }
  function decide(school,i){
    const {year:y,career:c}=school;
    if(y.pending===null)return false;
    const e=pendingEvent(y),ch=e.choices[i];
    if(!ch||c.gold+(ch.gold||0)<0)return false;
    if(typeof y.pending!=='number'&&!realm.resolve(c,e,i))return false;
    c.gold+=ch.gold||0;c.renown=Math.max(0,c.renown+(ch.renown||0));
    for(const p of Object.values(y.people)){
      p.fatigue=round(clamp(p.fatigue+(ch.fatigue||0)));p.mood=clamp(p.mood+(ch.mood||0));
      p.mana=round(clamp(p.mana+(ch.mana||0),0,8));p.attrs.근력=clamp(p.attrs.근력+(ch.strength||0),1,20);
    }
    y.choices.unshift({week:y.week,title:e.title,name:ch.name,result:ch.result});
    y.pending=null;
    return true;
  }
  function options(school,id,region){
    const {year:y,career:c}=school,p=y.people[id],a=p.attrs,t=school.training[id];
    const hero=!region&&staff(c,'hero').find(x=>x.uid===t.escort);
    const affinity=p.path==='spirit'?a.감응:p.path==='faith'?a.신앙:a.제어;
    const mission=region||missions[Math.min(3,quarter(y))];
    const local=realm.modifiers(c,mission);
    const sign=n=>(n>0?'+':'')+n;
    const result=p.exams[quarter(y)];
    const assist=exam(y)&&result&&!result.win&&t.assist?Math.min(4,result.tries):0;
    const arenaSeed=(c.world.seed ^ Math.imul(c.world.tick+1,0x55acb695) ^
      Math.imul(id+1,0x729b47f7) ^ Math.imul((t.attempts??result?.tries??0)+1,0x9e3779b1))>>>0;
    return {mission,arenaSeed,wide:true,maneuver:['flank','kite','hold'].includes(t.maneuver)?t.maneuver:'adaptive',attrs:{...a},stance:t.stance,assist,tries:result?.tries||0,known:p.learning.known.slice(),
      regionNote:'지역 보정 · 체력 '+sign(local.hp)+' / 공격 '+sign(local.power)+' / 보상 '+sign(local.reward)+' G',
      hp:clamp(Math.round((a.지구력+a.방어+a.균형-27)*1.6-p.fatigue*.22-p.injury*12+(p.path==='faith'?a.신앙*.7:0))+local.hp,-25,35),
      power:clamp(Math.round(((['bow','dagger','staff'].includes(t.choice)?a.정밀:a.근력)+a.균형-13)/4+(p.mood-70)/25+(p.path==='spirit'?1:0))+local.power,0,8),
      speed:clamp((a.민첩+a.기동-18)/14-p.fatigue*.005,-.7,1.2),
      haste:clamp(Math.floor((a.판단+a.집중-10)/10),0,2),
      magic:clamp(Math.round(p.mana+(a.마력량+a.제어+affinity-26)/7),0,8),
      mentor:clamp((hero?2:0)+(a.협동>=13?1:0),0,3),escort:hero?.person,escortWeapon:hero?.weapon};
  }
  function record(school,id,success,damage,casts=[]){
    const y=school.year,q=quarter(y),p=y.people[id],t=school.training[id];
    if(!exam(y)||y.pending!==null||p.exams[q]?.win)return false;
    const tries=(p.exams[q]?.tries||0)+1;
    const assist=options(school,id).assist;
    const hard=t.difficulty==='hard'&&!assist;
    const reward=success?Math.max(1,(hard?24:16)+realm.modifiers(school.career,missions[q]).reward-(assist?8:0)):0;
    const e=p.exams[q]={win:success,weapon:t.choice,damage,tries,skill:t.equipped[t.choice],hard,reward,assist,
      learned:p.exams[q]?.learned||[]};
    if(tries===1){
      p.seen[t.choice]+=2;
      e.learned=learning.field(p,person(school,id),t.choice,y.week+1,{success,damage,casts});
      autoEquip(p,t);
    }
    if(success){school.career.gold+=reward;school.career.renown++}
    return true;
  }
  const passed=p=>p.exams.filter(x=>x.win).length;
  function eligible(y){
    return exam(y)&&y.pending===null&&Object.values(y.people).every(p=>p.exams[quarter(y)]?.win);
  }
  function finishQuarter(school){
    const {year:y,career:c}=school;
    if(!eligible(y))return false;
    const q=quarter(y);
    for(const p of Object.values(y.people)){
      const e=p.exams[q];
      p.fatigue=round(clamp(p.fatigue-30));p.injury=0;
      p.history.push({what:'실습 통과',week:y.week+1,note:e.damage+' 피해 · '+e.tries+'회 도전',learned:e.learned||[]});
    }
    y.week++;
    y.discoveries=[];
    for(const t of Object.values(school.training))t.assist=false;
    tickWorld(school,true);
    world(c);
    realm.outcome(c,missions[q],school.ids.length,school.ids.reduce((n,id)=>n+y.people[id].exams[q].tries,0));
    if(y.week===52){
      y.signing=true;
      y.priority=school.ids.slice().sort((a,b)=>merit(y.people[b])-merit(y.people[a])).slice(0,2);
    }
    return true;
  }
  function merit(p){return Math.round(Math.max(...Object.values(p.stats))*3+p.exams.reduce((s,e)=>s+e.damage/40+(e.hard?4:0),0)+p.mana)}
  function offers(school,id){
    const {year:y,career:c}=school,p=y.people[id];
    if(!y.signing||!p||p.signed)return {};
    const score=merit(p);
    const royal=90+score+realm.market(c,'royal');
    if(c.supply<target&&y.priority.includes(id))return {royal};
    const external={north:110+score+Math.floor(p.attrs.근력*3)+realm.market(c,'north'),east:116+score+Math.floor(p.mana*5)+realm.market(c,'east')};
    return c.supply<target?external:{royal,...external,teacher:0,hero:0};
  }
  function sign(school,id,role){
    const {year:y,career:c}=school,p=y.people[id],choices=offers(school,id);
    if(!Object.hasOwn(choices,role))return false;
    const person=pupils.upgrade((school.roster||pupils.all)[id]);
    const weapon=p.exams.at(-1).weapon;
    const a={uid:c.cohort+'-'+id,cohort:c.cohort,person,weapon,role,until:role==='royal'?c.date+4:0,
      stats:{...p.stats},attrs:{...p.attrs},history:p.history,exams:p.exams,seen:p.seen,talent:p.talent,
      skills:p.learning.known.slice(),honors:[],log:[],wins:0};
    a.log.push('제'+c.cohort+'기 졸업 · '+paths[role]+' '+(a.until?'1년 계약':'합류')+' · '+choices[role]+' G');
    p.signed=role;c.gold+=choices[role];c.alumni.push(a);
    if(role==='royal')c.supply++;
    return true;
  }
  function world(c){
    const q=c.date%4;
    c.date++;
    const local=c.world.regions[missions[q]];
    const item={date:c.date,text:local.name+' · '+local.action,news:[]};
    for(const a of c.alumni){
      const teacher=a.role==='teacher';
      // Select a role from this season's needs, the graduate's training and guild.
      const seed=a.person.id+a.cohort*119+c.world.seed;
      const strength=[a.attrs.방어+a.attrs.협동,a.attrs.기동+a.attrs.민첩,a.attrs.제어+a.attrs.감응];
      const preference={royal:0,north:1,east:2}[a.role];
      const scores=strength.map((v,i)=>v+(preference===i?5:0)+roll(seed+c.date,i+30)%8);
      const role=scores.indexOf(Math.max(...scores));
      const resting=!teacher&&a.recovering;
      const task=teacher?'후배 지도':resting?'부상 재활':jobs[q][role];
      const match=(q===1&&a.role==='east')||(q===2&&a.role==='north')||(q===3&&a.role==='royal');
      const region={royal:'citadel',east:'ruins',north:'pass'}[a.role]||missions[q];
      const bonus=realm.modifiers(c,region).alumni;
      const chance=clamp(23+bonus+a.stats[a.weapon]+strength[role]/2+a.attrs.판단+(match?15:0),30,95);
      const win=teacher||(!resting&&roll(seed,c.date)<chance);
      a.recovering=!win&&!resting&&roll(seed,c.date+59)>55+a.attrs.회복력;
      if(win){
        a.wins++;a.stats[a.weapon]=round(a.stats[a.weapon]+.3);
        if(a.role==='hero')c.gold+=24;
        if([1,4,8,16,32].includes(a.wins)){
          const badge='누적 '+a.wins+'승 · '+task;
          a.honors.push(badge);c.renown+=2;item.news.push(a.person.name+' · '+badge);
        }
      }
      const outcome=win?' 성공':resting?' 완료':a.recovering?' 중 부상':' 중 후퇴';
      a.log.unshift(c.date+'분기 · '+paths[a.role]+' · '+task+outcome);
      if(a.until&&a.until<=c.date){
        a.role='free';a.until=0;a.log.unshift(c.date+'분기 · 왕립 길드 계약 만료');
      }

    }
    c.log.unshift(item);
  }
  function hire(c,uid,role){
    const a=c.alumni.find(x=>x.uid===uid);
    if(!a||c.supply<target||!['free','hero','teacher'].includes(a.role)||!['hero','teacher'].includes(role)||role===a.role)return false;
    a.role=role;a.log.unshift(c.date+'분기 · '+paths[role]+' 부임');return true;
  }
  return {groups,classes,missions,seasons,paths,target,profile,begin,restore,pendingEvent,found,quarter,index,exam,assessment,
    autoEquip,returnTrip,setPlan,advance,decide,options,record,eligible,finishQuarter,offers,sign,staff,hire,passed,merit};
})();
if(typeof module!=='undefined')module.exports=Year;

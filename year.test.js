const {test}=require('node:test');
const assert=require('node:assert/strict');
const Year=require('./year.js');
const Students=require('./students.js');
const Engine=require('./engine.js');
const events=require('./events.js');
const World=require('./world.js');
const Learning=require('./learning.js');

function enroll(seed=12,career){
  const ids=[0,1,2], roster=Students.generate(seed);
  assert.ok(Students.eligible(ids,roster));
  const training=Object.fromEntries(ids.map(id=>{
    const choice=roster[id].best;
    const move=Engine.skills.find(s=>s.group===choice).id;
    return [id,{choice,plan:[],difficulty:'normal',equipped:{[choice]:move,magic:'chain'}}];
  }));
  const school={ids,seed,roster,training};
  Year.begin(school,career);
  return school;
}

// Resolve the first affordable branch. A decision blocks the entire class's clock.
function advanceTo(school,week){
  const y=school.year;
  while(y.week<week||y.pending!==null){
    if(y.pending!==null){
      assert.equal(Year.advance(school,1),0);
      const choice=Year.pendingEvent(y).choices.findIndex(ch=>school.career.gold+(ch.gold||0)>=0);
      assert.ok(Year.decide(school,choice));
    }else assert.ok(Year.advance(school,week-y.week)>0);
  }
}

function teach(school){
  const y=school.year,q=Year.quarter(y),choices=y.choices.length;
  advanceTo(school,13*q+12);
  assert.ok(y.choices.length>choices);
  assert.ok(Year.exam(y));
  assert.equal(Year.advance(school,1),0);
  assert.equal(Year.index(y),(q+1)*12);
}

function recordFight(school,id,r){
  const damage=r.events.reduce((n,e)=>n+(e.from==='leon'?e.damage:0),0);
  assert.ok(Year.record(school,id,r.success,damage,r.casts.map(c=>c.skill)));
}

// Every term uses actual acquired skills and the region's current battle modifiers.
function completeYear(school){
  const {year:y,career:c}=school;
  for(const mission of Year.missions){
    teach(school);
    for(const id of school.ids){
      const p=y.people[id],t=school.training[id],w=t.choice;
      t.stance='front';
      for(let attempt=0;attempt<5;attempt++){
        const spell=Learning.equip(p,'magic',attempt?'maul':t.equipped.magic);
        t.equipped.magic=spell;
        t.assist=attempt>=2;
        const options=Year.options(school,id);
        assert.equal(options.mission,mission);
        assert.deepEqual(options.known,p.learning.known);
        assert.ok(Learning.knows(p,t.equipped[w]));
        assert.ok(!spell||Learning.knows(p,spell));
        const r=Engine.simulate(p.stats,w,'guard',[t.equipped[w],spell],t.difficulty,options);
        assert.ok(r.casts.every(cast=>options.known.includes(cast.skill)));
        recordFight(school,id,r);
        if(r.success)break;
      }
      assert.ok(p.exams.at(-1).win,mission+' '+id+' '+w);
    }
    assert.ok(Year.finishQuarter(school));
    assert.equal(c.world.tick,(c.cohort-1)*52+y.week);
    assert.equal(c.world.news[0].kind,'outcome');
  }
  assert.equal(y.week,52);
  assert.equal(Year.advance(school,52),0);
  assert.ok(y.choices.length>4);
  assert.ok(y.signing);
  for(const p of Object.values(y.people)){
    assert.equal(p.history.length,52);
    assert.equal(Year.passed(p),4);
  }
}

test('입학금과 행사 지출은 한 번만 반영하고 부족한 금액은 차감하지 않는다',()=>{
  const s=enroll(34),{year:y,career:c}=s;
  assert.equal(c.gold,300-s.ids.reduce((n,id)=>n+s.roster[id].cost,0));
  Year.advance(s,12);
  const e=Year.pendingEvent(y),i=e.choices.findIndex(ch=>ch.gold < -c.gold);
  assert.ok(i>=0);
  const snapshot=JSON.stringify(s);
  assert.equal(Year.decide(s,i),false);
  assert.equal(Year.decide(s,99),false);
  assert.equal(JSON.stringify(s),snapshot);
  c.gold=-e.choices[i].gold;
  assert.ok(Year.decide(s,i));
  assert.equal(c.gold,0);
  assert.equal(y.pending,null);
  assert.equal(Year.decide(s,i),false);
  assert.equal(y.choices.length,1);
  assert.equal(y.choices[0].name,e.choices[i].name);
});

test('달력 도입 전 학생의 입학 전 훈련을 중복 반영하지 않고 48칸 수업표를 만든다',()=>{
  const plan=['sword','spear','spear','bow'];
  const school={ids:[0,1,2],training:[{plan},{plan:[]},{plan:[]}]};
  Year.begin(school);
  const p=school.year.people[0];
  assert.deepEqual(p.stats,Students.train(Students.all[0],plan));
  assert.equal(p.history[0].week,0);
  assert.equal(p.seen.spear,2);
  assert.equal(p.seen.shield,0);
  assert.equal(p.schedule.length,48);
  const restored=JSON.parse(JSON.stringify(school));
  Year.restore(restored);
  advanceTo(school,4);
  advanceTo(restored,4);
  assert.deepEqual(restored,school);
});

test('적성은 관찰 전 숨겨지며 교차 실습과 개별 수업으로 추정 후 확인한다',()=>{
  const s=enroll(),p=s.year.people[0],student=s.roster[0],w=student.best;
  assert.equal(Year.assessment(student,p,w),'미관찰');
  p.schedule.splice(0,6,'trial','trial',w,w,w,w);
  advanceTo(s,2);
  assert.ok(Object.values(p.seen).every(x=>x===1));
  assert.equal(Year.assessment(student,p,w),'관찰 중');
  advanceTo(s,3);
  const rank=student.aptitude[w];
  assert.equal(Year.assessment(student,p,w),'SA'.includes(rank)?'유망 추정':'보통 추정');
  advanceTo(s,6);
  assert.equal(Year.assessment(student,p,w),rank+' 확인');
  assert.ok(p.stats[w]>student.stats[w]);
});

test('실습 재도전은 중복 보상을 막고 전원이 통과한 뒤에만 계절을 넘긴다',()=>{
  const s=enroll(),{career:c,year:y}=s;
  assert.equal(Year.record(s,0,true,100),false);
  assert.equal(Year.sign(s,0,'royal'),false);
  teach(s);
  const p=y.people[0],w=s.training[0].choice,seen=p.seen[w],fund=c.gold;
  assert.ok(Year.record(s,0,false,0));
  assert.equal(c.gold,fund);
  s.training[0].difficulty='hard';
  assert.ok(Year.record(s,0,true,200));
  assert.equal(p.seen[w],seen+2);
  assert.equal(p.exams[0].tries,2);
  assert.equal(Year.record(s,0,true,200),false);
  const bonus=World.modifiers(c,'canal').reward;
  assert.equal(c.gold,fund+24+bonus);
  assert.ok(Year.record(s,1,true,125));
  assert.equal(Year.finishQuarter(s),false);
  assert.ok(Year.record(s,2,true,185));
  assert.equal(c.gold,fund+24+2*16+3*bonus);
  assert.ok(Year.eligible(y));
  assert.ok(Year.finishQuarter(s));
  assert.equal(Year.finishQuarter(s),false);
  assert.equal(y.week,13);
  assert.equal(Year.index(y),12);
  assert.equal(Year.options(s,1).mission,'ruins');
});

test('3개 기수 동안 우선 지명, 계약 만료, 독립 및 교관·모험가 영입이 이어진다',()=>{
  const first=enroll(12),c=first.career;
  completeYear(first);
  const ranked=first.ids.slice().sort((a,b)=>Year.merit(first.year.people[b])-Year.merit(first.year.people[a]));
  assert.deepEqual(first.year.priority,ranked.slice(0,2));
  const [a,b,other]=ranked;
  assert.deepEqual(Object.keys(Year.offers(first,a)),['royal']);
  assert.deepEqual(Object.keys(Year.offers(first,other)).sort(),['east','north']);
  assert.equal(Year.sign(first,a,'east'),false);
  const fee=Year.offers(first,a).royal,initial=c.gold;
  assert.ok(Year.sign(first,a,'royal'));
  assert.equal(Year.sign(first,a,'royal'),false);
  assert.equal(c.gold,initial+fee);
  assert.ok(Year.sign(first,b,'royal'));
  assert.ok(Year.sign(first,other,'north'));
  const [teacher,hero,transferred]=c.alumni;
  assert.deepEqual(teacher.skills,first.year.people[a].learning.known);
  assert.equal(teacher.until,c.date+4);
  assert.equal(Year.hire(c,teacher.uid,'teacher'),false);
  assert.equal(c.supply,2);

  c.cohort++;
  const second=enroll(34,c);
  completeYear(second);
  assert.equal(c.date,8);
  assert.equal(teacher.role,'free');
  assert.equal(hero.role,'free');
  assert.equal(teacher.until,0);
  assert.ok(teacher.log.some(x=>x.includes('계약 만료')));
  assert.equal(Year.hire(c,hero.uid,'hero'),false);
  for(const id of second.year.priority)assert.ok(Year.sign(second,id,'royal'));
  assert.equal(c.supply,Year.target);
  const remaining=second.ids.find(id=>!second.year.priority.includes(id));
  assert.deepEqual(Object.keys(Year.offers(second,remaining)).sort(),['east','hero','north','royal','teacher']);
  assert.ok(Year.sign(second,remaining,'east'));
  assert.equal(Year.hire(c,transferred.uid,'hero'),false);
  assert.ok(Year.hire(c,teacher.uid,'teacher'));
  assert.equal(Year.hire(c,teacher.uid,'teacher'),false);
  assert.ok(Year.hire(c,hero.uid,'hero'));
  assert.equal(new Set(c.alumni.map(a=>a.uid)).size,6);

  c.cohort++;
  const third=enroll(56,c);
  const opts=Year.options(third,0);
  third.training[0].escort=hero.uid;
  const escorted=Year.options(third,0);
  assert.equal(escorted.mentor,opts.mentor+2);
  assert.equal(escorted.escort.id,hero.person.id);
  assert.equal(escorted.escortWeapon,hero.weapon);
  const baseline=structuredClone(third),tutored=structuredClone(third);
  baseline.career.alumni=[];
  for(const s of [baseline,tutored]){
    s.year.people[0].schedule[0]=teacher.weapon;
    Year.advance(s,1);
  }
  assert.ok(tutored.year.people[0].stats[teacher.weapon]>baseline.year.people[0].stats[teacher.weapon]);
  const wins=teacher.wins;
  completeYear(third);
  assert.equal(c.date,12);
  assert.equal(c.log.length,12);
  assert.equal(teacher.wins,wins+4);
  assert.ok(teacher.honors.length);
  assert.ok(Year.sign(third,third.year.priority[0],'teacher'));
  assert.ok(Year.sign(third,third.year.priority[1],'hero'));
  assert.equal(Year.staff(c,'teacher').length,2);
  assert.equal(Year.staff(c,'hero').length,2);
});

test('v0.6 이전 숫자형 결정과 훈련 이력을 복구하며 미습득 장비를 해제한다',()=>{
  const s=enroll(12),{year:y,career:c}=s;
  // Old saves have a fixed week-four question indexed by 0, not a world event.
  delete c.world;
  delete y.discoveries;
  y.week=4;
  y.pending=0;
  for(const id of s.ids){
    const p=y.people[id],t=s.training[id];
    delete p.learning;
    p.history=['bow','control','body','rest'].map((what,i)=>({what,week:i+1}));
    p.mana=.7;
    t.equipped={sword:'verdict',bow:'hawk',magic:'meteor'};
  }
  const restored=JSON.parse(JSON.stringify(s));
  Year.restore(restored);
  const {year,career,training}=restored;
  assert.equal(career.world.tick,4);
  assert.equal(Year.pendingEvent(year).title,events[0].title);
  assert.equal(Year.advance(restored,1),0);
  for(const id of s.ids){
    const p=year.people[id];
    assert.equal(Learning.status(p,'rain').week,1);
    assert.equal(Learning.status(p,'chain').week,2);
    assert.equal(training[id].equipped.magic,'chain');
    assert.equal(training[id].equipped.bow,'rain');
    assert.equal(training[id].equipped.sword,null);
    assert.deepEqual(p.stats,y.people[id].stats);
    assert.deepEqual(p.seen,y.people[id].seen);
  }
  const snapshot=JSON.stringify(restored);
  Year.restore(restored);
  assert.equal(JSON.stringify(restored),snapshot);
  assert.ok(Year.decide(restored,0));
  assert.equal(Year.decide(restored,0),false);
  assert.equal(Year.advance(restored,1),1);
  assert.equal(career.world.tick,5);
});

test('미결 세계 의뢰는 저장 후에도 같은 선택과 후속 사건을 한 번만 처리한다',()=>{
  const s=enroll(34);
  Year.advance(s,12);
  const event=Year.pendingEvent(s.year),choice=event.choices.findIndex(ch=>ch.follow);
  assert.ok(event.token&&choice>=0);
  const restored=JSON.parse(JSON.stringify(s));
  Year.restore(restored);
  assert.deepEqual(Year.pendingEvent(restored.year),event);
  assert.equal(restored.career.world.pending.token,event.token);
  for(const school of [s,restored]){
    const {career:c,year:y}=school;
    assert.equal(Year.advance(school,1),0);
    assert.ok(Year.decide(school,choice));
    assert.equal(Year.decide(school,choice),false);
    assert.equal(c.world.pending,null);
    assert.equal(c.world.queue.length,1);
    const due=c.world.queue[0].due;
    assert.ok(due>c.world.tick);
    while(y.pending===null||!Year.pendingEvent(y).followup){
      if(y.pending!==null)assert.ok(Year.decide(school,0)||Year.decide(school,1));
      assert.ok(Year.advance(school,1));
    }
    assert.ok(c.world.tick>=due);
    const follow=Year.pendingEvent(y);
    assert.equal(follow.origin,event.title);
    assert.equal(follow.title,event.choices[choice].follow.title);
    assert.equal(c.world.queue.length,0);
    assert.ok(Year.decide(school,0)||Year.decide(school,1));
  }
  assert.deepEqual(restored,s);
});

test('실습 전 모의전은 미습득 기술을 차단하고 첫 정식 실습만 새 기술을 가르친다',()=>{
  const s=enroll(),{year:y,training}=s,p=y.people[0],t=training[0];
  Year.setPlan(p,0,t.choice,'fitness');
  const w='bow',pair=['rain','chain'];
  t.choice=w;
  const simulate=options=>Engine.simulate(p.stats,w,'front',pair,'hard',options);
  assert.equal(t.equipped.bow,null);
  assert.equal(t.equipped.magic,null);
  const mock=simulate(Year.options(s,0));
  assert.deepEqual(mock.casts,[]);
  assert.equal(Year.record(s,0,mock.success,0),false);
  teach(s);
  const before=Year.options(s,0);
  assert.ok(pair.every(id=>!before.known.includes(id)));
  const first=simulate(before);
  assert.deepEqual(first.casts,[]);
  assert.equal(first.success,false);
  recordFight(s,0,first);
  assert.deepEqual(p.exams[0].learned,pair);
  assert.deepEqual([t.equipped[w],t.equipped.magic],pair);
  assert.equal(Learning.status(p,'rain').week,13);
  // Replays use the original knowledge snapshot, while retries use new skills.
  assert.deepEqual(simulate(before).casts,[]);
  const updated=Year.options(s,0);
  const retry=simulate(updated);
  assert.deepEqual(new Set(retry.casts.map(cast=>cast.skill)),new Set(pair));
  const snapshot=structuredClone(p.learning);
  recordFight(s,0,retry);
  assert.deepEqual(p.learning,snapshot);
  assert.equal(p.exams[0].tries,2);
});

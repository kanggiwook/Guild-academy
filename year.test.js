const {test}=require('node:test');
const assert=require('node:assert/strict');
const Year=require('./year.js');
const Students=require('./students.js');
const Engine=require('./engine.js');
const events=require('./events.js');

function enroll(seed=12,career){
  const ids=[0,1,2], roster=Students.generate(seed);
  assert.ok(Students.eligible(ids,roster));
  const training=Object.fromEntries(ids.map(id=>{
    const choice=roster[id].best;
    const move=Engine.skills.find(s=>s.group===choice).id;
    return [id,{choice,plan:[],difficulty:'normal',equipped:{[choice]:move,magic:'chain'}}];
  }));
  const school={ids,roster,training};
  Year.begin(school,career);
  return school;
}

function teach(school){
  const y=school.year,q=Year.quarter(y);
  for(let i=0;i<3;i++){
    assert.equal(Year.advance(school,12),4);
    assert.equal(y.pending,3*q+i);
    assert.equal(Year.advance(school,1),0);
    assert.ok(Year.decide(school,0)||Year.decide(school,1));
  }
  assert.ok(Year.exam(y));
  assert.equal(Year.advance(school,1),0);
  assert.equal(Year.index(y),(q+1)*12);
}

// Run real combat in each term. Failed attempts may retry with a different spell.
function completeYear(school){
  const {year:y}=school;
  for(const mission of Year.missions){
    teach(school);
    for(const id of school.ids){
      const p=y.people[id],t=school.training[id],w=t.choice;
      t.stance='front';
      const options=Year.options(school,id);
      assert.equal(options.mission,mission);
      for(const magic of ['chain','squall','maul','mirror','aegis','haste','spores']){
        t.equipped.magic=magic;
        const r=Engine.simulate(p.stats,w,'guard',[t.equipped[w],magic],t.difficulty,options);
        const damage=r.events.reduce((n,e)=>n+(e.from==='leon'?e.damage:0),0);
        assert.ok(Year.record(school,id,r.success,damage));
        if(r.success)break;
      }
      assert.ok(y.people[id].exams.at(-1).win,mission+' '+id+' '+w);
    }
    assert.ok(Year.finishQuarter(school));
  }
  assert.equal(y.week,52);
  assert.equal(Year.advance(school,52),0);
  assert.equal(y.choices.length,12);
  assert.ok(y.signing);
  for(const p of Object.values(y.people)){
    assert.equal(p.history.length,52);
    assert.equal(Year.passed(p),4);
  }
}

test('입학금과 행사 지출은 한 번만 반영하고 부족한 금액은 차감하지 않는다',()=>{
  const s=enroll(),{year:y,career:c}=s;
  assert.equal(c.gold,300-s.ids.reduce((n,id)=>n+s.roster[id].cost,0));
  assert.equal(Year.advance(s,12),4);
  const price=-events[0].choices[1].gold;
  assert.ok(c.gold<price);
  const snapshot=JSON.stringify(s);
  assert.equal(Year.decide(s,1),false);
  assert.equal(Year.decide(s,99),false);
  assert.equal(JSON.stringify(s),snapshot);
  c.gold=price;
  assert.ok(Year.decide(s,1));
  assert.equal(c.gold,0);
  assert.equal(y.pending,null);
  assert.equal(Year.decide(s,1),false);
  assert.equal(y.choices.length,1);
  assert.equal(y.choices[0].name,events[0].choices[1].name);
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
  assert.equal(Year.advance(school,4),4);
  assert.equal(Year.advance(restored,4),4);
  assert.deepEqual(restored,school);
});

test('적성은 관찰 전 숨겨지며 교차 실습과 개별 수업으로 추정 후 확인한다',()=>{
  const s=enroll(),p=s.year.people[0],student=s.roster[0],w=student.best;
  assert.equal(Year.assessment(student,p,w),'미관찰');
  p.schedule.splice(0,6,'trial','trial',w,w,w,w);
  Year.advance(s,2);
  assert.ok(Object.values(p.seen).every(x=>x===1));
  assert.equal(Year.assessment(student,p,w),'관찰 중');
  Year.advance(s,1);
  const rank=student.aptitude[w];
  assert.equal(Year.assessment(student,p,w),'SA'.includes(rank)?'유망 추정':'보통 추정');
  Year.advance(s,1);
  Year.decide(s,0);
  Year.advance(s,2);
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
  assert.equal(c.gold,fund+24);
  assert.ok(Year.record(s,1,true,125));
  assert.equal(Year.finishQuarter(s),false);
  assert.ok(Year.record(s,2,true,185));
  assert.equal(c.gold,fund+24+2*16);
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

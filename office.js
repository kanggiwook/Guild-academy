const dungeons={
  canal:['무너진 수로','습격병이 후방 약초사를 노립니다.'],
  ruins:['별빛 유적','투석병의 사격을 막고 습격병의 연타를 견디세요.'],
  pass:['잿빛 산길','전사가 베테랑을 밀칩니다. 습격병의 돌진에 대비하세요.'],
  citadel:['얼어붙은 성채','적이 쓰러질 때마다 생존한 적의 공격이 빨라집니다.']
};
const subjectName=k=>weapons[k]?.[0]||Year.classes[k]||k;
const signNumber=n=>(n>0?'+':'')+n;
const gold=n=>n.toLocaleString('ko')+' G';
const saveSchool=()=>storeData(academyKey,school);
const seasonName=y=>Year.seasons[Math.min(3,Year.quarter(y))];
function wide(title,html){
  popup(title,html);modal.classList.add('wide');modal.scrollTop=0;paintFigures();
}
function weaponIcon(w){
  const n=Students.keys.indexOf(w);
  return '<i class="weaponPic" style="--row:'+n+'"></i>';
}
const listen=(selector,callback)=>document.querySelectorAll(selector).forEach(b=>b.onclick=()=>callback(b.dataset));
function standing(c){
  return c.supply>=Year.target?'독립 아카데미':'왕립 길드 파견 '+c.supply+' / '+Year.target+'명';
}
function renderStudyLinks(){
  for(const b of document.querySelectorAll('[data-study]')){
    const p=school.year.people[+b.dataset.study];
    const target=p.learning.target;
    const recent=school.year.discoveries?.filter(d=>d.id===+b.dataset.study).flatMap(d=>d.learned)||[];
    const goal=target?skillById[target].name+' '+Learning.status(p,target).percent+'%':'목표 선택';
    b.innerHTML=icon('spark')+'<b>습득 '+p.learning.known.length+'종</b><span>'+goal+' ›</span>';
    b.onclick=()=>study(+b.dataset.study);
    const list=b.parentNode.querySelector('.newSkills');
    list.innerHTML=recent.map(id=>'<span>'+skillIcon(id)+skillById[id].name+'</span>').join('');
    list.hidden=!recent.length;
  }
}
function office(){
  paused=true;replayOnly=false;battle=null;playOptions=null;
  if(modal.open)modal.close();
  schoolName(school.name);
  if($('#office').hidden)show('office');
  saveSchool();
  if(school.year.trip?.engaged){
    enter(school.year.trip.id);
    return startBattle(false);
  }
  if(school.year.trip)return trail();
  const y=school.year,c=school.career,q=Year.quarter(y),i=Year.index(y),due=Year.exam(y);
  const season=seasonName(y);
  const [place,warning]=dungeons[Year.missions[Math.min(q,3)]];
  const ready=Year.eligible(y),pending=y.pending!==null;
  const completed=y.signing&&school.ids.every(id=>y.people[id].signed);
  const head='<div class="term"><div><small>제'+c.cohort+'기　 /　'+season+' 학기</small><h1>'+
    (y.signing?'졸업식과 진로 계약':(y.week+1)+'주 차 <span>/ 52주</span>')+'</h1></div>'+
    '<div class="balance"><small>'+standing(c)+'</small><b>'+gold(c.gold)+'</b>　명성 '+c.renown+'</div></div>'+
    '<div class="seasons">'+Year.seasons.map((s,n)=>'<div class="'+(n===q?'now':n<q?'past':'')+'"><b>'+s+' <small>· '+((n+1)*13)+'주</small></b><span>'+dungeons[Year.missions[n]][0]+'</span><i style="width:'+Math.max(0,Math.min(100,(y.week-n*13)/13*100))+'%"></i></div>').join('')+'</div>';
  if(y.signing){
    $('#desk').innerHTML=head+signing(completed);
    listen('[data-deal]',({deal,role})=>{if(Year.sign(school,+deal,role)){tone(720);office()}});
    if(completed)$('#nextYear').onclick=nextIntake;
    if($('#subsidy'))$('#subsidy').onclick=()=>{c.gold=300;c.renown=Math.max(0,c.renown-4);office()};
  }else{
    const next=school.ids.find(id=>!y.people[id].exams[q]?.win);
    const instructions=pending?'원장님의 결정이 필요합니다.':due?ready?'세 학생 모두 통과했습니다.':warning:
      '한 주를 길드 의뢰에 쓸 수 있습니다. 사건이 발생하면 진행을 멈춥니다.';
    const cards=school.ids.map(id=>{
      const s=enrolled(id),p=y.people[id],t=school.training[id],last=p.history.at(-1);
      const w=t.choice,e=p.exams[q],focus=p.schedule[i];
      const hint=due?e?.win?'통과 · 총 피해 '+e.damage:e?'재도전 · '+e.tries+'회 출전':'실전 평가 대기':
        p.injury?'치료 중 · '+p.injury+'주':subjectName(focus);
      return '<article class="pupil panel"><div class="identityRow">'+figure(s,w)+
        '<div><small>'+s.origin+'</small><h2>'+s.name+'</h2><small>'+s.trait+'</small></div></div>'+
        '<div class="statusBar"><div>피로 <b class="'+(p.fatigue>65?'danger':'')+'">'+p.fatigue+'</b></div><div>사기 <b>'+p.mood+'</b></div><div>실습 <b>'+Year.passed(p)+'/4</b></div></div>'+
        '<div class="specialty"><b>'+subjectName(w)+'　'+p.stats[w].toFixed(1)+'</b><span>적성 · '+Year.assessment(s,p,w)+'</span></div>'+
        '<div class="learningLine"><button data-study="'+id+'"></button><div class="newSkills"></div></div>'+
        '<div class="lessonLabel">'+(due?'분기 실습':'이번 주')+'　<strong>'+hint+'</strong></div>'+
        (!due?'<div class="previewWeeks">'+p.schedule.slice(i,i+Math.min(4,12-y.week%13)).map((v,j)=>'<span><small>'+(y.week+j+1)+'주</small>'+subjectName(v)+'</span>').join('')+'</div>':'')+
        '<div class="feedback">'+(last?last.week+'주 · '+subjectName(last.what)+'　'+last.note:'첫 수업 전입니다. 교차 실습에서 다른 무기의 적성을 탐색할 수 있어요.')+'</div>'+
        '<div class="cardActions"><button data-sheet="'+id+'">기록부</button>'+(!due?'<button data-plan="'+id+'">시간표</button>':'')+
        '<button data-field="'+id+'" '+(pending?'disabled':'')+'>'+(due&&!e?.win?'실습 출전':'전투 연습')+'</button></div></article>';
    }).join('');
    $('#desk').innerHTML=head+'<div class="weekHead"><h2>'+icon('train')+(due?'분기 평가 · ':'개인 훈련')+(due?place:'')+'</h2>'+
      (!pending&&!due?'<button id="guild">'+icon('swords')+'길드 의뢰 <small>3건</small></button>':'')+
      '<button id="guide">육성 안내 '+icon('help')+'</button></div><div class="pupils">'+cards+'</div>'+
      '<div class="timePanel panel"><div><small>'+season+' · '+(q*13+13)+'주 차　'+place+'</small><p>'+instructions+'</p></div><div class="actions">'+
      (pending?'<button class="primary" id="chooseEvent">'+Year.pendingEvent(y).title+'</button>':due?
        '<button class="primary" id="examine">'+(ready?q===3?'졸업식으로':'학기 결산':enrolled(next).name+' 출전 준비')+icon('next')+'</button>':
        '<button class="secondary" id="one">1주 진행</button><button class="primary" id="four">최대 '+Math.min(4,12-y.week%13)+'주 진행 '+icon('next')+'</button>')+'</div></div>'+
      '<div class="diary"><div><h2>원장 일지</h2>'+(y.choices.map(d=>'<details><summary>'+d.week+'주　'+d.title+' · '+d.name+'</summary>'+d.result+'</details>').join('')||'<small>안건과 각지에서 온 요청은 결정이 필요할 때 자동으로 열립니다.</small>')+'</div><div><h2>세계 소식</h2>'+worldNews(c)+'</div></div>';
    renderStudyLinks();
    listen('[data-plan]',({plan})=>schedule(+plan));
    listen('[data-field]',({field})=>enter(+field));
    if($('#guild'))$('#guild').onclick=guildBoard;
    $('#guide').onclick=guide;
    if(pending)$('#chooseEvent').onclick=yearEvent;
    else if(due)$('#examine').onclick=()=>{
      if(!ready)return enter(next);
      if(Year.finishQuarter(school)){office();window.scrollTo(0,0)}
    };
    else{
      $('#one').onclick=()=>proceed(1);
      $('#four').onclick=()=>proceed(4);
    }
  }
  listen('[data-sheet]',({sheet})=>studentSheet(+sheet));
  paintFigures();
}
function proceed(n){
  const y=school.year;
  const done=Year.advance(school,n);
  if(!done)return;
  tone(480);office();
  if(y.pending!==null)yearEvent();
}
function yearEvent(){
  const y=school.year,ev=Year.pendingEvent(y),c=school.career;
  const region=c.world.regions[ev.region];
  const labels={gold:'자금',mood:'사기',fatigue:'피로',mana:'마력',strength:'근력',renown:'명성',danger:'위험',trade:'교역',trust:'신뢰'};
  const sender=region?region.name+' · '+region.guild:'교내 안건';
  const letter=ev.followup?'<div class="letter">지난 선택의 결과 · '+ev.origin+'</div>':'';
  popup(y.week+'주 · '+ev.title,'<div class="sender">'+sender+'<span>'+gold(c.gold)+'</span></div>'+letter+'<p>'+ev.story+'</p>'+ev.choices.map((ch,i)=>{
    const short=c.gold+(ch.gold||0)<0;
    return '<button class="decision" data-option-id="'+i+'" '+(short?'disabled':'')+'>'+ch.name+(short?' · 자금 부족':'')+'<small>'+
      Object.keys(labels).filter(k=>ch[k]).map(k=>labels[k]+' '+signNumber(ch[k])).join('　')+'</small></button>';
  }).join(''));
  listen('[data-option-id]',({optionId})=>{
    if(!Year.decide(school,+optionId))return;
    const ch=ev.choices[+optionId];
    office();
    popup(ch.name,'<p>'+ch.result+'</p>'+(region?'<div class="letter">'+region.name+'　위험 '+region.danger+' · 교역 '+region.trade+' · 신뢰 '+region.trust+'</div>':'')+'<button class="primary" id="ack">원장실로</button>');
    $('#ack').onclick=()=>modal.close();
  });
}
function guide(){
  wide('원장의 한 해','<p>한 기수는 52주입니다. 학생별 시간표에서 네 학기 수업을 바꿀 수 있습니다. 같은 기간에 한 학생은 궁술을, 다른 학생은 체력을 기르는 식으로 운영하세요.</p>'+
    '<p>길드 의뢰에서 학생과 베테랑을 짝지어 던전으로 보내세요. 의뢰는 1주 수업을 대신합니다. 실전마다 숙련도와 기술 경험을 얻으며, 전투 사이에 장비를 바꿀 수 있습니다.</p><p>입학할 때 주특기 기본 기술 하나를 갖습니다. 다른 무기는 수업 또는 분기 실습에서 처음 다루면 기본기를 배웁니다. 마력 제어로 연쇄 번개, 신앙 수련으로 결계, 정령 교감으로 소나기를 배울 수 있습니다.</p>'+
    '<p>습득 기술을 눌러 한 가지 집중 목표를 정하세요. 도감에서 필요한 수업을 확인하고 시간표에 배정하면 진도가 빨라집니다. 숙련이 부족하면 진도를 쌓아도 습득을 보류합니다. 분기별 첫 실전에서는 실패해도 경험을 얻습니다. 모의 전투와 재도전에는 학습 보상이 없습니다.</p>'+
    '<p>세계 지도에서 지역의 위험, 교역, 신뢰와 실습·훈련 보정을 볼 수 있습니다. 수업과 실습으로 시간이 지나면 세계도 변합니다. 이전에 수락한 의뢰의 후속 소식이 도착할 수 있습니다.</p>'+
    '<p>무기마다 적성이 달라요. 훈련 1회 또는 교차 실습으로 관찰을 쌓습니다. 2회부터 잠정 평가가 나오고 5회부터 등급을 확인합니다. 실제 분기 실습 첫 출전은 관찰 2회로 기록됩니다.</p>'+
    '<p>피로 40 초과 시 성장 속도가 낮아집니다. 75부터 부상이 발생할 수 있고 치료 기간엔 자동으로 쉽니다. 사기와 집중력이 높으면 훈련 효율이 오릅니다. 숙련 12부터 기본 성장량은 절반입니다.</p>'+
    '<p>13주마다 전원 실습을 통과해야 다음 학기로 넘어갑니다. 무기와 스킬, 동행과 진형을 바꾸며 재도전하세요. 모의 전투는 성적에 들어가지 않습니다.</p>'+
    '<p>졸업 후에는 계약으로 자금을 마련하세요. 왕립 길드에 4명을 보내면 독립합니다. 독립 후에는 교관과 소속 모험가를 영입할 수 있습니다.</p>');
}
function schedule(id){
  const y=school.year,p=y.people[id],from=Year.index(y),s=enrolled(id);
  const draft={schedule:p.schedule.slice()};
  const fields=[...Students.keys,...Object.keys(Year.classes)];
  const types={balanced:'균형',focus:'무기 집중',scout:'적성 탐색',magic:'마력',fitness:'기초 체력'};
  wide(s.name+' · 연간 시간표','<div class="planPreset"><select id="major" aria-label="전공 무기">'+Students.keys.map(w=>'<option value="'+w+'">'+subjectName(w)+'</option>').join('')+'</select>'+
    '<select id="pattern" aria-label="훈련 유형">'+Object.entries(types).map(([k,v])=>'<option value="'+k+'">'+v+'</option>').join('')+'</select>'+
    '<select id="duration" aria-label="기간"><option value="4">4주</option><option value="'+(12-y.week%13)+'">이번 학기</option><option value="48">올해 남은 수업</option></select><button class="secondary" id="fill">일괄 편성</button></div>'+
    '<p>피로 '+p.fatigue+' · 교차 실습은 관찰이 가장 적은 무기 4종을 살펴봅니다. 전공은 시간표에만 적용됩니다. 실전 무기는 출전 전에 정하세요.</p>'+
    (p.learning.target?'<div class="coach"><b>집중 · '+skillById[p.learning.target].name+'</b>　'+Learning.status(p,p.learning.target).hint+'</div>':'')+
    '<div id="calendar"></div><button class="primary" id="savePlan">시간표 저장</button>');
  $('#major').value=school.training[id].choice;
  function calendar(){
    $('#calendar').innerHTML=Year.seasons.map((season,q)=>'<details '+(q===Year.quarter(y)?'open':'')+'><summary>'+season+' 학기　'+(q*13+1)+'~'+(q*13+12)+'주　·　'+dungeons[Year.missions[q]][0]+'</summary><div class="scheduleGrid">'+
      draft.schedule.slice(q*12,q*12+12).map((w,j)=>{
        const i=q*12+j;
        return '<label>'+(i+q+1)+'주<select data-week="'+i+'" '+(i<from?'disabled':'')+'>'+fields.map(v=>'<option value="'+v+'" '+(w===v?'selected':'')+'>'+subjectName(v)+'</option>').join('')+'</select></label>';
      }).join('')+'</div></details>').join('');
    for(const el of document.querySelectorAll('[data-week]'))el.onchange=()=>draft.schedule[+el.dataset.week]=el.value;
  }
  calendar();
  $('#fill').onclick=()=>{Year.setPlan(draft,from,$('#major').value,$('#pattern').value,+$('#duration').value);calendar()};
  $('#savePlan').onclick=()=>{p.schedule=draft.schedule;office()};
}
function attributes(p){
  return '<div class="attrGrid">'+Object.entries(Year.groups).map(([group,keys])=>'<div><b>'+group+'</b>'+keys.map(k=>{
    const delta=p.base?Math.round((p.attrs[k]-p.base[k])*10)/10:0;
    return '<div class="line">'+k+'<strong>'+(delta?'<em>+'+delta+'</em> ':'')+p.attrs[k]+'</strong></div>';
  }).join('')+'</div>').join('')+'</div>';
}
function studentSheet(id){
  const s=enrolled(id),p=school.year.people[id],opts=Year.options(school,id);
  const best=Students.keys.slice().sort((x,y)=>p.stats[y]-p.stats[x])[0];
  const other=Students.keys.filter(w=>w!==best&&p.seen[w]>=2&&['A','S'].includes(s.aptitude[w])).sort((x,y)=>p.seen[y]-p.seen[x])[0];
  const coach=other?subjectName(other)+'에서 '+p.seen[other]+'회 관찰한 결과 성장 가능성이 보입니다. 지금 '+subjectName(best)+'보다 '+Math.round((p.stats[best]-p.stats[other])*10)/10+' 낮아 전향에는 연습이 필요합니다.':
    '현재 '+subjectName(best)+' 숙련도가 가장 높습니다. 교차 실습으로 아직 관찰이 적은 무기를 시험해 보세요.';
  wide(s.name+' · 학생 기록부','<div class="sheetIntro">'+figure(s,school.training[id].choice)+'<div>'+s.origin+' · '+s.trait+
    '<p>재능　'+(school.year.week>=8?p.talent+' 계열 성장 우수':'관찰 중 · 8주 후 평가')+'　/　피로 '+p.fatigue+'　사기 '+p.mood+'　'+(p.injury?'부상 '+p.injury+'주':'건강')+'</p>'+
    '<small>마력 수련 '+p.mana+' / 8　·　'+subjectName(p.path)+'　·　마법 대기 −'+opts.magic*4+'%</small></div></div>'+
    skillsLearned(p.learning.known,p.learning.learned)+attributes(p)+'<details><summary>능력치가 전투에 미치는 영향</summary><p>근력과 정밀은 무기 피해량에, 민첩은 이동에 영향을 줍니다. 기동이 높으면 진흙에서도 더 빠르게 움직이고, 균형이 높으면 덜 밀려납니다.</p>'+
    '<p>지구력은 체력을 늘리고 방어는 피해를 줄입니다. 의지는 체력 35% 미만에서 추가로 피해를 줄이고 회복력은 5초마다 체력을 회복시킵니다.</p>'+
    '<p>판단은 첫 공격, 정밀과 집중은 네 번째마다 기본 공격을 강화합니다. 협동이 높으면 근처 동행자의 공격력이 오릅니다.</p>'+
    '<p>마력량은 주문 피해, 제어는 마법 보호막, 감응은 상태 효과 지속 시간, 신앙은 회복 주문의 효과를 높입니다.</p></details>'+
    '<p>마력량과 제어는 마법의 재사용을 앞당깁니다. 정령 교감은 감응과 공격력에, 신앙 수련은 신앙과 체력에 힘을 싣습니다. 마지막으로 선택한 경로가 적용됩니다.</p>'+
    '<h2>무기별 숙련도와 교관 평가</h2><div class="grades">'+Students.keys.map(w=>'<div>'+weaponIcon(w)+'<span>'+subjectName(w)+' <b>'+p.stats[w].toFixed(1)+'</b><small>'+Year.assessment(s,p,w)+' · 관찰 '+p.seen[w]+'회</small></span></div>').join('')+'</div>'+
    '<p>2회부터 추정하고 5회에 확인합니다. 숙련 12부터 성장 속도가 완만해집니다.</p>'+
    '<div class="coach"><b>교관 소견</b>　'+coach+'</div>'+trend(p,s)+history(p));
}
function skillsLearned(ids,dates){
  if(!ids?.length)return '';
  return '<details open><summary>습득한 기술 · '+ids.length+'종</summary><div class="acquired">'+
    ids.map(id=>'<span>'+skillIcon(id)+skillById[id].name+(dates?'<small>'+(dates[id]?dates[id]+'주':'입학')+'</small>':'')+'</span>').join('')+'</div></details>';
}
function trend(p,s){
  const points=p.history.filter(h=>h.stats);
  if(!points.length)return '';
  const ranked=Students.keys.filter(k=>p.stats[k]>s.stats[k]).sort((a,b)=>(p.stats[b]-s.stats[b])-(p.stats[a]-s.stats[a])).slice(0,3);
  if(!ranked.length)return '';
  const rows=[{week:0,stats:s.stats},...points];
  const colors=['#8debd2','#ffd283','#b19aff'];
  const cap=Math.max(20,Math.ceil(Math.max(...ranked.map(k=>p.stats[k]))/5)*5);
  return '<details open><summary>숙련 성장 · 증가량 상위 3종</summary><div class="trend">'+ranked.map((k,i)=>'<span style="color:'+colors[i]+'">'+subjectName(k)+' '+s.stats[k]+' → '+p.stats[k]+'</span>').join('')+'</div>'+
    '<svg class="chart" viewBox="0 0 520 95" role="img" aria-label="주차별 숙련 변화">'+
    [0,1,2,3,4].map(i=>'<path d="M20 '+(6+i*20)+'h480" stroke="#38435c"/><text x="0" y="'+(10+i*20)+'" fill="#bdc9db" font-size="10">'+Math.round(cap*(4-i)/4)+'</text>').join('')+
    ranked.map((k,i)=>'<polyline points="'+rows.map(r=>(20+r.week*480/Math.max(12,points.at(-1).week))+','+(86-r.stats[k]*80/cap)).join(' ')+'" fill="none" stroke="'+colors[i]+'" stroke-width="2.5"/>').join('')+'</svg><small>입학부터 '+points.at(-1).week+'주 차까지</small></details>';
}
function history(p){
  const exams=p.exams.map((e,i)=>'<div class="recordRow"><b>'+Year.seasons[i]+' · '+subjectName(e.weapon)+'</b><span>'+(skillById[e.skill]?.name||'기본 공격')+'　'+e.damage+' 피해</span><small>'+e.tries+'회 · '+(e.win?'통과':'재도전')+(e.assist?' · 지도':'')+'</small></div>').join('');
  return exams+'<details open><summary>수업과 실전 기록 · '+p.history.length+'건</summary>'+p.history.slice().reverse().map(h=>
    '<div class="recordRow"><b>'+h.week+'주　'+subjectName(h.what)+'</b><span>'+h.note+(h.learned?.length?'<br>습득 · '+buildName(h.learned):'')+'</span><small>'+(h.fatigue===undefined?'':'피로 '+h.fatigue+' · 사기 '+h.mood)+'</small></div>').join('')+'</details>';
}
function signing(completed){
  const {career:c,year:y}=school;
  const free=c.supply>=Year.target;
  return '<div class="weekHead"><h2>'+icon('flag')+(completed?'제'+c.cohort+'기 수료':'졸업생 진로 결정')+'</h2></div><p class="terms">'+
    (free?'독립을 달성했습니다. 외부 이적료를 받거나 졸업생을 교관과 동행자로 남길 수 있습니다.':
    '왕립 길드는 실습과 숙련을 합산한 상위 두 명에게 우선권을 행사합니다. 나머지 한 명의 우선권은 포기합니다. 왕립 길드와 계약할 때마다 남은 의무가 줄어듭니다.')+
    '</p><div class="pupils">'+school.ids.map(id=>{
      const s=enrolled(id),p=y.people[id],w=p.exams.at(-1).weapon,choices=Year.offers(school,id);
      return '<article class="pupil panel"><div class="identityRow">'+figure(s,w)+'<div><small>종합 '+Year.merit(p)+'점</small><h2>'+s.name+'</h2>'+subjectName(w)+' '+p.stats[w]+'</div></div>'+
        '<button class="secondary" data-sheet="'+id+'">졸업 기록</button>'+
        (p.signed?'<p class="terms">✓ '+Year.paths[p.signed]+' 확정</p>':'<p class="terms">'+(free?'자유 협상':choices.royal?'왕립 길드 우선 지명':'왕립 길드 지명 포기')+'</p>'+
         Object.entries(choices).map(([role,fee])=>'<button class="offer" data-deal="'+id+'" data-role="'+role+'">'+Year.paths[role]+'<small>'+
           (fee?(role==='royal'?'1년 계약':'이적')+'　+'+gold(fee):role==='hero'?'실습 동행':'전공 수업 +18%')+'</small></button>').join(''))+'</article>';
    }).join('')+'</div>'+
    (completed?'<div class="timePanel panel"><p>'+(free?'독립 운영 중 · 자체 예산 300 G로 다음 기수를 모집합니다.':'다음 기수에 왕립 길드 지원금 300 G가 지급됩니다.')+'</p>'+
      (free&&c.gold<300?'<button class="secondary" id="subsidy">지역 후원으로 300 G 확보 · 명성 −4</button>':'<button class="primary" id="nextYear">제'+(c.cohort+1)+'기 모집 '+icon('next')+'</button>')+'</div>':'')+
    (completed&&free?'<div class="ending"><b>독립 헌장 · 초대 원장의 기록</b><p>왕립 길드가 인력 공급 의무의 종료를 선언했습니다. 지금까지 졸업생 '+c.alumni.length+'명, 공적 '+c.alumni.reduce((n,a)=>n+a.honors.length,0)+'건을 남겼습니다. 다음 해에도 학교를 운영할 수 있습니다.</p></div>':'');
}
function nextIntake(){
  continuing=true;rollApplicants();selected=[];page=0;draftName=school.name;
  $('#sort').value='default';$('#intakeNo').textContent='제'+(school.career.cohort+1)+'기 입학 전형';
  show('recruit');renderCandidates();
}
function worldNews(c){
  const latest=c.world.news.slice(0,4).map(n=>'<div class="newsLine"><b>'+n.cohort+'기 '+n.week+'주 · '+c.world.regions[n.region].name+'</b>'+n.text+'</div>').join('');
  return latest||c.log.slice(0,5).map(w=>'<details><summary>'+w.date+'분기　'+w.text+'</summary>'+(w.news.join(' / ')||'새로운 공적 없음')+'</details>').join('')||'<small>세계 지도에서 네 지역의 정세를 확인하세요. 매주 소식이 갱신됩니다.</small>';
}
function ledger(){
  const c=school.career;
  wide('졸업생 명부 · '+c.alumni.length+'명','<p>'+standing(c)+'　·　이적 후에도 분기마다 활동을 기록합니다.</p>'+
    '<div class="ledgerList">'+c.alumni.slice().reverse().map(a=>'<button data-alum="'+a.uid+'">'+figure(a.person)+'<span>'+a.person.name+' · '+a.cohort+'기<small>'+Year.paths[a.role]+'　'+subjectName(a.weapon)+' '+a.stats[a.weapon]+'</small></span><b>공적 '+a.honors.length+'</b></button>').join('')+'</div>'+
    '<h2>세계 소식</h2>'+worldNews(c));
  listen('[data-alum]',({alum})=>alumnus(alum));
}
function alumnus(uid){
  const c=school.career,a=c.alumni.find(x=>x.uid===uid);
  const open=c.supply>=Year.target&&['free','hero','teacher'].includes(a.role);
  wide(a.person.name+' · 제'+a.cohort+'기','<button class="secondary" id="backList">명부로</button><div class="sheetIntro">'+figure(a.person,a.weapon)+'<div><b>'+Year.paths[a.role]+
    (a.until?' · 남은 계약 '+(a.until-c.date)+'분기':'')+'</b><p>입학 '+subjectName(a.person.best)+' → 현재 '+subjectName(a.weapon)+' '+a.stats[a.weapon]+'</p><small>'+a.honors.join(' · ')+'</small></div></div>'+
    (open?['teacher','hero'].filter(k=>a.role!==k).map(k=>'<button class="secondary" data-hire="'+k+'">'+Year.paths[k]+' 영입</button>').join(''):'')+
    skillsLearned(a.skills)+attributes(a)+'<h2>활동 이력</h2><p>'+a.log.join('<br>')+'</p>'+history(a));
  $('#backList').onclick=ledger;
  listen('[data-hire]',({hire})=>{if(Year.hire(c,uid,hire)){office();alumnus(uid)}});
}
function manage(){
  const c=school.career;
  wide('학교 운영 · '+gold(c.gold),'<p>'+standing(c)+' · 명성 '+c.renown+'</p><p>왕립 길드에 졸업생 4명을 파견하면 우선권 의무가 끝나고 지원금도 종료됩니다. 독립 후에는 300 G를 확보해 다음 기수를 모집하세요.</p>'+
    Object.entries({gym:['연무장','무기 성장 +6%'],ward:['의무실','매주 피로 완화 · 휴식 회복 +4'],library:['마법 도서관','마력 수련 +0.1']}).map(([key,[name,effect]])=>{
      const level=c.buildings[key],fee=60+level*60;
      return '<button class="decision" data-build="'+key+'" '+(level>=3||c.gold<fee?'disabled':'')+'>'+name+' '+level+'단계　'+(level===3?'최대':gold(fee))+'<small>단계마다 '+effect+'</small></button>';
    }).join('')+'<p>교관 '+Year.staff(c,'teacher').length+'명 · 소속 모험가 '+Year.staff(c,'hero').length+'명</p><p>교관은 전공이 같은 학생의 숙련 성장을 돕습니다. 소속 모험가는 실습에 동행하고 독자적인 의뢰에 성공하면 24 G를 보냅니다.</p>');
  listen('[data-build]',({build})=>{
    const fee=60+c.buildings[build]*60;
    if(c.gold<fee||c.buildings[build]>=3)return;
    c.gold-=fee;c.buildings[build]++;office();manage();
  });
}
$('#ledger').onclick=ledger;
$('#manage').onclick=manage;

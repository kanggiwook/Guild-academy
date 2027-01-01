// A class is saved only after admission. Going back during selection keeps the old class intact.
const academyKey='guild-academy.class.1', prefKey='guild-academy.settings.1';
const readData=key=>{try{return JSON.parse(localStorage.getItem(key))}catch{return null}};
function storeData(key,data){
  try{localStorage.setItem(key,JSON.stringify(data))}
  catch{$('#storageWarning').hidden=false}
}
const settings={volume:40,sound:false,speed:1,damage:true,effects:true};
const prior=readData(prefKey);
if(prior){
  for(const key of ['sound','damage','effects'])if(typeof prior[key]==='boolean')settings[key]=prior[key];
  if(Number.isFinite(prior.volume))settings.volume=Math.min(100,Math.max(0,prior.volume));
  if([1,2,4].includes(prior.speed))settings.speed=prior.speed;
}
function syncSound(){
  audible=settings.sound;
  $('#sound').innerHTML=icon(audible?'sound':'mute');
  $('#sound').ariaLabel=audible?'소리 끄기':'소리 켜기';
}
syncSound();
function options(){
  const toggle=(key,text)=>'<label class="pref">'+text+'<input type="checkbox" data-option="'+key+'" '+(settings[key]?'checked':'')+'></label>';
  popup('환경 설정',toggle('sound','효과음')+
    '<label class="pref">음량 <output>'+settings.volume+'%</output><input type="range" aria-label="음량" value="'+settings.volume+'" min="0" max="100"></label>'+
    '<label class="pref">기본 전투 배속<select aria-label="기본 전투 배속">'+[1,2,4].map(v=>'<option '+(settings.speed===v?'selected':'')+' value="'+v+'">'+v+'배속</option>').join('')+'</select></label>'+
    toggle('damage','피해 및 회복 수치')+toggle('effects','전투 스킬 이펙트')+
    '<button class="primary" id="done">완료</button>'+
    (!$('#campus').hidden?'<button id="menuReturn" class="secondary">메인 화면으로</button>':''));
  $('#content').oninput=e=>{
    const el=e.target;
    if(el.type==='range'){
      settings.volume=Number(el.value);
      $('#content output').textContent=settings.volume+'%';
    }else if(el.type==='select-one') settings.speed=Number(el.value);
    else if(el.dataset.option)settings[el.dataset.option]=el.checked;
    syncSound();
    if(el.dataset.option==='sound'||el.type==='range')tone(535);
    storeData(prefKey,settings);
  };
  $('#done').onclick=()=>modal.close();
  if($('#menuReturn'))$('#menuReturn').onclick=()=>{modal.close();title()};
}
modal.addEventListener('close',()=>{$('#content').oninput=null});
document.querySelectorAll('.settingsButton').forEach(b=>b.onclick=options);
const crest=$('.brand svg').outerHTML;
$('.crest').innerHTML=$('.seal').innerHTML=crest;
$('.fireflies').innerHTML=Array.from({length:34},(_,i)=>
  '<i style="left:'+i*71%100+'%;top:'+(30+i*29%75)+'%;animation-delay:-'+(i*.71)+'s"></i>').join('');
// The draft is separate from the enrolled class. Close the intake to discard it.
let applicants, seed;
function rollApplicants(){
  seed=crypto.getRandomValues(new Uint32Array(1))[0];
  applicants=Students.generate(seed);
}
function enrolled(id){return Students.upgrade((school.roster??Students.all)[id])}
function show(id){
  for(const screen of ['titleScreen','arrival','recruit','campus','office'])$('#'+screen).hidden=screen!==id;
  document.body.dataset.screen=id==='titleScreen'?'title':id;
  window.scrollTo(0,0);
}
function schoolName(name){
  document.querySelectorAll('.schoolName').forEach(el=>el.textContent=name+' 아카데미');
}
function validClass(c){
  if(c?.roster!==undefined&&(!Array.isArray(c.roster)||c.roster.length!==72||
    !c.roster.every((s,i)=>Students.valid(s)&&s.id===i)))return false;
  return c&&typeof c.name==='string'&&Array.isArray(c.ids)&&Students.eligible(c.ids,c.roster)
    &&c.ids.includes(c.active)&&c.ids.every(id=>{
      const t=c.training?.[id];
      return t&&Array.isArray(t.plan)&&t.plan.length<=4&&t.plan.every(k=>Students.keys.includes(k))
        &&Students.keys.includes(t.choice)&&Object.hasOwn(orders,t.tactic)&&['normal','hard'].includes(t.difficulty)
        &&Object.keys(defaults).every(group=>t.equipped?.[group]===null||skillById[t.equipped?.[group]]?.group===group)
        &&Number.isSafeInteger(t.attempts)&&Number.isSafeInteger(t.wins)&&t.attempts>=t.wins&&t.wins>=0;
    });
}
let school=readData(academyKey);
if(school?.training)for(const t of Object.values(school.training))if(t?.equipped)t.equipped={...defaults,...t.equipped};
if(!validClass(school))school=null;
if(school&&!school.year)Year.begin(school);
else if(school)Year.restore(school);
let continuing=false;
for(const w of Students.keys.slice(3))$('#sort').add(new Option(weapons[w][0]+' 높은 순',w));
let selected=[], page=0, draftName='', replayOnly=false;
function title(){
  rollApplicants();
  paused=true;
  $('#continue').hidden=!school;
  $('#start').lastChild.textContent=school?'새 게임 시작':'게임 시작';
  show('titleScreen');
}
document.querySelectorAll('.backTitle').forEach(b=>b.onclick=title);
$('#continue').onclick=office;
$('#start').onclick=()=>{
  continuing=false;$('#intakeNo').textContent='제1기 입학 전형';selected=[];page=0;$('#academyName').value='여명';$('#sort').value='default';
  show('arrival');
};
$('#toLetter').onclick=()=>continuing?office():show('arrival');
$('#academyName').onkeydown=e=>{if(e.key==='Enter'&&!e.isComposing)$('#found').click()};
$('#found').onclick=()=>{
  draftName=$('#academyName').value.trim().slice(0,12)||'여명';
  schoolName(draftName);
  show('recruit');renderCandidates();
};
function reroll(){
  rollApplicants();
  selected=[];$('#sort').value='default';
  turnPage(0);
}
$('#reroll').onclick=()=>{
  if(!selected.length)return reroll();
  popup('새 지원자를 받을까요?','<p>고른 학생을 포함해 현재 지원자 72명이 모두 바뀝니다. 입학이 확정된 기수의 저장은 유지됩니다.</p><button class="primary" id="confirmRoll">새로 모집</button>');
  $('#confirmRoll').onclick=()=>{modal.close();reroll()};
};
const budget=()=>300-selected.reduce((total,id)=>total+applicants[id].cost,0);
function candidateCard(s){
  const active=selected.includes(s.id);
  const measure=Students.keys.map(k=>'<span>'+weapons[k][2]+'<em>'+s.stats[k]+'</em></span>').join('');
  const tone=['#644039','#254c59','#363764','#5c385b','#344d39','#754232'][s.id%6];
  return '<div class="candidateWrap"><button class="candidate"  aria-pressed="'+active+'" data-id="'+s.id+'">'+
    '<div class="studentArt" style="--tone:'+tone+'">'+figure(s,s.best)+'</div>'+
    '<mark>'+s.cost+' G</mark><b class="identity">'+s.name+'</b><small>'+s.origin+'</small><small class="temperament">'+s.trait+'</small>'+
    '<div class="measure">'+measure+'</div></button><button class="scout" data-scout="'+s.id+'">능력치 상세</button></div>';
}
function choose(id){
  if(selected.includes(id))selected=selected.filter(i=>i!==id);
  else if(selected.length>=3){$('#advice').textContent='세 명을 모두 골랐어요. 명단에서 한 명을 빼고 선택하세요.';return}
  else if(applicants[id].cost>budget()){$('#advice').textContent='지원금이 부족합니다. 다른 학생을 선택하거나 명단을 조정하세요.';return}
  else selected.push(id);
  renderCandidates();tone(420+selected.length*80);
}
function renderCandidates(){
  const sort=$('#sort').value;
  const rows=applicants.slice();
  if(sort==='cost')rows.sort((a,b)=>a.cost-b.cost);
  else if(sort!=='default')rows.sort((a,b)=>b.stats[sort]-a.stats[sort]);
  $('#candidates').innerHTML=rows.slice(page*8,page*8+8).map(candidateCard).join('');
  $('#headcount').textContent=selected.length+' / 3명';
  $('#funds').innerHTML='<div class="fundInfo">남은 지원금<b>'+budget()+' G</b></div>';
  $('#chosen').innerHTML=Array.from({length:3},(_,i)=>{
    const s=applicants[selected[i]];
    if(!s)return '<div class="selection empty">+　학생 선택</div>';
    return '<button class="selection" data-id="'+s.id+'" aria-label="'+s.name+' 제외">'+figure(s)+'<span>'+s.name+'<small>'+s.cost+' G</small></span>'+icon('close')+'</button>';
  }).join('');
  $('#advice').textContent=selected.length===3?'입학을 확정하면 세 학생의 1년 계획을 세웁니다.':
    budget()<Math.min(...rows.filter(s=>!selected.includes(s.id)).map(s=>s.cost))?'남은 금액으로는 선발이 어려워요. 명단을 조정하세요.':'숫자는 현재 숙련도입니다. 적성과 재능은 입학 후 수업에서 관찰하세요.';
  $('#admit').disabled=!Students.eligible(selected,applicants);
  document.querySelectorAll('[data-id]').forEach(b=>b.onclick=()=>choose(Number(b.dataset.id)));
  listen('[data-scout]',({scout})=>{
    const s=applicants[+scout];
    const p=Year.profile(s);
    wide(s.name+' · 입학 평가','<div class="sheetIntro">'+figure(s,s.best)+'<div><b>'+s.origin+' · '+s.cost+' G</b><p>'+s.trait+'</p><small>입학 전공　'+subjectName(s.best)+'</small></div></div>'+
      attributes(p)+'<p>기초 능력은 20점 만점입니다. 적성과 재능은 수업과 실습에서 확인합니다.</p>'+
      '<div class="grades">'+Students.keys.map(k=>'<div>'+weaponIcon(k)+subjectName(k)+' <b>'+s.stats[k]+'</b></div>').join('')+'</div>'+
      '<button class="primary" id="pickStudent">'+(selected.includes(s.id)?'명단에서 제외':'입학 명단에 추가')+'</button>');
    $('#pickStudent').onclick=()=>{modal.close();choose(s.id)};
  });
  paintFigures();
  const pages=Math.ceil(rows.length/8);
  $('#pageNo').textContent=(page+1)+' / '+pages;
  $('#prevPage').disabled=page===0;$('#nextPage').disabled=page===pages-1;
}
function turnPage(n){
  page=n;renderCandidates();
  if(innerWidth<700)window.scrollTo(0,0);
}
$('#prevPage').onclick=()=>turnPage(page-1);
$('#nextPage').onclick=()=>turnPage(page+1);
$('#sort').onchange=()=>turnPage(0);
function admit(){
  if(!Students.eligible(selected,applicants))return;
  const training={};
  for(const id of selected)training[id]={
    choice:applicants[id].best,plan:[],tactic:'guard',difficulty:'normal',equipped:{...defaults},attempts:0,wins:0
  };
  const career=continuing?school.career:null;
  if(career){
    career.cohort++;
    career.gold+=budget()-300+(career.supply<Year.target?300:0);
  }
  school={name:draftName,roster:applicants,seed,ids:selected.slice(),training,active:selected[0],key:Date.now()};
  Year.begin(school,career);continuing=false;office();tone(640);
}
$('#admit').onclick=()=>{
  if(!school||continuing){admit();return}
  popup('새 기수를 시작할까요?','<p>지금 입학을 확정하면 이전 아카데미의 자동 저장을 교체합니다. 실습 기록은 유지됩니다.</p><button class="primary" id="replaceSchool">새 게임 확정</button>');
  $('#replaceSchool').onclick=()=>{modal.close();admit()};
};
function restoreEquipment(saved){
  for(const group of Object.keys(defaults))equipped[group]=saved[group];
}
function enter(id){
  if(school.year.signing)return office();
  replayOnly=false;playOptions=null;
  schoolName(school.name);
  school.active=id;
  student=enrolled(id);
  const t=school.training[id];
  plan=t.plan.slice();choice=t.choice;tactic=t.tactic;difficulty=t.difficulty;
  restoreEquipment(t.equipped);
  show('campus');prepare();
}
function syncStudent(){
  $('#reset').ariaLabel=replayOnly?'실습 준비로 돌아가기':'장비와 전술 초기화';
  $('#reset').title=$('#reset').ariaLabel;
  names.leon=student.name;
  $('.avatar').innerHTML=figure(student);
  $('#studentName').textContent=student.name;
  $('#origin').textContent=student.origin;
  $('#trait').textContent=student.trait||'';
  $('.picture canvas').ariaLabel=student.name+' 수로 호위 실습';
  if(!replayOnly){
    Object.assign(school.training[student.id],{choice,tactic,difficulty,plan:plan.slice(),equipped:{...equipped}});
    storeData(academyKey,school);
  }
  renderClass();
}
function renderClass(){
  $('.classBar b').textContent='제'+school.career.cohort+'기 · '+(school.year.week+1)+'주 차';
  $('#classList').innerHTML=school.ids.map(id=>{
    const t=school.training[id];
    return '<button data-student="'+id+'" aria-pressed="'+(!replayOnly&&id===student.id)+'">'+figure(enrolled(id))+'<span>'+enrolled(id).name+
      '<small>'+(Year.passed(school.year.people[id])+' / 4 통과')+'</small></span></button>';
  }).join('');
  paintFigures();
  document.querySelectorAll('[data-student]').forEach(b=>b.onclick=()=>{
    if(battle&&!ended&&!replayOnly){
      popup('훈련생 전환','<p>진행 중인 실습을 중단할까요? 훈련과 스킬 선택은 유지됩니다.</p><button id="switch" class="primary">전환하기</button>');
      $('#switch').onclick=()=>{modal.close();enter(Number(b.dataset.student))};
    }else enter(Number(b.dataset.student));
  });
}
function markAttempt(success){
  const t=school.training[student.id];
  t.attempts++;if(success)t.wins++;
  const p=school.year.people[student.id];
  const previous=p.learning.known.length;
  Year.record(school,student.id,success,resultData(battle).damage,battle.casts.map(c=>c.skill));
  storeData(academyKey,school);renderClass();
  return p.learning.known.slice(previous);
}
$('#progress').onclick=()=>studentSheet(school.active);
title();
requestAnimationFrame(loop);

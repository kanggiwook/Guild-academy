'use strict';
const $ = selector => document.querySelector(selector);
let student=Students.all[0];
const paths = {
  gear:'M9 3l.7-2h4.6l.7 2 3 1.8 2-.4 2 4-1.5 1.6v4L22 16l-2 4-2-.6-3 1.6-.7 2H9.7L9 21l-3-1.6-2 .6-2-4 1.5-2v-4L2 8.4l2-4 2 .4z M16 12a4 4 0 1 1-8 0 4 4 0 1 1 8 0',
  spark:'M10 3l2.5 7 6.5 2.5-6.5 2.5L10 22l-2.5-7L1 12.5 7.5 10zM19 2v6m-3-3h6m-3 12v4m-2-2h4',
  map:'M12 22S4 14 4 9a8 8 0 1 1 16 0c0 5-8 13-8 13ZM15 9a3 3 0 1 1-6 0 3 3 0 1 1 6 0',
  target:'M21 12a9 9 0 1 1-9-9M17 12a5 5 0 1 1-5-5M12 12l9-9m-4 0v4h4',
  book:'M12 6Q7 3 2 5v15q5-2 10 1 5-3 10-1V5q-5-2-10 1v15',
  shield:'M12 2 3 6v5q0 7 9 11 9-4 9-11V6L12 2v20',
  flag:'M5 22V3q4-2 8 0t8 0v11q-4 2-8 0t-8 0',
  swords:'M3 3l5 1 11 13-2 2L4 8 3 3m11 17 6-6m-2 4 4 4M14 8l3-4 4-1-1 5-4 3M9 14l-4 5m-1-5 6 6m-7 1 3-3',
  next:'m6 6 6 6-6 6m7-12 6 6-6 6',
  undo:'m9 5-6 6 6 6M3 11h12q6 0 6 8',
  reset:'M3 4v6h6M3 10a9 9 0 1 1 2 8',
  mute:'M3 9h4l5-5v16l-5-5H3zm13 1 5 5m0-5-5 5',
  sound:'M3 9h4l5-5v16l-5-5H3zm13 0q3 3 0 6m3-10q6 7 0 14',
  help:'M22 12a10 10 0 1 1-20 0 10 10 0 1 1 20 0M9 9a3 3 0 1 1 5 2q-2 1-2 3m0 3v.1',
  close:'M6 6l12 12M18 6 6 18',
  train:'M5 6h14M5 12h14M5 18h14M2 6h.1M2 12h.1M2 18h.1',
  play:'M7 4v16l13-8z', pause:'M8 5v14M16 5v14'
};
const icon = key => '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="'+paths[key]+'"/></svg>';
document.querySelectorAll('[data-icon]').forEach(el=>el.insertAdjacentHTML('afterbegin',icon(el.dataset.icon)));
const weapons = { sword:['검술','C','검'], spear:['창술','S','창'], bow:['궁술','A','활'], dagger:['단검술','','단검'],axe:['도끼술','','도끼'],hammer:['망치술','','망치'],shield:['방패술','','방패'],staff:['지팡이술','','지팡이'] };
const maneuvers={
  adaptive:['상황 판단','무기와 적의 거리에 맞춰 자리를 바꿉니다.'],
  flank:['측면 돌파','적 정면을 피해 옆으로 파고듭니다.'],
  kite:['거리 유지','쫓아오는 적과 간격을 벌리며 공격합니다.'],
  hold:['진형 유지','우회보다 가까운 방어 위치를 우선합니다.']
};
const timeLimit=()=>playOptions?.wide?60:24;
const orders = {guard:'후위 엄호',front:'전열 집중'};
const orderLabel=(key,trip=playOptions?.expedition)=>key==='guard'&&trip?'동료 엄호':orders[key];
const skillById = Object.fromEntries(Engine.skills.map(s => [s.id, s]));
const defaults = {sword:'cleave', spear:'sweep', bow:'rain', dagger:'knifeRush',axe:'chop',hammer:'slam',shield:'bash',staff:'staffJab', magic:'chain'};
const equipped = {...defaults};
let playOptions=null,deployment,layout;
let difficulty='normal', legacyReplay=false;
let fightSkills=[],combatSnapshot;
function loadout(){
  if(replayOnly)return [equipped[choice],equipped.magic];
  const p=school.year.people[student.id];
  return [choice,'magic'].map(g=>Learning.equip(p,g,equipped[g]));
}
const buildName=ids=>ids.filter(Boolean).map(id=>skillById[id].name).join(' + ')||'기본 공격';
const levelName=d=>d==='hard'?'어려움':'일반';
const validPair=r=>Array.isArray(r.loadout)&&r.loadout.length===2&&
  (r.loadout[0]===null||skillById[r.loadout[0]]?.group===r.weapon)&&(r.loadout[1]===null||skillById[r.loadout[1]]?.group==='magic');
const savedKey='guild-academy.records.1';
let plan=[], choice='sword', tactic='guard', stats, battle, tick=0, speed=1, paused=false, ended=false;
const recordStudent=r=>r.profile??Students.all[r.student??0];
const validProfile=r=>r.profile!==undefined?
  Students.valid(r.profile)&&r.profile.id===r.student:
  r.student==null||(Number.isInteger(r.student)&&!!Students.all[r.student]);
let records=[], audio, audible=false;
try {
  const data=JSON.parse(localStorage.getItem(savedKey));
  if (Array.isArray(data)) records=data.filter(r=>r&&validProfile(r)&&Object.hasOwn(weapons,r.weapon)&&Object.hasOwn(orders,r.tactic)&&Array.isArray(r.plan)&&(r.plan.length===4||r.snapshot)&&r.plan.every(w=>Object.hasOwn(weapons,w))&&(!r.loadout||validPair(r)));
} catch {}
function tone(hz, duration=.12) {
  if(!audible||!settings.volume||typeof AudioContext==='undefined') return;
  audio??=new AudioContext();
  if(audio.state==='suspended')audio.resume();
  const wave=audio.createOscillator(), gain=audio.createGain();
  wave.frequency.value=hz;
  gain.gain.setValueAtTime(.0016*settings.volume,audio.currentTime);
  gain.gain.exponentialRampToValueAtTime(.001,audio.currentTime+duration);
  wave.connect(gain).connect(audio.destination);
  wave.start(); wave.stop(audio.currentTime+duration);
}
$('#sound').onclick=()=>{
  settings.sound=!settings.sound;
  syncSound();storeData(prefKey,settings);tone(560);
};
const modal=$('dialog');
function popup(title,html){
  modal.classList.remove('wide');
  modal.classList.toggle('gallery',title==='지원자 미리 보기');
  modal.classList.toggle('skills',title==='스킬 도감');
  $('#modalTitle').textContent=title;
  $('#content').innerHTML=html;
  modal.showModal();
}
$('#close').onclick=()=>modal.close();
$('#help').onclick=()=>popup('실습 안내',
  '<p>전장은 기본 시야의 가로·세로 네 배입니다. 미니맵에서 흰 테두리는 시야, 금색은 학생, 초록은 동료, 빨강은 적입니다. 미니맵을 누르거나 전장을 드래그해서 살펴보세요. WASD로 이동하고 F나 화면의 교전 버튼으로 자동 추적을 재개합니다.</p>'+
  '<p>분기마다 호위 시험을 치르고 수업 주간에는 길드 의뢰에 나갈 수 있습니다. 던전에서는 베테랑과 함께 학생이 살아서 적을 전멸시키세요. 사선이 막히면 엄폐물을 우회합니다. 원장실에서 개인 훈련을 편성합니다.</p><p>배운 무기 기술과 마법을 하나씩 장착하세요. 미습득 스킬을 도감에서 골라 집중 목표로 지정할 수 있습니다. 첫 실전 출전은 성공 여부와 관계없이 학습에 반영됩니다. 기술은 조건을 만족하면 자동으로 발동합니다. 전술과 출발 위치, 어려움을 바꾸며 실험하세요.</p><p>수로에서는 약초사를, 다음 세 실습에서는 약초사와 학생을 모두 살려야 합니다. 새 전투의 제한 시간은 60초입니다. 실패하면 장착 스킬과 무기를 바꿔 다시 도전할 수 있습니다.</p>');
function resultData(b){
  const f=b.frames.at(-1);
  return {win:b.success, hp:f.find(u=>u.id==='herb')?.hp??f[0].hp, time:(b.frames.length-1)/10,
    damage:b.events.filter(e=>e.from==='leon').reduce((n,e)=>n+e.damage,0)};
}
$('#book').onclick=()=>{
  popup('실습 기록', records.length ? '<small>최근 12회 · 훈련과 전술을 불러와 비교해 보세요.</small>'+records.map((r,i)=>{
    const data=resultData(Engine.simulate(r.snapshot||Students.train(recordStudent(r),r.plan),r.weapon,r.tactic,r.loadout,r.difficulty,r.options));
    const build=r.loadout?levelName(r.difficulty)+' · '+buildName(r.loadout):'v0.1 · 스킬 도입 전';
    return '<div class="entry"><small>'+recordStudent(r).name+' · '+build+'</small><div class="line"><b>'+(data.win?'성공':'실패')+' · '+weapons[r.weapon][2]+' / '+orderLabel(r.tactic,r.options?.expedition||null)+'</b><button class="secondary" data-load="'+i+'">기록 재생</button></div><small>'+(r.snapshot?r.when+'주 · '+(r.options.expedition?.room||dungeons[r.options.mission][0]):r.plan.map(w=>weapons[w][2]).join(' → '))+'　·　'+data.time+'초　·　'+(r.options?.expedition?'학생':'약초사')+' HP '+data.hp+'</small></div>';
  }).join(''):'<p>완료한 실습이 없습니다. 전투 연습이나 분기 실습에 도전하세요.</p>');
  document.querySelectorAll('[data-load]').forEach(el=>el.onclick=()=>{
    const r=records[el.dataset.load];
    replayOnly=true;playOptions=r.options||{};
    student=recordStudent(r);
    plan=r.plan.slice();choice=r.weapon;tactic=r.tactic;
    difficulty=r.difficulty==='hard'?'hard':'normal';
    restoreEquipment(defaults);
    if(r.loadout) [equipped[choice],equipped.magic]=r.loadout;
    modal.close();prepare();
    stats=r.snapshot||Students.train(student,plan);startBattle(!r.loadout);
  });
};
function reset(){
  if(replayOnly)return enter(school.active);
  school.training[student.id].maneuver='adaptive';
  plan=[];choice=student.best;tactic='guard';difficulty='normal';Object.assign(equipped,defaults);prepare();
}
$('#reset').onclick=()=>{
  if(replayOnly)return reset();
  popup('장비와 전술을 초기화할까요?', '<p>훈련 성과와 실습 기록은 유지됩니다.</p><button id="confirm" class="primary">초기화</button>');
  $('#confirm').onclick=()=>{modal.close();reset()};
};
$('#home').onclick=()=>office();
document.querySelectorAll('[data-tactic]').forEach(el=>el.onclick=()=>{
  tactic=el.dataset.tactic; tone(420); prepare();
});
function prepare(){
  if(!replayOnly){
    const p=school.year.people[student.id];
    for(const g of Object.keys(defaults))equipped[g]=Learning.equip(p,g,equipped[g]);
  }
  syncStudent();
  const y=school.year;
  stats=replayOnly?Students.train(student,plan):y.people[student.id].stats;
  if(!replayOnly)playOptions=y.trip?Expedition.options(school):Year.options(school,student.id);
  const trip=playOptions.expedition;
  const preview=Engine.simulate(stats,choice,tactic,loadout(),difficulty,playOptions);
  deployment=preview.frames[0];layout=preview.arena;
  FieldCamera.reset(layout);
  const canvas=$('.picture canvas');
  canvas.width=layout?1200:960;canvas.height=layout?800:540;
  ctx.setTransform(2,0,0,2,0,0);ctx.imageSmoothingEnabled=false;
  $('.picture').classList.toggle('arena',!!layout);
  $('#terrainKey').hidden=!layout;
  for(const key of ['#classList','#reset','#book'])$(key).hidden=!!y.trip;
  $('#home').disabled=false;
  $('.mission span').innerHTML=icon('target')+(trip?'토벌 목표':'실습 목표');
  $('#home').innerHTML=icon('undo')+(y.trip?'탐험 경로':'원장실');
  const [place,threat]=dungeons[playOptions.mission||'canal'];
  $('#fightType').textContent=trip?trip.boss?'우두머리':'길드 의뢰':'호위 실습';
  $('.heading h1').textContent=trip?.room||place;
  canvas.ariaLabel=student.name+' · '+(trip?.place||place);
  $('.mission div').textContent=(trip?'학생 생존':playOptions.mission&&playOptions.mission!=='canal'?'학생과 약초사 생존':'약초사 생존')+' · '+timeLimit()+'초 내 전멸';
  names.vet=playOptions.escort?.name||'베테랑';
  ['고블린 전사','투석병','습격병'].forEach((v,i)=>{
    names['g'+(i+1)]=trip?(trip.boss&&!i?'★ ':'')+Contracts.monsters[trip.monsters[i]].name:v;
  });
  $('#progress').disabled=replayOnly;
  battle=null;tick=0;ended=false;lastIndex=-1;legacyReplay=false;
  $('#training').hidden=$('#settings').hidden=false;
  $('#report').hidden=$('#playback').hidden=true;
  $('#spellNotice').hidden=true;
  $('#difficulty').disabled=!!trip;
  $('#difficulty').classList.toggle('hard',difficulty==='hard');
  $('#difficulty').textContent=trip?ranks[trip.rank]:levelName(difficulty);
  $('[data-tactic=guard] b').textContent=trip?'동료 엄호':'후위 엄호';
  $('#priority').textContent=tactic==='guard'?'약초사를 노리는 습격병부터 제압합니다.':'베테랑과 함께 고블린 전사부터 공격합니다.';
  if(trip)$('#priority').textContent=tactic==='guard'?'동행자를 노리는 적의 진로를 막습니다.':names.g1+' 쪽에 공격을 집중합니다.';
  renderSlots();
  $('#clock').innerHTML='<i></i> 출전 대기';
  document.querySelectorAll('[data-tactic]').forEach(el=>el.setAttribute('aria-pressed',el.dataset.tactic===tactic));
  $('#week').textContent=replayOnly?'기록':(y.week+1)+' / 52주';
  $('#label').innerHTML=icon('swords')+'출전 무기';
  $('#pips').innerHTML=Year.seasons.map((_,i)=>'<i class="'+(i<=Year.quarter(y)?'done':'')+'"></i>').join('');
  if(replayOnly)return;
  const p=y.people[student.id],t=school.training[student.id];
  $('#weaponList').innerHTML=Students.keys.map(w=>
    '<button class="choice '+w+'" data-weapon="'+w+'" aria-pressed="'+(w===choice)+'">'+weaponIcon(w)+'<div class="skill"><div class="line"><b>'+weapons[w][2]+'</b><strong>'+stats[w].toFixed(1)+'</strong></div><small>'+Year.assessment(student,p,w)+'</small></div></button>').join('');
  document.querySelectorAll('.choice').forEach(el=>el.onclick=()=>{
    choice=el.dataset.weapon;tone(330);prepare();$('.choice.'+choice).focus({preventScroll:true});
  });
  const mentors=Year.staff(school.career,'hero');
  $('#formation').innerHTML='<label>출발 위치<select id="stance"><option value="standard">중앙</option><option value="front">전위</option><option value="rear">후위</option></select></label><label>동행<select id="escort"><option value="">베테랑</option>'+mentors.map(a=>'<option value="'+a.uid+'">'+a.person.name+' · '+a.cohort+'기</option>').join('')+'</select></label>';
  if(trip){
    $('#escort').innerHTML='<option>'+names.vet+'</option>';
    $('#escort').disabled=true;
  }
  const attempted=p.exams[Year.quarter(y)];
  if(attempted&&!attempted.win){
    $('#formation').insertAdjacentHTML('beforeend','<label class="assist"><input id="assist" type="checkbox" '+(t.assist?'checked':'')+'>보충 지도 '+Math.min(4,attempted.tries)+'단계 · 적 약화, 일반 보상에서 8 G 차감</label>');
    $('#assist').onchange=e=>{t.assist=e.target.checked;prepare()};
  }
  $('.maneuver').hidden=$('#doctrine').hidden=!playOptions.wide;
  $('#maneuver').value=playOptions.maneuver;
  $('#doctrine').textContent=maneuvers[playOptions.maneuver][1];
  $('#maneuver').onchange=e=>{t.maneuver=e.target.value;prepare()};
  $('#stance').value=t.stance;
  if(!trip)$('#escort').value=mentors.some(a=>a.uid===t.escort)?t.escort:'';
  for(const k of ['stance','escort'])$('#'+k).onchange=e=>{t[k]=e.target.value;prepare()};
  $('#hint').textContent=threat+' · 체력 보정 '+(playOptions.hp>0?'+':'')+playOptions.hp+' · 공격 +'+playOptions.power+' · 마법 대기 −'+playOptions.magic*4+'%';
  if(trip){
    const formation={east:'동쪽에서 접근',west:'서쪽에서 접근',north:'북쪽에서 접근',south:'남쪽에서 접근',ambush:'양쪽에서 매복'};
    $('#hint').textContent=trip.place+' · 적이 '+formation[layout.formation]+' · '+names.vet+' 체력 '+deployment[1].hp+'/'+deployment[1].maxHp;
  }
  if(!trip&&playOptions.regionNote)$('#hint').textContent+=' · '+playOptions.regionNote;
  if(playOptions.assist)$('#hint').textContent+=' · 보충 지도 '+playOptions.assist+'단계';
  const m=preview.metrics;
  if(m)$('#hint').insertAdjacentHTML('beforeend','<div class="combatStats"><b>체력 '+deployment[0].hp+'/'+m.maxHp+'</b><span>공격 '+m.damage+'</span><span>주기 '+m.interval+'초</span><span>사거리 '+m.range+'</span><span>이동 '+m.speed+'/초</span></div>');
  $('#undo').ariaLabel=trip?'탐험 경로':'원장실';$('#undo').onclick=office;
  $('#next').innerHTML=(trip?'던전 전투 시작':Year.exam(y)&&!p.exams[Year.quarter(y)]?.win?'분기 실습 시작':'모의 전투')+icon('play');
}
$('#next').onclick=()=>{tone(523);startBattle(false)};
function startBattle(legacy){
  legacyReplay=legacy;
  const pair=fightSkills=legacy?[]:loadout();
  if(!replayOnly&&playOptions.expedition){
    difficulty='normal';
    school.year.trip.engaged=true;
    school.year.trip.wide=playOptions.wide;
    $('#home').disabled=true;
    saveSchool();
  }
  combatSnapshot={...stats};
  battle=Engine.simulate(stats,choice,tactic,pair,difficulty,playOptions);
  FieldCamera.follow('auto');
  tick=0;speed=settings.speed;paused=false;ended=false;
  $('#training').hidden=$('#settings').hidden=true;
  $('#report').hidden=$('#playback').hidden=false;
  $('#difficulty').disabled=true;
  if(legacy)$('#difficulty').textContent='v0.1';
  $('#castList').innerHTML=pair.filter(Boolean).map(id=>'<button class="cast" data-cast="'+id+'" disabled>'+skillIcon(id)+skillById[id].name+'<strong>대기</strong></button>').join('');
  if(!pair.some(Boolean))$('#castList').innerHTML='<small>기본 공격으로 전투 중</small>';
  $('#seek').max=battle.frames.length-1;
  $('#speed').textContent='×'+speed;
  const trip=playOptions.expedition;
  const tips=trip?'<div class="threats">'+[...new Set(trip.monsters)].map(key=>{
    const m=Contracts.monsters[key];
    return '<div><b>'+m.name+'</b> '+m.tip+'</div>';
  }).join('')+'</div>':'';
  $('#report').innerHTML='<h2>'+weapons[choice][2]+' · '+orderLabel(tactic)+'</h2><div id="health"></div>'+tips+'<div class="desc">'+timeLimit()+'초 안에 모든 적을 쓰러뜨리세요.</div>';
  if(playOptions.wide)$('#report h2').insertAdjacentHTML('afterend','<div id="intent"><small>'+maneuvers[playOptions.maneuver||'adaptive'][0]+'</small><b></b></div>');
  playback();
  $('.picture').scrollIntoView({block:'nearest'});
}
function playback(){
  $('#pause').innerHTML=icon(paused?'play':'pause');
  $('#pause').ariaLabel=paused?'재생':'일시정지';
}
$('#pause').onclick=()=>{
  if(tick>=battle.frames.length-1)tick=0;
  paused=!paused;playback();
};
$('#speed').onclick=()=>{$('#speed').textContent='×'+(speed=speed===4?1:speed*2)};
$('#seek').oninput=e=>{tick=Number(e.target.value);paused=true;playback()};
$('#skip').onclick=()=>{tick=battle.frames.length-1;finish()};
function finish(){
  paused=true;playback();
  if(ended)return;
  ended=true;
  $('#home').disabled=false;
  const trip=playOptions.expedition;
  let discovery=[],gain=0;
  if(!replayOnly){
    if(trip){
      const t=school.year.trip;
      const settled=Expedition.resolve(school,t.room,battle);
      if(!settled)return;
      discovery=settled.learned;gain=settled.gain;
      saveSchool();
    }else discovery=markAttempt(battle.success);
    records.unshift({snapshot:combatSnapshot,options:playOptions,when:school.year.week+1,school:school.key,student:student.id,profile:student.look?student:undefined,plan:plan.slice(),weapon:choice,tactic,loadout:fightSkills.slice(),difficulty});
    records=records.slice(0,12);
    storeData(savedKey,records);
  }
  const d=resultData(battle);
  tone(d.win?784:190,.4);
  const breakdown=legacyReplay?'<small>v0.1 · 스킬 도입 전 기록</small>':fightSkills.filter(Boolean).map(id=>{
    const count=battle.casts.filter(c=>c.skill===id).length;
    return '<button data-highlight="'+id+'" '+(!count?'disabled':'')+'>'+skillIcon(id)+'<span>'+skillById[id].name+'<br><small>'+(count?'▶ '+count+'회 발동':'발동 없음')+'</small></span></button>';
  }).join('');
  const ally=battle.frames[0].find(u=>u.id===(trip?'leon':'herb'));
  $('#report').innerHTML='<h2>'+icon('flag')+(trip?d.win?'방 돌파':'탐험 실패':d.win?'호위 성공':'호위 실패')+'</h2><p class="desc">'+battle.summary+'</p><div class="castsSummary">'+breakdown+'</div>'+
    '<div><div class="line">출전 조건<strong>'+weapons[choice][2]+' · '+orderLabel(tactic)+'</strong></div><div class="line">'+student.name+'의 총 피해량<strong>'+d.damage+'</strong></div><div class="line">'+(trip?'학생':'약초사')+' 체력<strong>'+d.hp+' / '+ally.maxHp+'</strong></div><div class="line">전투 시간<strong>'+d.time+'초</strong></div></div>'+
    '<div class="actions"><button class="secondary" id="replay">다시 보기</button><button class="secondary" id="change">스킬·전술 변경</button></div><button class="primary" id="new">새 훈련 시작</button>';
  const m=battle.metrics;
  if(m)$('#report .desc').insertAdjacentHTML('afterend','<div class="combatStats"><span>이동 '+m.distance+'</span><span>진흙 '+m.mudTicks/10+'초</span><span>사선 차단 '+m.blockedTicks/10+'초</span><span>엄폐 방어 '+m.coverBlocked+'</span>'+(gain?'<b>'+subjectName(choice)+' +'+gain+'</b>':'')+'</div>');
  if(playOptions.wide&&m)$('#report .combatStats').insertAdjacentHTML('beforeend',
    '<b>'+maneuvers[playOptions.maneuver||'adaptive'][0]+' · 기동 거리 '+m.tacticalDistance+'</b><span>측면 '+m.flanks+'회</span><span>거리 확보 '+m.retreats+'회</span><span>차단 '+m.intercepts+'회</span><span>재배치 '+m.repositions+'회</span>');
  if(!d.win&&!replayOnly&&!trip){
    const end=battle.frames.at(-1);
    const hint=!d.hp?'약초사가 쓰러졌습니다. 후위 엄호와 전위 출발을 함께 시험해 보세요.':!end[0].hp?'학생이 쓰러졌습니다. 방패나 후위 배치로 버텨 보세요.':'시간을 초과했습니다. 주특기 무기와 전열 집중을 시험해 보세요.';
    $('#report .desc').textContent=hint;
  }
  const assessment=school.year.people[student.id]?.exams[Year.quarter(school.year)];
  if(!replayOnly&&d.win&&assessment?.reward&&assessment.tries===playOptions.tries+1){
    $('#report h2').insertAdjacentHTML('beforeend','<small>+'+assessment.reward+' G</small>');
  }
  if(discovery.length){
    $('#report .desc').insertAdjacentHTML('afterend','<div class="breakthrough">실전 습득　'+buildName(discovery)+'</div>');
  }else if(!replayOnly&&Year.exam(school.year)&&!d.win){
    $('#report .desc').textContent+=' 출전 준비에서 보충 지도를 켤 수 있습니다.';
  }
  document.querySelectorAll('[data-highlight]').forEach(btn=>{
    let n=0;
    const moments=battle.casts.filter(c=>c.skill===btn.dataset.highlight);
    btn.onclick=()=>{
      tick=Math.max(0,moments[n++ % moments.length].tick-8);
      paused=false;speed=1;$('#speed').textContent='×1';playback();
      $('.picture').scrollIntoView({block:'nearest'});
    };
  });
  $('#new').textContent='원장실로';$('#new').onclick=office;$('#change').onclick=prepare;
  if(replayOnly){
    $('#new').textContent='실습 준비로 돌아가기';$('#new').onclick=reset;
    $('#change').hidden=true;
  }else if(trip){
    $('#new').textContent=school.year.trip.status==='active'?'다음 방 선택':'원정 결과';
    $('#change').hidden=true;
  }else if(d.win&&Year.exam(school.year)){
    const nextId=school.ids.find(i=>!school.year.people[i].exams[Year.quarter(school.year)]?.win);
    $('#new').textContent=nextId===undefined?'분기 결산으로':enrolled(nextId).name+' 실습으로';
    $('#new').onclick=()=>nextId===undefined?office():enter(nextId);
  }
  $('#replay').onclick=()=>{FieldCamera.follow('auto');tick=0;paused=false;playback();$('.picture').scrollIntoView({block:'nearest'})};
}

// The new arenas and archived 480 × 270 battles use their own logical bounds.
const ctx=$('canvas').getContext('2d');
ctx.scale(2,2);
ctx.imageSmoothingEnabled=false;
const sprites={};
for(const id of ['canal','actors','students','armory']){
  const img=new Image();
  img.src='assets/'+id+'.png';
  sprites[id]=img;
}
const readyFrame=Engine.simulate(Engine.initial(),'sword','guard').frames[0];
const names={leon:'레온',vet:'베테랑',herb:'약초사',g1:'고블린 전사',g2:'투석병',g3:'습격병'};
function rect(x,y,w,h,color){
  ctx.fillStyle=color;
  ctx.fillRect(Math.round(x),Math.round(y),w,h);
}
function label(text,x,y,color,size=9){
  ctx.save();ctx.scale(.5,.5);
  ctx.font='bold '+2*size+'px sans-serif';ctx.textAlign='center';
  ctx.lineWidth=4;ctx.lineJoin='round';ctx.strokeStyle='#121122';
  ctx.strokeText(text,2*x,2*y);ctx.fillStyle=color;ctx.fillText(text,2*x,2*y);ctx.restore();
}
const actorRows=['sword','spear','bow','vet','herb','g1','g2','g3'];
function actor(c,u,weapon,dir,pose,flash,time=0){
  const row=actorRows.indexOf(u.id==='leon'?weapon:u.id);
  c.save();
  c.translate(Math.round(u.x),Math.round(u.y));
  c.fillStyle='#060c18a6';
  c.beginPath();c.ellipse(0,-1,15,4,0,0,Math.PI*2);c.fill();
  c.scale(dir,1);
  if(flash)c.filter='brightness(1.9)';
  const hero=u.id==='leon';
  if(hero){
    c.scale(.5,.5);
    StudentArt.draw(c,student,weapon,pose,settings.effects);
  }else if(u.id.startsWith('g')&&playOptions?.expedition&&c===ctx){
    const trip=playOptions.expedition;
    ArenaArt.monster(c,trip.monsters[Number(u.id.slice(1))-1],pose,time,trip.boss&&u.id==='g1');
  }else if(u.id==='vet'&&playOptions?.escort){
    c.scale(.5,.5);StudentArt.draw(c,playOptions.escort,playOptions.escortWeapon||'spear',pose,settings.effects);
  }else c.drawImage(sprites.actors,pose*80,row*48,80,48,-40,-48,80,48);
  c.restore();
}
function field(time,view){
  const mission=playOptions?.mission||'canal';
  if(layout)return ArenaArt.draw(ctx,layout,mission,time,view);
  ctx.drawImage(sprites.canal,0,0);
  if(mission!=='canal'){seasonField(ctx,mission,time);return}
  // Falling water, drifting fireflies, embers.
  for(let i=0;i<50;i++){
    const x=(i*97+time*.006)%480, y=236-(i*31+time*.009)%202;
    rect(x,y,1,1,'#ffe08ab5');
    const basin=i%3, left=[134,225,336][basin];
    const dropX=left+(i*17)%(basin===1?30:11);
    rect(dropX,48+(i*37+time*.059)%24,1,2+(i%4),'#afffecb0');
  }
  for(const [x,y] of [[90,59],[181,59],[299,59],[390,59],[193,36],[287,36]]){
    for(let i=0;i<3;i++){
      const h=(i*7+x+time*.024)%23;
      rect(x+3*Math.sin(i+h*.24),y-h,1,2,h>14?'#ff92408c':'#ffef7a');
    }
  }
  for(let i=0;i<12;i++)rect(153+(time*.022+i*79)%145,250+i%18,6,1,'#92efd644');
}
function scene(time,frame,idx){
  const view=FieldCamera.position(frame,battle,tick);
  ctx.save();
  if(view){ctx.scale(view.scale,view.scale);ctx.translate(-view.x,-view.y)}
  field(time,view);
  const events=battle?.events.filter(e=>e.tick>tick-7&&e.tick<tick+6)||[];
  const attack=battle&&Attack.active(choice,tick,events,battle.casts,skillById);
  // Offset the origin to keep the entire fight on the stone path.
  if(!layout)ctx.translate(0,-24);
  const get=id=>frame.find(v=>v.id===id);
  const prev=battle?.frames[Math.max(idx-1,0)]||frame;
  const units=frame.filter(u=>u.hp).sort((a,b)=>a.y-b.y);
  for(const u of units){
    const {x,y,id}=u;
    const hero=id==='leon',foe=id.startsWith('g');
    const atk=hero?attack?.event:events.find(e=>e.from===id&&!e.skill&&!e.heal&&Math.abs(e.tick-tick)<2);
    const hit=events.findLast(e=>e.to===id&&e.damage>0&&tick>=e.tick&&tick-e.tick<1.8);
    const old=prev.find(v=>v.id===id);
    const walking=Math.abs(x-old.x)+Math.abs(y-old.y)>.2;
    const tracked=u.target&&get(u.target);
    const aim=tracked?.hp&&Math.hypot(tracked.x-x,tracked.y-y)<240?tracked:null;
    const nearest=units.filter(v=>v.id.startsWith('g')!==foe).sort((a,b)=>Math.hypot(a.x-x,a.y-y)-Math.hypot(b.x-x,b.y-y))[0];
    const facing=nearest?Math.sign(nearest.x-x):0;
    const dir=atk&&atk.from!==atk.to?(get(atk.to).x<x?-1:1):aim&&Math.abs(aim.x-x)>8?Math.sign(aim.x-x):Math.abs(x-old.x)>.4?Math.sign(x-old.x):facing||(foe?-1:1);
    const pose=hero&&attack?attack.pose:atk?(tick<atk.tick?6:7):walking?2+Math.floor(time/102)%4:Math.floor((time+id.charCodeAt(0)*60)/310)%2;
    const recoil=hit?Attack.recoil((tick-hit.tick)*100)*Math.sign(x-get(hit.from).x):0;
    ctx.save();
    ctx.translate(Math.round(4*recoil),-Math.round(Math.abs(recoil)));
    actor(ctx,u,choice,dir,pose,hit&&tick-hit.tick<.85,time);
    ctx.restore();
    const color=foe?'#ff635e':hero?'#ffda68':'#5ce3b0';
    const width=hero?36:30;
    rect(x-width/2-1,y+2,width+2,5,'#101022');
    rect(x-width/2,y+3,width*u.hp/u.maxHp,2.5,color);
    if(u.shield) rect(x-width/2,y+1,Math.min(width,u.shield),2,'#72cfff');
    if(u.status)label(u.status,x,y-(playOptions?.expedition?.boss&&id==='g1'?69:45),'#a8f7ff',8);
    if(!battle||hero) label(names[id],x,y+17,hero?'#ffe099':'#fff');
    if(hero){
      const ty=y-55+Math.round(Math.sin(time/210)*2);
      for(let j=0;j<5;j++)rect(x-5+j,ty+j,10-2*j,1,j<2?'#fff7c9':'#ffcc4a');
    }
  }
  for(const cast of settings.effects&&battle?battle.casts:[]){
    const age=(tick-cast.tick)/10;
    if(age<-.28||age>.8)continue;
    const targetIds=new Set([cast.to]);
    for(const e of battle.events){
      if(e.tick===cast.tick&&e.skill===cast.skill)targetIds.add(e.to);
    }
    const skill=skillById[cast.skill];
    let targets=[...targetIds].map(get);
    const support=['haste','aegis','mend','riposte','banner'].includes(skill.fx);
    if(support){
      targets=targets.filter(u=>!u.id.startsWith('g'));
      if(!targets.length)targets=[get(cast.from)];
      if(cast.skill==='haste')targets=units.filter(u=>!u.id.startsWith('g'));
    }
    Effects.draw(ctx,skill,get(cast.from),support?targets[0]:get(cast.to),age,targets);
  }
  for(const e of events){
    if(e.skill||e.heal||e.tick-tick>3)continue;
    const a=get(e.from),b=get(e.to),p=tick-e.tick;
    const color=e.from.startsWith('g')?'#ff8359':'#ffdf80';
    const trip=playOptions?.expedition;
    const shot=(trip?e.from==='vet'?trip.veteran!=='guard':['bat','shaman'].includes(trip.monsters[Number(e.from[1])-1]):e.from==='g2')||(e.from==='leon'&&choice==='bow');
    ctx.save();
    ctx.translate(a.x,a.y-19);
    ctx.rotate(Math.atan2(b.y-a.y,b.x-a.x));
    const distance=Math.hypot(a.x-b.x,a.y-b.y);
    if(shot && p<0){
      const archer=e.from==='leon';
      const travel=archer?Attack.flight('bow')/100:3;
      if(p>=-travel){
        const start=archer?Math.min(distance*.7,32):0;
        const x=start+(distance-start)*(p+travel)/travel;
        rect(x-13,0,13,1,color);
        rect(x-3,-1,4,3,'#fff8c8');
      }
    }else if(!shot && p>=-1.3 && p<2){
      const sweep=e.from==='g1'||e.from==='g3'||(e.from==='leon'&&choice==='sword');
      const r=Math.max(5,distance*.9);
      if(sweep){
        const endAngle=.6*(p+.7);
        for(const [radius,width,c] of [[r-4,6,color+'66'],[r,3,color],[r+2,1,'#fff6db']]){
          ctx.strokeStyle=c;ctx.lineWidth=width;
          ctx.beginPath();ctx.arc(0,0,radius,endAngle-1.2,endAngle);ctx.stroke();
        }
      }else{
        rect(13,-2,distance-13,4,color+'88');
        rect(18,-1,distance-13,2,'#fff6c7');
      }
    }
    ctx.restore();
    if(p<0)continue;
    if(p<2.2){
      for(let j=0;j<9;j++){
        const rad=5+p*7;
        rect(b.x+Math.cos(j*2.1)*rad,b.y-19+Math.sin(j*2.1)*rad,3,2,'#fff8d3');
      }
    }
  }
  const stack={};
  for(const e of events){
    const p=tick-e.tick;
    if(!settings.damage||p<0||(!e.damage&&!e.heal))continue;
    const u=get(e.to);
    const n=stack[e.to]||0;
    stack[e.to]=n+1;
    const color=e.heal?'#78ffac':e.from.startsWith('g')?'#ff816f':e.skill?'#ffe86b':'#fff';
    label(e.heal?'+'+e.heal:'−'+e.damage,u.x+(n%2?10:-5),u.y-35-p*2-11*n,color,e.skill?12:10);
  }
  ctx.restore();
  if(view)FieldCamera.overlay(ctx,frame,battle,tick);
}
let last=performance.now(),lastIndex=-1;
function loop(now){
  const dt=Math.min(100,now-last);
  last=now;
  if(modal.open){
    if(modal.classList.contains('gallery'))drawGallery(now);
    else drawDemo(now);
  }
  else if(!$('#campus').hidden){
    if(battle&&!paused) tick=Math.min(battle.frames.length-1,tick+dt*speed/100);
    const idx=Math.floor(tick);
    // Interpolate movement only. Health and combat events stay on the fixed simulation tick.
    const next=battle?.frames[idx+1];
    const frame=next?battle.frames[idx].map((u,i)=>({...u,
      x:u.x+(next[i].x-u.x)*(tick-idx),y:u.y+(next[i].y-u.y)*(tick-idx)
    })):battle?.frames[idx]||deployment||readyFrame;
    if(battle&&lastIndex!==idx){
      updateCasts(idx);
      $('#clock').textContent=(idx/10).toFixed(1)+' / '+timeLimit()+'초';
      const intent=$('#intent b');
      if(intent){
        const u=frame[0],target=u.target?names[u.target]:'';
        intent.textContent=u.intent+(target?'　›　'+target:'');
      }
      $('#seek').value=idx;
      const ev=battle.events.findLast(e=>e.tick<=idx);
      const hits=ev?battle.events.filter(e=>e.tick===ev.tick).map(e=>e.text.replaceAll('레온',student.name)).join('　·　'):'';
      $('#event').textContent=ev?(ev.tick/10).toFixed(1)+'초　'+hits:'전투가 시작되었습니다.';
      if(ev&&ev.tick>lastIndex&&!paused)tone(ev.from==='leon'?300:120,.06);
      if(!ended)$('#health').innerHTML=frame.map(u=>'<div class="line">'+names[u.id]+' <small>'+(u.status||u.intent||'')+'</small><strong>'+(u.shield?'◈ '+u.shield+'　':'')+u.hp+' / '+u.maxHp+'</strong><progress class="'+(u.id[0]==='g'?'enemy':'')+'" max="'+u.maxHp+'" value="'+u.hp+'"></progress></div>').join('');
      if(idx===battle.frames.length-1)finish();
    }
    lastIndex=battle?idx:-1;
    scene(battle?tick*100:now,frame,idx);
  }
  requestAnimationFrame(loop);
}

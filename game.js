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
const weapons = { sword:['검술','C','검'], spear:['창술','S','창'], bow:['궁술','A','활'] };
const orders = {guard:'후위 엄호',front:'전열 집중'};
const skillById = Object.fromEntries(Engine.skills.map(s => [s.id, s]));
const defaults = {sword:'cleave', spear:'sweep', bow:'rain', magic:'chain'};
const equipped = {...defaults};
let difficulty='normal', legacyReplay=false;
const loadout=()=>[equipped[choice],equipped.magic];
const levelName=d=>d==='hard'?'어려움':'일반';
const validPair=r=>Array.isArray(r.loadout)&&r.loadout.length===2&&
  skillById[r.loadout[0]]?.group===r.weapon&&skillById[r.loadout[1]]?.group==='magic';
const savedKey='guild-academy.records.1';
let plan=[], choice='sword', tactic='guard', stats, battle, tick=0, speed=1, paused=false, ended=false;
const recordStudent=r=>r.profile??Students.all[r.student??0];
const validProfile=r=>r.profile!==undefined?
  Students.valid(r.profile)&&r.profile.id===r.student:
  r.student==null||(Number.isInteger(r.student)&&!!Students.all[r.student]);
let records=[], audio, audible=false;
try {
  const data=JSON.parse(localStorage.getItem(savedKey));
  if (Array.isArray(data)) records=data.filter(r=>r&&validProfile(r)&&Object.hasOwn(weapons,r.weapon)&&Object.hasOwn(orders,r.tactic)&&Array.isArray(r.plan)&&r.plan.length===4&&r.plan.every(w=>Object.hasOwn(weapons,w))&&(!r.loadout||validPair(r)));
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
  modal.classList.toggle('gallery',title==='지원자 미리 보기');
  modal.classList.toggle('skills',title==='스킬 도감');
  $('#modalTitle').textContent=title;
  $('#content').innerHTML=html;
  modal.showModal();
}
$('#close').onclick=()=>modal.close();
$('#help').onclick=()=>popup('플레이 방법',
  '<p><b>1. 학생을 4주간 훈련하세요.</b><br>매주 한 무기를 고릅니다. 적성이 높을수록 빠르게 배우며 숙련도 12부터 기본 성장량이 절반이 됩니다. 학생의 기질에 맞게 훈련하면 추가로 성장합니다.</p>'+
  '<p><b>2. 출전 무기와 전술을 정하세요.</b><br>훈련한 무기와 다른 무기를 써도 됩니다. 검은 빠른 근접전, 창은 중거리 견제, 활은 원거리 공격에 유리합니다.</p>'+
  '<p><b>3. 장착 스킬을 누르세요.</b><br>무기 기술과 공통 마법을 하나씩 선택하세요. 조건이 맞으면 자동 발동하며 재사용 대기시간이 있습니다. 목표 옆 난이도 버튼으로 더 강한 적을 만날 수 있습니다.</p><p><b>4. 약초사를 지키세요.</b><br>노란 표식이 선택한 학생입니다. 전투는 자동으로 진행됩니다. 시간을 되감거나 배속을 바꿔 보세요. 같은 조건이면 결과도 같습니다.</p>');
function resultData(b){
  const f=b.frames.at(-1);
  return {win:b.success, hp:f.find(u=>u.id==='herb').hp, time:(b.frames.length-1)/10,
    damage:b.events.filter(e=>e.from==='leon').reduce((n,e)=>n+e.damage,0)};
}
$('#book').onclick=()=>{
  popup('실습 기록', records.length ? '<small>최근 12회 · 훈련과 전술을 불러와 비교해 보세요.</small>'+records.map((r,i)=>{
    const data=resultData(Engine.simulate(Students.train(recordStudent(r),r.plan),r.weapon,r.tactic,r.loadout,r.difficulty));
    const canLoad=r.loadout&&r.school===school.key&&school.ids.includes(r.student);
    const build=r.loadout?levelName(r.difficulty)+' · '+r.loadout.map(id=>skillById[id].name).join(' + '):'v0.1 · 스킬 도입 전';
    return '<div class="entry"><small>'+recordStudent(r).name+' · '+build+'</small><div class="line"><b>'+(data.win?'성공':'실패')+' · '+weapons[r.weapon][2]+' / '+orders[r.tactic]+'</b><button class="secondary" data-load="'+i+'">'+(canLoad?'불러오기':'기록 재생')+'</button></div><small>'+r.plan.map(w=>weapons[w][2]).join(' → ')+'　·　'+data.time+'초　·　약초사 HP '+data.hp+'</small></div>';
  }).join(''):'<p>완료한 실습이 없습니다. 4주 훈련 후 수로 실습에 도전하세요.</p>');
  document.querySelectorAll('[data-load]').forEach(el=>el.onclick=()=>{
    const r=records[el.dataset.load];
    replayOnly=!(r.loadout&&r.school===school.key&&school.ids.includes(r.student));
    student=replayOnly?recordStudent(r):enrolled(r.student);
    if(!replayOnly)school.active=student.id;
    plan=r.plan.slice();choice=r.weapon;tactic=r.tactic;
    difficulty=r.difficulty==='hard'?'hard':'normal';
    restoreEquipment(replayOnly?defaults:school.training[student.id].equipped);
    if(r.loadout) [equipped[choice],equipped.magic]=r.loadout;
    modal.close();prepare();
    if(replayOnly)startBattle(!r.loadout);
  });
};
function reset(){
  if(replayOnly)return enter(school.active);
  plan=[];choice=student.best;tactic='guard';difficulty='normal';Object.assign(equipped,defaults);prepare();
}
$('#reset').onclick=()=>{
  if(replayOnly)return reset();
  popup('훈련을 처음부터 시작할까요?', '<p>현재 훈련과 진행 중인 전투를 초기화합니다. 완료한 실습 기록은 유지됩니다.</p><button id="confirm" class="primary">처음부터 시작</button>');
  $('#confirm').onclick=()=>{modal.close();reset()};
};
$('#home').onclick=()=>document.querySelector(battle?'.picture':'#training').scrollIntoView({block:'nearest',behavior:'smooth'});
document.querySelectorAll('[data-tactic]').forEach(el=>el.onclick=()=>{
  tactic=el.dataset.tactic; tone(420); prepare();
});
function prepare(){
  syncStudent();
  stats=Students.train(student,plan);
  battle=null;tick=0;ended=false;lastIndex=-1;legacyReplay=false;
  $('#training').hidden=$('#settings').hidden=false;
  $('#report').hidden=$('#playback').hidden=true;
  $('#spellNotice').hidden=true;
  $('#difficulty').disabled=false;
  $('#difficulty').classList.toggle('hard',difficulty==='hard');
  $('#difficulty').textContent=levelName(difficulty);
  $('#priority').textContent=tactic==='guard'?'약초사를 노리는 습격병부터 제압합니다.':'베테랑과 함께 고블린 전사부터 공격합니다.';
  renderSlots();
  $('#clock').innerHTML='<i></i> 실습 대기';
  document.querySelectorAll('[data-tactic]').forEach(el=>el.setAttribute('aria-pressed',el.dataset.tactic===tactic));
  const ready=plan.length===4;
  $('#week').textContent=ready?'4주 완료':(plan.length+1)+' / 4주차';
  $('#label').innerHTML=icon(ready?'swords':'train')+(ready?'출전 무기 선택':'주간 훈련');
  $('#pips').innerHTML=[0,1,2,3].map(i=>'<i class="'+(plan[i]?'done':i===plan.length?'now':'')+'"></i>').join('');
  $('#weaponList').innerHTML=Object.entries(weapons).map(([w,[label,rank]])=>{
    rank=student.aptitude[w];
    const gain=ready?0:(Students.train(student,[...plan,w])[w]-stats[w]).toFixed(1);
    return '<button class="choice '+w+'" data-weapon="'+w+'" aria-pressed="'+(w===choice)+'"><img src="assets/'+w+'.svg" alt=""><div class="skill"><div class="line"><b>'+label+'</b><span class="rank">적성 '+rank+'</span><strong>'+stats[w].toFixed(1)+'</strong>'+(ready?'':'<em>+'+gain+'</em>')+'</div><div class="bar"><div style="width:'+stats[w]*5+'%"></div></div></div></button>';
  }).join('');
  document.querySelectorAll('.choice').forEach(el=>el.onclick=()=>{
    choice=el.dataset.weapon;tone(330);prepare();$('.choice.'+choice).focus({preventScroll:true});
  });
  const hints={
    sword:'가까운 적을 빠르게 공격합니다.',
    spear:'긴 사거리로 아군 뒤에서 적을 찌릅니다.',
    bow:'먼 거리에서 먼저 공격할 수 있습니다.'
  };
  $('#hint').textContent=ready?'훈련 순서　'+plan.map(w=>weapons[w][2]).join(' → ')+'　·　출전할 무기와 전술을 확인하세요.':hints[choice]+(stats[choice]>=12?' 숙련 12부터 기본 성장량이 절반으로 줄어요.':' 적성이 높을수록 빠르게 배워요.');
  $('#undo').disabled=!plan.length;
  $('#next').innerHTML=(ready?'실습 시작':'1주 훈련 진행')+icon(ready?'play':'next');
}
$('#undo').onclick=()=>{choice=plan.pop();prepare()};
$('#next').onclick=()=>{
  tone(523);setTimeout(()=>tone(784),90);
  if(plan.length<4){plan.push(choice);prepare();return}
  startBattle(false);
};
function startBattle(legacy){
  legacyReplay=legacy;
  const pair=legacy?[]:loadout();
  battle=Engine.simulate(stats,choice,tactic,pair,difficulty);
  tick=0;speed=settings.speed;paused=false;ended=false;
  $('#training').hidden=$('#settings').hidden=true;
  $('#report').hidden=$('#playback').hidden=false;
  $('#difficulty').disabled=true;
  if(legacy)$('#difficulty').textContent='v0.1';
  $('#castList').innerHTML=pair.map(id=>'<button class="cast" data-cast="'+id+'" disabled>'+skillIcon(id)+skillById[id].name+'<strong>대기</strong></button>').join('');
  $('#seek').max=battle.frames.length-1;
  $('#speed').textContent='×'+speed;
  $('#report').innerHTML='<h2>'+weapons[choice][2]+' · '+orders[tactic]+'</h2><div id="health"></div><div class="desc">약초사가 쓰러지기 전에 적을 모두 처치하세요.</div>';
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
  if(!replayOnly){
    markAttempt(battle.success);
    records.unshift({school:school.key,student:student.id,profile:student.look?student:undefined,plan:plan.slice(),weapon:choice,tactic,loadout:loadout(),difficulty});
    records=records.slice(0,12);
    storeData(savedKey,records);
  }
  const d=resultData(battle);
  tone(d.win?784:190,.4);
  const breakdown=legacyReplay?'<small>v0.1 · 스킬 도입 전 기록</small>':loadout().map(id=>{
    const count=battle.casts.filter(c=>c.skill===id).length;
    return '<button data-highlight="'+id+'" '+(!count?'disabled':'')+'>'+skillIcon(id)+'<span>'+skillById[id].name+'<br><small>'+(count?'▶ '+count+'회 발동':'발동 없음')+'</small></span></button>';
  }).join('');
  $('#report').innerHTML='<h2>'+icon('flag')+(d.win?'호위 성공':'호위 실패')+'</h2><p class="desc">'+battle.summary+'</p><div class="castsSummary">'+breakdown+'</div>'+
    '<div><div class="line">출전 조건<strong>'+weapons[choice][2]+' · '+orders[tactic]+'</strong></div><div class="line">'+student.name+'의 총 피해량<strong>'+d.damage+'</strong></div><div class="line">약초사 체력<strong>'+d.hp+' / 50</strong></div><div class="line">전투 시간<strong>'+d.time+'초</strong></div></div>'+
    '<div class="actions"><button class="secondary" id="replay">다시 보기</button><button class="secondary" id="change">스킬·전술 변경</button></div><button class="primary" id="new">새 훈련 시작</button>';
  document.querySelectorAll('[data-highlight]').forEach(btn=>{
    let n=0;
    const moments=battle.casts.filter(c=>c.skill===btn.dataset.highlight);
    btn.onclick=()=>{
      tick=Math.max(0,moments[n++ % moments.length].tick-4);
      paused=false;speed=1;$('#speed').textContent='×1';playback();
      $('.picture').scrollIntoView({block:'nearest'});
    };
  });
  $('#new').onclick=reset;$('#change').onclick=prepare;
  if(replayOnly){
    $('#new').textContent='훈련장으로 돌아가기';
    $('#change').hidden=true;
  }else if(d.win){
    const nextId=school.ids.find(i=>!school.training[i].wins);
    $('#new').textContent=nextId===undefined?'첫 달 성적표':enrolled(nextId).name+' 훈련으로';
    $('#new').onclick=()=>nextId===undefined?$('#progress').click():enter(nextId);
  }
  $('#replay').onclick=()=>{tick=0;paused=false;playback();$('.picture').scrollIntoView({block:'nearest'})};
}

// Pixel-art battlefield. All positions use the simulation's 480 × 270 coordinates.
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
function actor(c,u,weapon,dir,pose,flash){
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
  }else c.drawImage(sprites.actors,pose*80,row*48,80,48,-40,-48,80,48);
  c.restore();
}
function field(time){
  ctx.drawImage(sprites.canal,0,0);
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
  field(time);
  const events=battle?.events.filter(e=>e.tick>tick-7&&e.tick<tick+6)||[];
  const attack=battle&&Attack.active(choice,tick,events,battle.casts,skillById);
  // Offset the origin to keep the entire fight on the stone path.
  ctx.save();ctx.translate(0,-24);
  const get=id=>frame.find(v=>v.id===id);
  const prev=battle?.frames[Math.max(idx-1,0)]||frame;
  const units=frame.filter(u=>u.hp).sort((a,b)=>a.y-b.y);
  for(const u of units){
    const {x,y,id}=u;
    const hero=id==='leon',foe=id.startsWith('g');
    const atk=hero?attack?.event:events.find(e=>e.from===id&&!e.skill&&Math.abs(e.tick-tick)<2);
    const hit=events.findLast(e=>e.to===id&&e.damage>0&&tick>=e.tick&&tick-e.tick<1.8);
    const old=prev.find(v=>v.id===id);
    const walking=Math.abs(x-old.x)+Math.abs(y-old.y)>.2;
    const dir=atk&&atk.from!==atk.to?(get(atk.to).x<x?-1:1):Math.abs(x-old.x)>.4?Math.sign(x-old.x):foe?-1:1;
    const pose=hero&&attack?attack.pose:atk?(tick<atk.tick?6:7):walking?2+Math.floor(time/102)%4:Math.floor((time+id.charCodeAt(0)*60)/310)%2;
    const recoil=hit?Attack.recoil((tick-hit.tick)*100)*Math.sign(x-get(hit.from).x):0;
    ctx.save();
    ctx.translate(Math.round(4*recoil),-Math.round(Math.abs(recoil)));
    actor(ctx,u,choice,dir,pose,hit&&tick-hit.tick<.85);
    ctx.restore();
    const color=foe?'#ff635e':hero?'#ffda68':'#5ce3b0';
    const width=hero?36:30;
    rect(x-width/2-1,y+2,width+2,5,'#101022');
    rect(x-width/2,y+3,width*u.hp/u.maxHp,2.5,color);
    if(u.shield) rect(x-width/2,y+1,Math.min(width,u.shield),2,'#72cfff');
    if(u.status)label(u.status,x,y-44,'#a8f7ff',8);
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
    if(e.skill||e.tick-tick>3)continue;
    const a=get(e.from),b=get(e.to),p=tick-e.tick;
    const color=e.from.startsWith('g')?'#ff8359':'#ffdf80';
    const shot=e.from==='g2'||(e.from==='leon'&&choice==='bow');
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
    })):battle?.frames[idx]||readyFrame;
    if(battle&&lastIndex!==idx){
      updateCasts(idx);
      $('#clock').textContent=(idx/10).toFixed(1)+' / 24초';
      $('#seek').value=idx;
      const ev=battle.events.findLast(e=>e.tick<=idx);
      const hits=ev?battle.events.filter(e=>e.tick===ev.tick).map(e=>e.text.replaceAll('레온',student.name)).join('　·　'):'';
      $('#event').textContent=ev?(ev.tick/10).toFixed(1)+'초　'+hits:'호위 실습이 시작되었습니다.';
      if(ev&&ev.tick>lastIndex&&!paused)tone(ev.from==='leon'?300:120,.06);
      if(!ended)$('#health').innerHTML=frame.map(u=>'<div class="line">'+names[u.id]+' <small>'+(u.status||'')+'</small><strong>'+(u.shield?'◈ '+u.shield+'　':'')+u.hp+' / '+u.maxHp+'</strong></div>').join('');
      if(idx===battle.frames.length-1)finish();
    }
    lastIndex=battle?idx:-1;
    scene(battle?tick*100:now,frame,idx);
  }
  requestAnimationFrame(loop);
}

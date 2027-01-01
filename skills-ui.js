// The same catalog and effect drawing routines serve training and combat.
const skillGroups={...Object.fromEntries(Students.keys.map(w=>[w,weapons[w][0]])),magic:'공통 마법'};
const elements={fire:'화염',ice:'냉기',storm:'번개',earth:'대지',wind:'바람',light:'빛',shadow:'암흑',nature:'자연'};
let preview, demoStart, slowDemo=false;
function skillIcon(id){
  const i=Engine.skills.indexOf(skillById[id]);
  if(i>=168){
    const j=i-168;
    return '<i class="skillArt moreArt" aria-hidden="true" style="background-position:'+
      (j%8)*100/7+'% '+Math.floor(j/8)*100/7+'%"></i>';
  }
  return '<i class="skillArt" aria-hidden="true" style="background-position:'+
    (i%12)*100/11+'% '+Math.floor(i/12)*100/13+'%"></i>';
}
const catalogPupil=()=>replayOnly?null:school.year.people[student.id];
function renderSlots(){
  $('#slots').innerHTML=loadout().map((id,i)=>{
    const s=skillById[id], group=i?'magic':choice;
    const hint=i?'마법 수업 필요':'무기 수업 필요';
    return '<button data-slot="'+group+'" title="'+(s?.desc||hint)+'">'+(s?skillIcon(id):icon('book'))+
      '<span class="slotText"><small>'+(elements[s?.element]?elements[s.element]+' 마법':skillGroups[group])+'</small><b>'+(s?.name||hint)+'</b></span></button>';
  }).join('');
  document.querySelectorAll('[data-slot]').forEach(b=>b.onclick=()=>openCatalog(b.dataset.slot));
}
$('#difficulty').onclick=()=>{
  difficulty=difficulty==='normal'?'hard':'normal';
  prepare();
};
$('#catalog').onclick=()=>openCatalog(choice);
function study(id){
  const t=school.training[id];
  student=enrolled(id);choice=t.choice;
  restoreEquipment(t.equipped);
  playOptions=Year.options(school,id);
  const goal=school.year.people[id].learning.target;
  openCatalog(skillById[goal]?.group||choice,goal);
}
function openCatalog(group,initial){
  const p=catalogPupil();
  popup('스킬 도감','<div class="skillTabs">'+
    Object.entries(skillGroups).map(([id,name])=>{
      const subset=Engine.skills.filter(s=>s.group===id);
      return '<button data-group="'+id+'">'+name+' <small>'+(p?subset.filter(s=>Learning.knows(p,s.id)).length+'/':'')+subset.length+'</small></button>';
    }).join('')+(p?'<button data-group="known">습득한 기술</button>':'')+
    '</div><div class="skillTabs" id="elements">'+
    Object.entries(elements).map(([id,name])=>'<button data-element="'+id+'">'+name+'</button>').join('')+
    '</div><div class="skillLayout"><div><div id="skillGrid"></div><div id="skillPages"></div><div id="goalSummary"></div></div>'+
    '<div class="skillDetail"><canvas id="demo" width="296" height="108" aria-label="스킬 시연"></canvas>'+
    '<div class="line motionInfo"><span id="motionName"></span><button id="slow"></button></div>'+
    '<div id="skillInfo"></div></div></div>');
  document.querySelectorAll('[data-group]').forEach(b=>b.onclick=()=>showGroup(b.dataset.group));
  document.querySelectorAll('[data-element]').forEach(b=>b.onclick=()=>showGroup('magic',b.dataset.element));
  const slow=$('#slow');
  function resetDemo(){
    slow.textContent=slowDemo?'느리게 ×0.4':'기본 ×1';
    slow.setAttribute('aria-pressed',slowDemo);demoStart=performance.now();
  }
  slow.onclick=()=>{slowDemo=!slowDemo;resetDemo()};
  resetDemo();
  showGroup(group,skillById[initial]?.element,undefined,initial);
}
function showGroup(group,element=skillById[equipped[group]]?.element||(group==='magic'?'storm':group),pageIndex,highlight){
  const p=catalogPupil();
  const items=group==='known'?p.learning.known.map(id=>skillById[id]):Engine.skills.filter(s=>s.element===element);
  if(group==='sword'){
    const lead=['jab','overhead','wheel','cleave','rush','riposte','execute','flurry','rend'];
    items.sort((a,b)=>(lead.indexOf(a.id)+1||99)-(lead.indexOf(b.id)+1||99));
  }
  const selectedId=highlight||equipped[group];
  const current=items.findIndex(s=>s.id===selectedId);
  const page=pageIndex??Math.max(0,Math.floor(current/12));
  const entries=items.slice(page*12,page*12+12);
  document.querySelectorAll('[data-group]').forEach(b=>b.setAttribute('aria-pressed',b.dataset.group===group));
  $('#elements').hidden=group!=='magic';
  document.querySelectorAll('[data-element]').forEach(b=>b.setAttribute('aria-pressed',b.dataset.element===element));
  $('#skillGrid').innerHTML=entries.map(s=>{
    const state=p&&Learning.status(p,s.id);
    const text=!p?'':state.known?equipped[s.group]===s.id&&(s.group===choice||s.group==='magic')?'장착 중':'습득':state.percent?state.percent+'%':'미습득';
    return '<button class="'+(p&&!state.known?'unlearned':'')+'" data-skill="'+s.id+'">'+skillIcon(s.id)+s.name+'<small>'+text+'</small></button>';
  }).join('');
  $('#skillPages').hidden=items.length<=12;
  $('#skillPages').innerHTML=Array.from({length:Math.ceil(items.length/12)},(_,i)=>
    '<button data-index="'+i+'" aria-pressed="'+(i===page)+'">'+(12*i+1)+' – '+Math.min(items.length,12*i+12)+'</button>').join('');
  document.querySelectorAll('#skillPages button').forEach(b=>b.onclick=()=>showGroup(group,element,Number(b.dataset.index)));
  document.querySelectorAll('[data-skill]').forEach(b=>b.onclick=()=>inspectSkill(b.dataset.skill));
  inspectSkill(entries.find(s=>s.id===selectedId)?.id??entries[0].id);
}
function inspectSkill(id){
  preview=skillById[id];
  demoStart=performance.now();
  const {name,desc,group}=preview;
  const cd=Engine.cooldown(preview,playOptions?.magic||0);
  $('#motionName').textContent='동작 · '+Attack.name(preview);
  const swap=group!=='magic'&&group!==choice;
  const p=catalogPupil(),state=p&&Learning.status(p,id);
  const goal=p?.learning.target,focus=skillById[goal];
  const locked=p&&!state.known;
  $('#goalSummary').innerHTML=p?'<b>'+student.name+' · 습득 '+p.learning.known.length+'종</b>'+
    (focus?'<button id="jumpGoal">집중 목표　'+focus.name+'　'+Learning.status(p,goal).percent+'% ›</button>':'<span>미습득 기술을 골라 한 가지에 집중할 수 있습니다.</span>'):'기록 재생 · 시연 전용';
  if(focus)$('#jumpGoal').onclick=()=>showGroup(focus.group,focus.element,undefined,goal);
  document.querySelectorAll('[data-skill]').forEach(b=>{
    b.setAttribute('aria-pressed',b.dataset.skill===id);
    b.classList.toggle('focused',b.dataset.skill===goal);
  });
  let details='';
  if(p&&locked){
    details='<div class="requirements"><b>학습 진도 '+state.percent+'%</b><progress max="100" value="'+state.percent+'"></progress>'+
      '<div>'+state.requirement+'</div><div>'+state.hint+'</div>'+
      (state.talent===state.family?'재능 일치 · 추가 진도':'')+'</div>';
  }else if(p)details='<div class="learnedAt">'+(state.week>0?state.week+'주 차 습득':'입학 시 보유')+'</div>';
  const equipLabel=swap?weapons[group][2]+' 선택 후 '+name+' 장착':equipped[group]===id?'장착 중 · 닫기':name+' 장착';
  $('#skillInfo').innerHTML='<div class="line"><b>'+name+'</b><small>재사용 '+cd+'초 · 자동 발동</small></div>'+
    '<p>'+desc+'</p>'+details+(battle?'<small>실습 준비 화면에서 변경할 수 있어요.</small>':locked?
      '<button class="secondary" id="focusSkill">'+(state.focused?'집중 목표 해제':focus?'집중 목표 변경':'집중 목표로 지정')+'</button>':
      '<button id="equip" class="primary">'+equipLabel+'</button>');
  if(battle)return;
  if(locked){
    $('#focusSkill').onclick=()=>{
      Learning.target(p,state.focused?null:id);
      saveSchool();tone(610);
      if(!$('#office').hidden)renderStudyLinks();
      inspectSkill(id);
    };
  }else $('#equip').onclick=()=>{
    if(!Learning.knows(p,id))return;
    if(swap)choice=group;
    equipped[group]=id;
    tone(610);modal.close();
    if(!$('#office').hidden){
      Object.assign(school.training[student.id],{choice,equipped:{...equipped}});
      office();
    }else prepare();
  };
}
function drawDemo(now){
  const canvas=$('#demo');
  if(!canvas)return;
  const c=canvas.getContext('2d');
  c.imageSmoothingEnabled=false;
  c.drawImage(sprites.canal,92,91,296,108,0,0,296,108);
  const hits=Attack.profile(preview).hits;
  const cycle=Math.max(2100,hits.at(-1)+1550);
  const t=((now-demoStart)*(slowDemo?.4:1)%cycle)/1000-.78;
  const {group,fx:id}=preview;
  const weapon=group==='magic'?choice:group;
  const aid=['banner','mend','aegis','haste','riposte'].includes(id);
  const close=!['spear','bow','magic'].includes(group)||id==='sweep';
  const from={id:'leon',x:close?110:78,y:79};
  const to={id:aid?'vet':'g1',x:close?156:group==='spear'?158:198,y:76};
  let targets=[to];
  const entities=[from,to];
  if(['chain','rain','cleave','nova','sweep','pierce','banner','haste','aegis','drain'].includes(id)){
    const extra={id:aid||id==='drain'?'herb':'g3',x:id==='drain'?34:to.x+39,y:93};
    targets.push(extra);
    entities.push(extra);
    if(['chain','rain','nova'].includes(id)){
      const back={id:'g2',x:to.x-40,y:52};
      targets.push(back);entities.unshift(back);
    }
  }
  if(['aegis','banner','haste'].includes(id))targets.unshift(from);
  const focus=['aegis','banner','haste','riposte'].includes(id)?from:to;
  if(id==='riposte')targets=[from];
  if(id==='rush')from.x-=Math.round(52*Math.min(1,Math.max(0,-t*4)));
  const attack=Attack.motion(weapon,preview,t*1000);
  const since=t*1000-(hits.findLast(ms=>ms<=t*1000)??Infinity);
  for(const u of entities){
    const pose=u===from&&attack?attack:Math.floor(now/350)%2;
    const enemy=u.id.startsWith('g');
    const hit=enemy&&targets.includes(u)&&since>=0&&since<180;
    c.save();
    if(hit)c.translate(Math.round(4*Attack.recoil(since)),0);
    actor(c,u,weapon,enemy?-1:1,pose,hit&&since<85);
    c.restore();
  }
  if(t>=-.28&&t<=.8)Effects.draw(c,preview,from,focus,t,targets);
}
function updateCasts(idx){
  const recent=battle.casts.filter(c=>c.tick<=idx&&c.tick>idx-10);
  const notice=$('#spellNotice');
  notice.hidden=!recent.length;
  notice.innerHTML=recent.map(c=>skillIcon(c.skill)+skillById[c.skill].name).join(' ');
  for(const btn of document.querySelectorAll('[data-cast]')){
    const skill=skillById[btn.dataset.cast];
    const cast=battle.casts.findLast(c=>c.skill===skill.id&&c.tick<=idx);
    const left=cast?Engine.cooldown(skill,playOptions?.magic||0)-(idx-cast.tick)/10:0;
    btn.querySelector('strong').textContent=left>0?left.toFixed(1)+'초':'대기';
    btn.style.borderColor=left>skill.cd-1?skill.hue:'';
    btn.disabled=!cast;
    btn.title='마지막 발동 시점 보기';
    btn.onclick=()=>{
      if(!cast)return;
      tick=cast.tick;
      paused=true;playback();
    };
  }
  if(!paused && battle.casts.some(c=>c.tick>lastIndex&&c.tick<=idx))tone(740,.25);
}

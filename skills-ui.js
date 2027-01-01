// The same catalog and effect drawing routines serve training and combat.
const skillGroups={sword:'검술',spear:'창술',bow:'궁술',magic:'공통 마법'};
const elements={fire:'화염',ice:'냉기',storm:'번개',earth:'대지',wind:'바람',light:'빛',shadow:'암흑',nature:'자연'};
let preview, demoStart;
function skillIcon(id){
  const i=Engine.skills.indexOf(skillById[id]);
  return '<i class="skillArt" aria-hidden="true" style="background-position:'+
    (i%12)*100/11+'% '+Math.floor(i/12)*100/13+'%"></i>';
}
function renderSlots(){
  $('#slots').innerHTML=loadout().map(id=>{
    const s=skillById[id];
    return '<button data-slot="'+s.group+'" title="'+s.desc+'">'+skillIcon(id)+
      '<span class="slotText"><small>'+(elements[s.element]?elements[s.element]+' 마법':skillGroups[s.group])+'</small><b>'+s.name+'</b></span></button>';
  }).join('');
  document.querySelectorAll('[data-slot]').forEach(b=>b.onclick=()=>openCatalog(b.dataset.slot));
}
$('#difficulty').onclick=()=>{
  difficulty=difficulty==='normal'?'hard':'normal';
  prepare();
};
$('#catalog').onclick=()=>openCatalog(choice);
function openCatalog(group){
  popup('스킬 도감','<div class="skillTabs">'+
    Object.entries(skillGroups).map(([id,name])=>'<button data-group="'+id+'">'+name+' <small>'+Engine.skills.filter(s=>s.group===id).length+'</small></button>').join('')+
    '</div><div class="skillTabs" id="elements">'+
    Object.entries(elements).map(([id,name])=>'<button data-element="'+id+'">'+name+'</button>').join('')+
    '</div><div class="skillLayout"><div><div id="skillGrid"></div><div id="skillPages"></div></div>'+
    '<div class="skillDetail"><canvas id="demo" width="296" height="108" aria-label="스킬 시연"></canvas>'+
    '<div id="skillInfo"></div></div></div>');
  document.querySelectorAll('[data-group]').forEach(b=>b.onclick=()=>showGroup(b.dataset.group));
  document.querySelectorAll('[data-element]').forEach(b=>b.onclick=()=>showGroup('magic',b.dataset.element));
  showGroup(group);
}
function showGroup(group,element=skillById[equipped[group]].element,pageIndex){
  const items=Engine.skills.filter(s=>s.element===element);
  const current=items.findIndex(s=>s.id===equipped[group]);
  const page=pageIndex??Math.max(0,Math.floor(current/12));
  const entries=items.slice(page*12,page*12+12);
  document.querySelectorAll('[data-group]').forEach(b=>b.setAttribute('aria-pressed',b.dataset.group===group));
  $('#elements').hidden=group!=='magic';
  document.querySelectorAll('[data-element]').forEach(b=>b.setAttribute('aria-pressed',b.dataset.element===element));
  $('#skillGrid').innerHTML=entries.map(s=>
    '<button data-skill="'+s.id+'">'+skillIcon(s.id)+s.name+'</button>').join('');
  $('#skillPages').hidden=items.length<=12;
  $('#skillPages').innerHTML=Array.from({length:Math.ceil(items.length/12)},(_,i)=>
    '<button data-index="'+i+'" aria-pressed="'+(i===page)+'">'+(12*i+1)+' – '+Math.min(items.length,12*i+12)+'</button>').join('');
  document.querySelectorAll('#skillPages button').forEach(b=>b.onclick=()=>showGroup(group,element,Number(b.dataset.index)));
  document.querySelectorAll('[data-skill]').forEach(b=>b.onclick=()=>inspectSkill(b.dataset.skill));
  inspectSkill(entries.find(s=>s.id===equipped[group])?.id??entries[0].id);
}
function inspectSkill(id){
  preview=skillById[id];
  demoStart=performance.now();
  const {name,desc,group,cd}=preview;
  const swap=group!=='magic'&&group!==choice;
  document.querySelectorAll('[data-skill]').forEach(b=>b.setAttribute('aria-pressed',b.dataset.skill===id));
  $('#skillInfo').innerHTML='<div class="line"><b>'+name+'</b><small>재사용 '+cd+'초 · 자동 발동</small></div>'+
    '<p>'+desc+'</p>'+(battle?'<small>장착 스킬은 실습 준비 화면에서 변경할 수 있어요.</small>':
    '<button id="equip" class="primary">'+(swap?weapons[group][2]+' 선택 후 ':'')+(equipped[group]===id&&!swap?'장착 중 · 닫기':name+' 장착')+'</button>');
  if(!battle) $('#equip').onclick=()=>{
    if(swap)choice=group;
    equipped[group]=id;
    tone(610);modal.close();prepare();
  };
}
function drawDemo(now){
  const canvas=$('#demo');
  if(!canvas)return;
  const c=canvas.getContext('2d');
  c.imageSmoothingEnabled=false;
  c.drawImage(sprites.canal,92,91,296,108,0,0,296,108);
  const t=((now-demoStart)%2000)/1000-.65;
  const {group,fx:id}=preview;
  const weapon=group==='magic'?choice:group;
  const aid=['banner','mend','aegis','haste','riposte'].includes(id);
  const close=group==='sword'||id==='sweep';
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
  const attack=group==='magic'?Attack.spell(weapon,t*1000):Attack.sample(weapon,t*1000+Attack.flight(weapon,id));
  for(const u of entities){
    const pose=u===from&&attack?attack:Math.floor(now/350)%2;
    const enemy=u.id.startsWith('g');
    const hit=enemy&&targets.includes(u)&&t>=0&&t<.18;
    c.save();
    if(hit)c.translate(Math.round(4*Attack.recoil(t*1000)),0);
    actor(c,u,weapon,enemy?-1:1,pose,hit&&t<.085);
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
    const left=cast?skill.cd-(idx-cast.tick)/10:0;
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

// The office has one notice board per week. Selecting a party is just a draft.
const roomLabels={fight:'전투',boss:'우두머리',camp:'야영',cache:'보물'};
const ranks=['','견습','숙련','정예'];
const life=x=>Math.ceil(x*100)+'%';
function guildBoard(){
  const y=school.year;
  if(y.pending!==null||Year.exam(y)||y.signing||y.trip)return;
  const jobs=Expedition.board(school), team=Expedition.veterans;
  let rank=1,id=school.ids.find(i=>!y.people[i].injury),vet='guard';
  $('#desk').innerHTML='<section class="quest"><div class="term"><div><small>제'+school.career.cohort+'기　/　'+(y.week+1)+'주 차 · 매주 갱신</small><h1>길드 의뢰</h1></div><button class="secondary" id="cancelJob">'+icon('undo')+'원장실</button></div>'+
    '<div class="jobList">'+jobs.map(j=>{
      const region=school.career.world.regions[j.mission];
      return '<button data-job="'+j.rank+'"><canvas width="300" height="88"></canvas><span class="jobRank">'+ranks[j.rank]+'</span><div><small>'+j.guild+'　·　'+region.name+'</small><h2>'+j.place+'</h2><div class="line"><span>'+j.length+'개 방 탐험</span><b>'+gold(j.reward)+' ＋ 전리품</b></div><small class="bonus">'+j.bonus.label+'</small></div></button>';
    }).join('')+'</div><div id="brief"></div>'+
    '<div class="party"><div><h2>'+icon('swords')+'출전 학생</h2>'+school.ids.map(i=>{
      const s=enrolled(i),p=y.people[i],w=school.training[i].choice;
      return '<button data-pupil="'+i+'" '+(p.injury?'disabled':'')+'>'+figure(s,w)+'<div><strong>'+s.name+'</strong><small>'+subjectName(w)+' '+p.stats[w]+'　·　피로 '+p.fatigue+'</small></div><em>'+(p.injury?'치료 중':p.learning.known.length+'종 습득')+'</em></button>';
    }).join('')+'</div><div><h2>'+icon('shield')+'동행 베테랑</h2>'+
    Object.entries(team).map(([k,v])=>'<button data-mentor="'+k+'">'+figure(v.person,v.weapon)+'<div><strong>'+v.name+'</strong><small>'+v.title+'</small></div><em>'+weapons[v.weapon][2]+'</em></button>').join('')+'</div></div>'+
    '<div class="timePanel panel"><div><small id="partyTip"></small><p>출전 학생은 이번 주 수업을 탐험으로 대체합니다. 다른 두 학생은 시간표대로 수업을 받습니다.</p></div><button id="acceptJob" class="primary" '+(id===undefined?'disabled':'')+'>의뢰 수락 '+icon('next')+'</button></div></section>';
  for(const j of jobs){
    const canvas=$('[data-job="'+j.rank+'"] canvas'),c=canvas.getContext('2d');
    const boss=Expedition.generate(j).nodes.at(-1);
    c.save();c.translate(-160,-155);
    ArenaArt.draw(c,Arena.generate(boss.seed,j.mission,'standard',true),j.mission,300);
    c.restore();c.save();c.translate(215,73);c.scale(-1,1);
    ArenaArt.monster(c,boss.monsters[0],0,0,true);c.restore();
  }
  function select(){
    for(const [k,value] of Object.entries({job:rank,pupil:id,mentor:vet}))
      document.querySelectorAll('[data-'+k+']').forEach(b=>b.setAttribute('aria-pressed',String(value)===b.dataset[k]));
    const j=jobs[rank-1],boss=Expedition.generate(j).nodes.at(-1);
    $('#brief').innerHTML='<b>'+j.title+'</b><span>'+j.story+'</span><small>우두머리 · '+Contracts.monsters[boss.monsters[0]].name+'</small>';
    $('#partyTip').textContent=id===undefined?'모든 학생이 치료 중입니다.':team[vet].tip;
  }
  listen('[data-job]',d=>{rank=+d.job;select()});
  listen('[data-pupil]',d=>{id=+d.pupil;select()});
  listen('[data-mentor]',d=>{vet=d.mentor;select()});
  $('#cancelJob').onclick=office;
  $('#acceptJob').onclick=()=>{if(Expedition.accept(school,rank,id,vet)){tone(600);office()}};
  select();paintFigures();window.scrollTo(0,0);
}
function routeMap(t){
  const open=Expedition.available(t);
  const pos=t.nodes.map(n=>{
    const col=t.levels[n.depth],i=col.indexOf(n.id);
    return [9+82*n.depth/(t.levels.length-1),50+(i-(col.length-1)/2)*(col.length===2?43:32)];
  });
  const edges=t.nodes.map(n=>n.next.map(k=>{
    const [x,y]=pos[n.id],[a,b]=pos[k];
    const chosen=t.path.includes(n.id)&&(t.path.includes(k)||open.includes(k)||t.room===k);
    return '<line x1="'+x+'%" y1="'+y+'%" x2="'+a+'%" y2="'+b+'%" class="'+(chosen?'chosen':'')+'"/>';
  }).join('')).join('');
  const buttons=t.nodes.map(n=>{
    const [x,y]=pos[n.id],done=t.path.includes(n.id),active=open.includes(n.id)||n.id===t.room;
    const symbol={fight:'swords',camp:'spark',cache:'book',boss:'shield'}[n.kind];
    return '<button data-node="'+n.id+'" style="left:'+x+'%;top:'+y+'%" class="'+n.kind+(done?' visited':'')+'" '+(active?'':'disabled')+'><i>'+icon(symbol)+'</i><b>'+(done?'✓ ':'')+roomLabels[n.kind]+'</b></button>';
  }).join('');
  return '<div class="trailMap"><svg aria-hidden="true">'+edges+'</svg>'+buttons+'</div>';
}
function trail(){
  const t=school.year.trip,j=t.job,v=Expedition.veterans[t.veteran],student=enrolled(t.id);
  const active=t.status==='active',open=t.room===null?Expedition.available(t):[t.room];
  const status={cleared:'의뢰 완수',failed:'탐험 실패',active:'다음 방 선택'}[t.status];
  const {items,fee}=Expedition.payout(t);
  const bar=(s,w,hp)=>'<div class="adventurer">'+figure(s,w)+'<div><div class="line"><b>'+s.name+'</b><small>'+life(hp)+'</small></div><progress value="'+hp+'" max="1"></progress></div></div>';
  $('#desk').innerHTML='<section class="quest"><div class="term"><div><small>'+j.guild+'　/　'+ranks[j.rank]+' · '+j.title+'</small><h1>'+j.place+'</h1></div><div class="balance"><small>의뢰 보수</small><b>'+gold(j.reward)+'</b><small>'+j.bonus.label+'</small></div></div>'+
    '<div class="trek"><div><div class="chartHead"><h2>'+icon('map')+'탐험 경로</h2><small>'+t.path.length+' / '+j.length+'개 방 돌파</small></div>'+routeMap(t)+
    '<div class="questNote">'+t.note+'</div></div><div class="pack panel"><h2>'+icon('flag')+'탐험대</h2>'+
    bar(student,school.training[t.id].choice,t.vitality)+bar(v.person,v.weapon,t.vetVitality)+
    '<div class="line"><b>전리품</b><strong>'+gold(items)+'</strong></div>'+
    (t.bag.map(b=>'<div class="line"><small>'+b.name+'</small><small>'+b.value+' G</small></div>').join('')||'<small>아직 얻은 전리품이 없습니다.</small>')+
    '<p>승리하면 일부 체력을 회복합니다. 야영은 두 사람의 체력을 최대 45%p 회복합니다.</p></div></div>'+
    '<div class="weekHead"><h2>'+status+'</h2>'+(active?'<button class="secondary" id="leaveTrip">'+(t.battles?'중도 철수':'수락 취소')+'</button>':'')+'</div>'+
    (active?'<div class="routes">'+open.map(i=>{
      const n=t.nodes[i],label=roomLabels[n.kind];
      const text=n.monsters.length?n.monsters.map(m=>Contracts.monsters[m].name).join(' · '):n.kind==='camp'?'일행 체력 회복':n.loot+' · '+gold(n.value);
      return '<button data-route="'+i+'"><div><small>'+label+'</small><strong>'+n.name+'</strong><span>'+text+'</span></div>'+icon('next')+'</button>';
    }).join('')+'</div>':'<div class="timePanel panel"><div><small>'+t.battles+'회 전투 · '+t.damage+' 피해 · '+t.learned.length+'종 습득</small><p>보수 '+gold(fee)+' + 전리품 '+gold(items)+(t.status==='failed'?' (패배로 절반 환금)':'')+'</p></div><button id="settle" class="primary">정산하고 귀환 '+icon('next')+'</button></div>')+
    '<p class="routeHelp">첫 전투 이후 귀환하면 한 주가 지납니다. 철수하면 전리품과 경험을 유지하고, 패배하면 전리품 값의 절반을 받습니다.</p></section>';
  function go(i){
    if(t.room===null&&!Expedition.enter(school,i))return;
    saveSchool();
    if(t.room!==null)enter(t.id);
    else trail();
  }
  listen('[data-route]',d=>go(+d.route));
  listen('[data-node]',d=>go(+d.node));
  if(active)$('#leaveTrip').onclick=()=>{
    if(!t.battles)return returnOffice();
    popup('중도 철수','<p>이번 주 수업을 마치고 전리품 '+gold(items)+'와 실전 경험을 가지고 귀환합니다. 의뢰 보수는 받을 수 없습니다.</p><button class="primary" id="confirmLeave">철수하기</button>');
    $('#confirmLeave').onclick=returnOffice;
  };
  else $('#settle').onclick=returnOffice;
  paintFigures();
}
function returnOffice(){
  const summary=Expedition.settle(school);
  office();window.scrollTo(0,0);
  if(!summary||summary.cancelled)return;
  popup('원정 보고서','<p>'+summary.note+'</p><p>'+summary.attr+' 성장 · 피로 +'+summary.fatigue+(summary.injury?' · 부상 치료 1주':'')+'</p>'+
    skillsLearned(summary.learned)+'<button id="reportOk" class="primary">'+(school.year.pending!==null?'다음 안건':'원장실로')+'</button>');
  $('#reportOk').onclick=()=>{modal.close();if(school.year.pending!==null)yearEvent()};
}

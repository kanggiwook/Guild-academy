// Candidate cards, badges, gallery and battles share one sprite renderer.
const rosterReady=Promise.all([sprites.armory,sprites.students].map(img=>img.decode()));
function figure({id,look},weapon=''){
  const style=look?[id,look.head,look.body,look.colors,look.gear].join(','):id;
  return '<canvas aria-hidden="true" width="'+(weapon?142:96)+'" height="'+(weapon?116:96)+'" class="'+
    (weapon?'equippedArt':'face')+'" data-figure="'+style+'" data-gear="'+weapon+'"></canvas>';
}
function paintFigures(){
  rosterReady.then(()=>{
    for(const canvas of document.querySelectorAll('[data-figure]')){
      const {figure,gear}=canvas.dataset;
      const c=canvas.getContext('2d');
      c.translate(gear?56:48,canvas.height-(gear?9:2));
      const [id,head,body,colors,weaponSkin]=figure.split(',').map(Number);
      StudentArt.draw(c,{id,look:colors?{head,body,colors,gear:weaponSkin}:null},gear);
      canvas.removeAttribute('data-figure');
    }
  });
}
let showcase;
function gallery(id){
  showcase={id,weapon:applicants[id].best,action:'idle'};
  popup('지원자 미리 보기','<div class="collection"><div class="line"><span>제1기 지원자 · '+applicants.length+'명</span>'+
    '<div class="pager"><button aria-label="이전 명단" id="beforeBatch">‹</button><span id="batch"></span><button aria-label="다음 명단" id="afterBatch">›</button></div></div>'+
    '<div id="portraits"></div></div>'+
    '<div class="showcase"><div class="plinth"><canvas id="mannequin" width="200" height="132"></canvas></div>'+
    '<h3 id="displayName"></h3><div id="displayOrigin"></div>'+
    '<div class="toggles">'+['',...Students.keys].map(w=>'<button data-try="'+w+'">'+(weapons[w]?.[2]||'맨손')+'</button>').join('')+'</div>'+
    '<div class="toggles"><button data-action="idle">대기</button><button data-action="run">이동</button><button data-action="attack">공격</button></div></div>');
  const count=Math.ceil(applicants.length/12);
  function batch(i){
    const start=i*12;
    $('#batch').textContent=(i+1)+' / '+count;
    $('#beforeBatch').disabled=!i;$('#afterBatch').disabled=i===count-1;
    $('#beforeBatch').onclick=()=>batch(i-1);$('#afterBatch').onclick=()=>batch(i+1);
    $('#portraits').innerHTML=applicants.slice(start,start+12).map(s=>
      '<button data-view="'+s.id+'">'+figure(s)+'<span>'+s.name+'</span></button>').join('');
    paintFigures();
    for(const el of document.querySelectorAll('[data-view]'))el.onclick=()=>pick({id:+el.dataset.view});
    pick({id:Math.floor(showcase.id/12)===i?showcase.id:start});
  }
  function pick(fields){
    Object.assign(showcase,fields);
    const s=applicants[showcase.id];
    $('#displayName').textContent=s.name;
    $('#displayOrigin').textContent=s.origin+' · '+s.trait;
    $('#mannequin').ariaLabel=s.name+' 전신';
    for(const [key,value] of Object.entries({view:s.id,try:showcase.weapon,action:showcase.action})){
      for(const b of document.querySelectorAll('#content [data-'+key+']'))
        b.setAttribute('aria-pressed',b.dataset[key]===String(value));
    }
  }
  for(const el of document.querySelectorAll('[data-try]'))el.onclick=()=>pick({weapon:el.dataset.try});
  for(const el of document.querySelectorAll('[data-action]'))el.onclick=()=>pick({action:el.dataset.action});
  if(!$('#titleScreen').hidden){
    const roll=document.createElement('button');
    roll.id='previewRoll';
    roll.innerHTML=icon('reset')+'새로 모집';
    roll.onclick=()=>{rollApplicants();batch(0)};
    $('.collection .line').firstElementChild.replaceWith(roll);
  }
  batch(Math.floor(id/12));
}
function drawGallery(now){
  const {id,weapon,action}=showcase;
  const c=$('#mannequin').getContext('2d');
  const step=Math.floor(now/105);
  const pose=action==='run'?2+step%4:action==='attack'?Attack.sample(weapon,now%1440-580):Math.floor(now/420)%2;
  c.clearRect(0,0,200,132);
  c.save();c.translate(90,115);StudentArt.draw(c,applicants[id],weapon,pose);c.restore();
}
$('#totalApplicants').append('72명 보기');
document.querySelectorAll('.showGallery').forEach(b=>b.onclick=()=>{
  const first=b.id==='totalApplicants'?$('#candidates .candidate'):null;
  gallery(first?+first.dataset.id:0);
});

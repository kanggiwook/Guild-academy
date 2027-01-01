// The 600 × 400 display looks into a larger world. Derive tracking from simulation
// frames, not wall time, so seeking and watching at 4× frame the same encounter.
const FieldCamera=(()=>{
  const W=600,H=400,mini={x:458,y:301,w:132,h:88};
  const scales=[.8,1,1.25];
  const clamp=(v,min,max)=>Math.min(max,Math.max(min,v));
  const tint=id=>id==='leon'?'#ffcf67':id.startsWith('g')?'#ff7869':'#62ebbe';
  const canvas=document.querySelector('.picture canvas');
  const controls=document.querySelector('#cameraTools');
  let map,manual,drag,track='auto',zoom=1,view,trace;
  const element=id=>document.getElementById(id);
  const buttons=Array.from(controls.querySelectorAll('[data-follow]'));
  const active=()=>map&&map.width>W;
  function update(){
    buttons.forEach(b=>b.setAttribute('aria-pressed',!manual&&track===b.dataset.follow));
    element('zoomIn').disabled=zoom===scales.length-1;
    element('zoomOut').disabled=zoom===0;
    element('scale').textContent=Math.round(scales[zoom]*100)+'%';
    element('cameraMode').textContent=manual?'자유 시점':track==='auto'?'교전 추적':track==='leon'?'학생 추적':'동행 추적';
  }
  function reset(a){
    map=a;view=null;trace=null;drag=null;manual=null;track='auto';zoom=1;
    controls.hidden=!active();
    canvas.classList.toggle('panEnabled',!!active());
    canvas.tabIndex=active()?0:-1;
    canvas.title=active()?'드래그로 둘러보기 · 미니맵으로 이동 · F로 추적 재개':'';
    update();
  }
  function follow(id){
    track=id;manual=null;drag=null;trace=null;update();
  }
  function pan(x,y){
    const w=W/scales[zoom],h=H/scales[zoom];
    manual={x:clamp(x,w/2,map.width-w/2),y:clamp(y,h/2,map.height-h/2)};
    update();
  }
  function scale(n){
    zoom=clamp(zoom+n,0,scales.length-1);
    if(manual)pan(manual.x,manual.y);else update();
  }
  buttons.forEach(b=>b.onclick=()=>follow(b.dataset.follow));
  element('zoomIn').onclick=()=>scale(1);
  element('zoomOut').onclick=()=>scale(-1);
  function local(e){
    const box=canvas.getBoundingClientRect();
    return {x:W*(e.clientX-box.left)/box.width,y:H*(e.clientY-box.top)/box.height};
  }
  function locate(p){
    pan((p.x-mini.x)*map.width/mini.w,(p.y-mini.y)*map.height/mini.h);
  }
  canvas.addEventListener('pointerdown',e=>{
    if(!active()||!view||e.button!==0||drag)return;
    const p=local(e);
    const onMap=p.x>=mini.x&&p.x<=mini.x+mini.w&&p.y>=mini.y&&p.y<=mini.y+mini.h;
    drag={...p,onMap,id:e.pointerId,cx:view.x+view.w/2,cy:view.y+view.h/2};
    canvas.setPointerCapture(e.pointerId);
    if(onMap)locate(p);
  });
  canvas.addEventListener('pointermove',e=>{
    if(!drag||drag.id!==e.pointerId)return;
    const p=local(e);
    if(drag.onMap)locate(p);
    else if(Math.abs(p.x-drag.x)+Math.abs(p.y-drag.y)>2){
      pan(drag.cx+(drag.x-p.x)/scales[zoom],drag.cy+(drag.y-p.y)/scales[zoom]);
    }
  });
  canvas.addEventListener('lostpointercapture',()=>{drag=null});
  canvas.addEventListener('dblclick',()=>follow('auto'));
  window.addEventListener('keydown',e=>{
    if(!active()||element('campus').hidden||document.querySelector('dialog').open||
      e.altKey||e.metaKey||e.ctrlKey||/INPUT|SELECT|TEXTAREA/.test(e.target.tagName))return;
    const k=e.key.toLowerCase();
    if(k==='f')follow('auto');
    else if(view&&['a','d','w','s'].includes(k)){
      const x=manual?.x??view.x+view.w/2,y=manual?.y??view.y+view.h/2;
      pan(x+65*((k==='d')-(k==='a')),y+65*((k==='s')-(k==='w')));
    }else return;
    e.preventDefault();
  });
  function center(frame){
    const hero=frame[0],vet=frame[1];
    const anchor=(track==='vet'?vet:hero);
    const a=anchor?.hp?anchor:frame.find(u=>u.hp&&!u.id.startsWith('g'))||hero;
    let x=a.x,y=a.y-18;
    if(track==='auto'){
      const target=frame.find(u=>u.hp&&u.id===a.target);
      if(target){
        const dx=target.x-a.x,dy=target.y-a.y;
        const weight=Math.min(.42,86/Math.max(1,Math.hypot(dx,dy)));
        x+=dx*weight;y+=dy*weight;
      }
      if(vet.hp){
        x+=clamp((vet.x-x)*.23,-40,40);
        y+=clamp((vet.y-18-y)*.23,-32,32);
      }
    }
    return {x,y};
  }
  function trackFrames(frames){
    const points=frames.map(center);
    // Symmetric ease across target changes while keeping the tracked unit visible.
    return points.map((p,i)=>{
      let x=0,y=0,total=0;
      for(let k=-6;k<=6;k++){
        const q=points[clamp(i+k,0,points.length-1)],weight=7-Math.abs(k);
        x+=q.x*weight;y+=q.y*weight;total+=weight;
      }
      return {x:x/total,y:y/total};
    });
  }
  function position(frame,combat,tick){
    if(!active())return null;
    const scale=scales[zoom],w=W/scale,h=H/scale;
    let at=manual;
    if(!at&&combat){
      if(trace?.frames!==combat.frames)trace={frames:combat.frames,points:trackFrames(combat.frames)};
      const i=Math.floor(tick),a=trace.points[i],b=trace.points[i+1]||a;
      at={x:a.x+(b.x-a.x)*(tick-i),y:a.y+(b.y-a.y)*(tick-i)};
    }
    if(!at)at=center(frame);
    view={w,h,scale,x:Math.round(clamp(at.x-w/2,0,map.width-w)),y:Math.round(clamp(at.y-h/2,0,map.height-h))};
    return view;
  }
  function overlay(c,frame,combat,tick){
    if(!view)return;
    c.save();
    // Keep remote forces visible at the edge even when tracking one combatant.
    for(const u of frame){
      if(!u.hp)continue;
      const dx=(u.x-view.x)*view.scale-W/2,dy=(u.y-view.y-18)*view.scale-H/2;
      if(Math.abs(dx)<W/2-5&&Math.abs(dy)<H/2-5)continue;
      const k=Math.min(280/Math.abs(dx),155/Math.abs(dy));
      let x=W/2+dx*k,y=H/2+dy*k;
      if(x>mini.x-10&&y>mini.y-12)y=mini.y-13;
      c.save();c.translate(x,y);c.rotate(Math.atan2(dy,dx));
      c.strokeStyle='#10192a';c.lineWidth=2;c.fillStyle=tint(u.id);
      c.beginPath();c.moveTo(6,0);c.lineTo(-5,-5);c.lineTo(-2,0);c.lineTo(-5,5);c.closePath();
      c.stroke();c.fill();c.restore();
    }
    const {x,y,w,h}=mini,s=w/map.width;
    c.translate(x,y);
    c.fillStyle='#0b1322f0';c.fillRect(-3,-3,w+6,h+6);
    c.strokeStyle='#a89c7b';c.lineWidth=.7;c.strokeRect(-1,-1,w+2,h+2);
    for(const [rects,col] of [[map.mud,'#774e37'],[map.cover,'#346452'],[map.blocks,'#657588']]){
      c.fillStyle=col;
      for(const r of rects)c.fillRect(r.x*s,r.y*s,r.w*s,r.h*s);
    }
    c.fillStyle='#ffffff1c';c.fillRect(view.x*s,view.y*s,view.w*s,view.h*s);
    c.strokeStyle='#fff5ca';c.lineWidth=.9;c.strokeRect(view.x*s,view.y*s,view.w*s,view.h*s);
    if(combat){
      c.lineWidth=1.1;c.strokeStyle='#f6d58d9e';c.beginPath();
      for(let i=0;i<tick;i+=3){
        const u=combat.frames[i][0];c.lineTo(u.x*s,u.y*s);
      }
      c.stroke();
    }
    for(const u of frame.slice().reverse()){
      if(!u.hp)continue;
      c.fillStyle=tint(u.id);c.strokeStyle='#071521';c.lineWidth=1.2;c.beginPath();
      const px=u.x*s,py=u.y*s;
      if(u.id==='leon'){c.moveTo(px,py-4);c.lineTo(px+4,py);c.lineTo(px,py+4);c.lineTo(px-4,py);c.closePath()}
      else c.arc(px,py,2.7,0,Math.PI*2);
      c.stroke();c.fill();
    }
    c.restore();
  }
  return {reset,position,overlay,follow,get view(){return view}};
})();

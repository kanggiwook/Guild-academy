// Foot positions are world coordinates. The serializable layout is
// separate from the navigation cache, so previews and replays need only a seed.
const Arena = (() => {
  const distance = (a,b) => Math.hypot(b.x-a.x,b.y-a.y);
  const inside = (p,r,pad=0) => p.x >= r.x-pad && p.x <= r.x+r.w+pad &&
    p.y >= r.y-pad && p.y <= r.y+r.h+pad;
  function generate(seed,mission='canal',stance='standard',expedition=false,wide=false) {
    if(wide)return battlefield(seed,mission,stance,expedition);
    const layout={seed:seed>>>0,width:600,height:400,blocks:[],mud:[],cover:[],starts:{}};
    const {blocks,mud,cover,starts}=layout;
    let state=layout.seed;
    function random(lo,hi) {
      let n=state=(state+0x6d2b79f5)>>>0;
      n=Math.imul(n^(n>>>15),n|1);
      n^=n+Math.imul(n^(n>>>7),n|61);
      return lo+Math.floor(((n^(n>>>14))>>>0)/4294967296*(hi-lo+1));
    }
    const formation = layout.formation = expedition
      ? ['east','east','east','south','north','ambush','ambush','west'][layout.seed%8]
      : 'east';
    const vertical = formation==='south'||formation==='north';
    // Leave a path around each block, even on the short axis of the field.
    const skip=mission==='ruins'||random(0,2)===0?-1:random(0,2);
    if(formation==='ambush'){
      for(const x of [142,393]) {
        blocks.push({x,y:random(141,168),w:random(46,68),h:random(42,54)});
        blocks.push({x:x+random(-9,9),y:random(257,287),w:random(45,66),h:random(42,57)});
      }
    }else for(let i=0;i<3;i++){
      if(i===skip)continue;
      const w=random(44,72),h=random(40,58);
      if(vertical)blocks.push({x:random(98,140)+139*i,y:random(190,236),w,h});
      else blocks.push({x:random(219,322),y:random(112,122)+99*i-Math.floor(h/2),w,h});
    }
    function patch(list,n) {
      for(let i=0;i<n;i++){
        for(let tries=0;tries<60;tries++){
          const w=list===mud?random(75,113):random(72,100);
          const h=list===mud?random(46,72):random(40,66);
          const x=random(96,530-w),y=random(76,355-h);
          if([...blocks,...mud,...cover].some(r=>x<r.x+r.w+4&&x+w+4>r.x&&y<r.y+r.h+4&&y+h+4>r.y))continue;
          list.push({x,y,w,h});
          break;
        }
      }
    }
    patch(mud,mission==='canal'?2:1);
    patch(cover,mission==='pass'||mission==='citadel'?2:1);

    if(vertical){
      const y=stance==='front'?158:stance==='rear'?112:133;
      starts.leon={x:random(188,258),y};
      starts.vet={x:random(317,378),y:random(122,155)};
      starts.g1={x:random(214,279),y:random(320,350)};
      starts.g2={x:random(347,400),y:random(323,356)};
      starts.g3={x:random(0,1)?random(62,124):random(466,530),y:random(315,359)};
      if(formation==='north')for(const p of Object.values(starts))p.y=472-p.y;
      return layout;
    }
    if(formation==='ambush'){
      const x=stance==='front'?246:stance==='rear'?321:278;
      starts.leon={x,y:random(167,198)};
      starts.vet={x:random(296,357),y:random(257,284)};
      starts.g1={x:random(46,98),y:random(177,257)};
      starts.g2={x:random(506,548),y:random(122,178)};
      starts.g3={x:random(501,551),y:random(266,346)};
      return layout;
    }
    const flip=random(0,1);
    function place(id,x,y) { starts[id]={x,y:flip?430-y:y}; }
    place('leon',stance==='front'?random(177,195):stance==='rear'?random(48,76):random(98,130),random(176,235));
    place('vet',random(124,177),random(82,127));
    if(!expedition)place('herb',random(42,83),random(284,316));
    place('g1',random(412,470),random(103,170));
    place('g2',random(493,552),random(221,270));
    // A flanker can enter on the southern lane, including behind the vanguard.
    const flank=random(0,3);
    place('g3',flank===0?random(150,194):flank===1?random(221,365):random(414,498),random(358,369));
    if(expedition){
      for(const p of Object.values(starts))p.y=Math.max(110,p.y);
      if(blocks.some(r=>inside(starts.g3,r,15)))starts.g3.x=random(149,189);
      if(formation==='west'){
        for(const p of Object.values(starts))p.x=600-p.x;
        for(const r of [...blocks,...mud,...cover])r.x=600-r.x-r.w;
      }
    }
    return layout;
  }

  // Parametric segment vs. rectangle clipping. Visibility uses actual scenery,
  // while movement leaves room for a unit's footprint around each obstacle.
  function crossed(a,b,r,pad) {
    let lo=0,hi=1;
    for(const k of ['x','y']){
      const d=b[k]-a[k],min=r[k]-pad,max=r[k]+(k==='x'?r.w:r.h)+pad;
      if(!d){if(a[k]<min||a[k]>max)return false;continue}
      const t=(min-a[k])/d,v=(max-a[k])/d;
      lo=Math.max(lo,Math.min(t,v));hi=Math.min(hi,Math.max(t,v));
      if(lo>hi)return false;
    }
    return true;
  }
  function battlefield(seed,mission,stance,expedition){
    const width=2400,height=1600,blocks=[],mud=[],cover=[],landmarks=[],starts={};
    let state=seed>>>0;
    function int(lo,hi){
      let z=state=(state+0x6d2b79f5)>>>0;
      z=Math.imul(z^z>>>15,z|1);
      z^=z+Math.imul(z^z>>>7,z|61);
      return lo+Math.floor(((z^z>>>14)>>>0)/4294967296*(hi-lo+1));
    }
    const formation=['east','south','ambush','west','north','east','west','ambush'][int(0,7)];
    for(let j=0;j<3;j++)for(let i=0;i<4;i++){
      landmarks.push({x:300+i*600+int(-110,110),y:270+530*j+int(-75,75)});
    }
    const vertical=formation==='north'||formation==='south';
    const reverse=formation==='north'||formation==='west';
    const ambush=formation==='ambush';
    const across=vertical?width:height, along=vertical?height:width;
    const lane=int(385,across-385), side=int(0,1)?1:-1;
    const home=ambush?1200:int(190,310);
    function spawn(id,depth,offset){
      const a=reverse?along-depth:depth,b=lane+offset;
      starts[id]=vertical?{x:b,y:a}:{x:a,y:b};
    }
    // Reserve all three starting stances before placing any terrain.
    spawn('leon',home+(stance==='front'?85:stance==='rear'?-72:0),0);
    spawn('vet',home+68,-side*96);
    if(!expedition)spawn('herb',home-70,side*92);
    if(ambush){
      spawn('g1',int(250,420),-side*int(80,240));
      spawn('g2',int(2090,2240),int(-230,230));
      spawn('g3',int(1700,1900),side*int(240,330));
    }else{
      spawn('g1',int(Math.round(along*.60),Math.round(along*.68)),-side*int(140,290));
      spawn('g2',along-int(125,255),int(-265,265));
      spawn('g3',home+int(560,810),side*int(210,330));
    }
    const reserved=Object.values(starts).filter(p=>p!==starts.leon);
    reserved.push(vertical?{x:lane,y:reverse?along-home:home}:{x:reverse?along-home:home,y:lane});
    const overlaps=(a,b,margin)=>a.x<b.x+b.w+margin&&a.x+a.w+margin>b.x&&a.y<b.y+b.h+margin&&a.y+a.h+margin>b.y;
    // Independent rectangles leave multiple corridors, including around the outer walls.
    const features=[];
    function scatter(list,count){
      const wall=list===blocks;
      for(let tries=0;list.length<count&&tries<1200;tries++){
        const upright=int(0,2)===0;
        const long=wall?int(85,177):int(92,173),short=wall?int(47,81):int(58,103);
        const w=upright?short:long,h=upright?long:short;
        const r={x:int(117,width-w-117),y:int(135,height-h-113),w,h};
        if(features.some(b=>overlaps(r,b,wall?79:12)))continue;
        if(wall&&(reserved.some(p=>inside(p,r,123))||landmarks.some(p=>inside(p,r,94))))continue;
        if(!wall&&(reserved.some(p=>inside(p,r,22))||landmarks.some(p=>inside(p,r,65))))continue;
        list.push(r);features.push(r);
      }
    }
    scatter(blocks,int(34,mission==='ruins'?47:42));
    scatter(mud,int(10,mission==='canal'?23:16));
    scatter(cover,int(13,mission==='pass'?26:20));
    return {seed:seed>>>0,width,height,formation,starts,blocks,mud,cover,landmarks};
  }

  // Wide arenas use a sparse visibility graph. Only expand corners actually visited
  // by an A* search. Reuse a route while its moving target stays near the endpoint.
  function fieldNavigation(map){
    const {blocks,width,height}=map;
    const bounded=p=>p.x>=32&&p.x<=width-32&&p.y>=62&&p.y<=height-32;
    const walkable=p=>bounded(p)&&!blocks.some(b=>inside(p,b,10));
    function wallDistance(p){
      let d=Math.min(p.x-32,width-32-p.x,p.y-62,height-32-p.y);
      for(const b of blocks){
        const dx=Math.max(b.x-p.x,p.x-b.x-b.w,0);
        const dy=Math.max(b.y-p.y,p.y-b.y-b.h,0);
        if(dx<d&&dy<d)d=Math.min(d,Math.sqrt(dx*dx+dy*dy));
      }
      return d;
    }
    function clear(a,b,pad=0){
      const left=Math.min(a.x,b.x)-pad, right=Math.max(a.x,b.x)+pad;
      const top=Math.min(a.y,b.y)-pad, bottom=Math.max(a.y,b.y)+pad;
      for(const r of blocks){
        if(r.x>right||r.y>bottom||r.x+r.w<left||r.y+r.h<top)continue;
        if(crossed(a,b,r,pad))return false;
      }
      return true;
    }
    const corners=[];
    for(const b of blocks){
      for(const x of [b.x-28,b.x+b.w+28])for(const y of [b.y-28,b.y+b.h+28]){
        corners.push({x,y,index:corners.length});
      }
    }
    function links(a){
      if(a.links)return a.links;
      const edges=[];
      for(const p of corners){
        if(p===a)continue;
        const d=distance(a,p);
        if(d<=590&&clear(a,p,16))edges.push({p,d});
      }
      if(a.index!==undefined)a.links=edges;
      return edges;
    }
    function path(a,b){
      const frontier=[],cost=new Float64Array(corners.length).fill(Infinity);
      function push(p,parent,g){
        if(g>=cost[p.index])return;
        cost[p.index]=g;
        frontier.push({p,parent,g,f:g+distance(p,b)});
      }
      for(const p of corners)if(clear(a,p,10))push(p,null,distance(a,p));
      while(frontier.length){
        let i=0;
        for(let j=1;j<frontier.length;j++)if(frontier[j].f<frontier[i].f)i=j;
        const current=frontier[i];
        frontier[i]=frontier.at(-1);frontier.pop();
        if(current.g>cost[current.p.index])continue;
        if(clear(current.p,b,10)){
          const steps=[];
          for(let n=current;n;n=n.parent)steps.unshift({x:n.p.x,y:n.p.y});
          return steps;
        }
        for(const {p,d} of links(current.p))push(p,current,current.g+d);
      }
      return [];
    }
    const paths=new WeakMap();
    function waypoint(a,b){
      if(clear(a,b,10))return b;
      let route=paths.get(a);
      if(!route||distance(route,b)>64||!route.steps.length||!clear(a,route.steps[0],10)){
        route={x:b.x,y:b.y,steps:path(a,b)};
        paths.set(a,route);
      }
      const steps=route.steps;
      while(steps.length>1&&clear(a,steps[1],13))steps.shift();
      if(steps.length===1&&distance(steps[0],a)<5){
        if(clear(a,b,10))return b;
        steps.splice(0,1,...path(a,b));
      }
      return steps[0]||b;
    }
    const steering=new WeakMap();
    function move(u,destination,amount,units,forced=false){
      const target=forced?destination:waypoint(u,destination);
      const d=distance(u,target);
      if(!Number.isFinite(d)||d<.001)return 0;
      const angle=Math.atan2(target.y-u.y,target.x-u.x)+(amount<0?Math.PI:0);
      const sign=steering.get(u)||1;
      const turns=forced?[0]:[0,.45*sign,-.45*sign,.88*sign,-.88*sign,1.28*sign,1.6*sign,-1.28*sign,-1.6*sign,2*sign,-2*sign];
      // Probe ahead when passing another fighter to avoid turning back every tick.
      let remaining=forced?Math.abs(amount):Math.min(d,Math.abs(amount)),moved=0;
      while(remaining>.001){
        const step=Math.min(forced?3:14,remaining);
        let next=null,score=-Infinity,turn=0;
        for(const delta of turns){
          const dx=Math.cos(angle+delta),dy=Math.sin(angle+delta);
          const p={x:u.x+dx*step,y:u.y+dy*step};
          if(!bounded(p)||!clear(u,p,10))continue;
          let valid=true,penalty=0;
          for(const v of units){
            if(v===u||v.hp<=0)continue;
            const vx=v.x-p.x,vy=v.y-p.y;
            if(vx*vx+vy*vy<29*29){valid=false;break}
            if(vx*vx+vy*vy<50*50&&(vx-15*dx)**2+(vy-15*dy)**2<29*29)penalty+=.94;
          }
          if(!valid)continue;
          const value=Math.cos(delta)-penalty-(sign*delta<0?.11:0);
          if(value>score){next=p;turn=delta;score=value}
          if(value===1)break;
        }
        if(!next)break;
        if(turn)steering.set(u,Math.sign(turn));
        u.x=next.x;u.y=next.y;
        moved+=step;remaining-=step;
      }
      return moved;
    }
    return {clear,walkable,wallDistance,move,waypoint,
      mud:p=>map.mud.some(b=>inside(p,b)),cover:p=>map.cover.some(b=>inside(p,b))};
  }
  function navigation(layout){
    if(layout.width>600)return fieldNavigation(layout);
    const clear=(a,b,pad=0)=>!layout.blocks.some(r=>crossed(a,b,r,pad));
    const corners=[];
    for(const r of layout.blocks){
      for(const x of [r.x-10,r.x+r.w+10])for(const y of [r.y-10,r.y+r.h+10])corners.push({x,y});
    }
    // All-pairs shortest distances between the (at most 12) static corners.
    const paths=corners.map(a=>corners.map(b=>clear(a,b,8)?distance(a,b):Infinity));
    for(const [k,from] of paths.entries())for(const row of paths)for(let j=0;j<row.length;j++){
      row[j]=Math.min(row[j],row[k]+from[j]);
    }
    function waypoint(a,b){
      if(clear(a,b,8))return b;
      const ends=corners.map(c=>clear(c,b,8)?distance(c,b):Infinity);
      let shortest=Infinity,step=null;
      for(const [i,c] of corners.entries()){
        const d=distance(a,c);
        if(d<.01||!clear(a,c,8))continue;
        for(let j=0;j<ends.length;j++){
          const len=d+paths[i][j]+ends[j];
          if(len<shortest){shortest=len;step=c}
        }
      }
      return step;
    }
    function open(u,p,units){
      return p.x>=30&&p.x<=570&&p.y>=60&&p.y<=370&&clear(u,p,8)&&
        !units.some(v=>v!==u&&v.hp>0&&(v.x-p.x)**2+(v.y-p.y)**2<28**2);
    }
    // A collision with a moving unit can be negotiated to either side.
    // Forced displacement and charges stop at contact instead of sliding.
    function move(u,destination,amount,units,forced=false){
      const point=forced?destination:waypoint(u,destination);
      if(!point)return 0;
      const d=distance(u,point);
      if(d<.001)return 0;
      let length=forced?amount:Math.min(d,amount);
      const angle=Math.atan2(point.y-u.y,point.x-u.x);
      const direction=length<0?-1:1;
      let moved=0;
      while(Math.abs(length)>.001){
        const step=forced?Math.min(3,Math.abs(length))*direction:length;
        const turns=forced?[0]:[0,.47,-.47,.94,-.94,1.45,-1.45,1.81,-1.81];
        let ok=false;
        for(const turn of turns){
          const p={x:u.x+step*Math.cos(angle+turn),y:u.y+step*Math.sin(angle+turn)};
          if(!open(u,p,units))continue;
          Object.assign(u,p);
          moved+=Math.abs(step);
          ok=true;
          break;
        }
        if(!ok||!forced)break;
        length-=step;
      }
      return moved;
    }
    return {clear,waypoint,move,
      mud:p=>layout.mud.some(r=>inside(p,r)),
      cover:p=>layout.cover.some(r=>inside(p,r))};
  }

  return {generate,navigation};
})();
if(typeof module!=='undefined')module.exports=Arena;

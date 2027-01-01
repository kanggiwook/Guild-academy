// Foot positions in a 600 × 400 logical battlefield. The serializable layout is
// separate from the navigation cache, so previews and replays need only a seed.
const Arena = (() => {
  const distance = (a,b) => Math.hypot(b.x-a.x,b.y-a.y);
  const inside = (p,r,pad=0) => p.x >= r.x-pad && p.x <= r.x+r.w+pad &&
    p.y >= r.y-pad && p.y <= r.y+r.h+pad;
  function generate(seed,mission='canal',stance='standard',expedition=false) {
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
  function navigation(layout){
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

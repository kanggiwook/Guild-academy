// Build the second skill sheet with node tools/extra-icons.cjs after armory.cjs.
// The simulation determines the order, while each composition is bound to a skill.
const { PNG } = require('pngjs');
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const Engine = require('../engine.js');
const assets = name => path.join(__dirname, '../assets', name);
const atlas = PNG.sync.read(fs.readFileSync(assets('armory.png')));
const icons = new PNG({width:256, height:256});
const groups = Object.keys(Engine.initial());
// Weapon skin, bearing in degrees, focal point and symbol of the technique.
const design = {
  jab:[0,-17,14,16,'pierce'], overhead:[5,76,16,12,'strike'],
  knifeRush:[0,-34,17,14,'speed'], twinCut:[4,-45,17,15,'cross'],
  kidney:[2,12,13,16,'target'], ankle:[3,18,15,21,'low'],
  fade:[4,148,16,14,'vanish'], needleFan:[0,-75,16,14,'fan'],
  viper:[3,-28,17,15,'venom'], cutpurse:[5,40,15,15,'twinkle'],
  stiletto:[0,-13,14,16,'triple'], sidestep:[1,-42,12,15,'hook'],
  nightfall:[6,119,17,14,'moon'], vendetta:[7,-124,16,16,'fire'],
  chop:[0,43,15,15,'strike'], crescent:[1,-29,16,16,'moon'],
  beard:[2,-3,13,14,'hook'], cyclone:[5,27,15,15,'spiral'],
  sunder:[7,84,16,15,'crack'], hew:[3,-46,16,16,'sever'],
  wildFury:[2,-43,19,16,'cross'], stump:[0,14,15,18,'low'],
  splitRock:[6,121,16,13,'rock'], axeGuard:[4,-66,17,16,'wall'],
  redArc:[2,22,15,14,'fire'], timber:[5,-13,16,16,'speed'],
  slam:[0,53,16,15,'strike'], tremor:[3,134,17,12,'shock'],
  mallet:[5,79,17,12,'fall'], anvil:[2,34,16,16,'rock'],
  quakeRing:[7,92,16,15,'spiral'], rattle:[6,-49,17,15,'bolt'],
  drive:[4,152,17,14,'crack'], ram:[0,-5,16,15,'speed'],
  blacksmith:[2,-32,16,16,'fire'], upheaval:[3,-122,16,16,'lift'],
  bell:[5,-86,16,14,'echo'], crusher:[7,114,16,16,'sever'],
  bash:[0,19,17,16,'speed'], bulwark:[2,0,16,15,'wall'],
  intercept:[3,-27,14,15,'lift'], provoke:[7,0,16,17,'fire'],
  reboundGuard:[1,-17,14,16,'hook'], shieldWall:[6,0,16,16,'guard'],
  shieldRush:[4,24,18,15,'pierce'], rim:[7,-33,15,14,'sever'],
  refuge:[5,0,16,16,'heal'], ironLine:[2,6,17,16,'triple'],
  buckler:[1,0,16,16,'spiral'], lastStand:[0,-7,16,15,'wings'],
  staffJab:[0,-16,15,15,'pierce'], poleSweep:[3,11,15,19,'low'],
  vault:[6,-70,15,15,'lift'], willow:[3,-22,15,17,'hook'],
  windmill:[4,40,16,16,'spiral'], staffLock:[1,18,16,14,'target'],
  warding:[5,-110,16,16,'wall'], pressure:[2,24,14,15,'bolt'],
  resonance:[1,-45,16,16,'echo'], flow:[4,-19,14,16,'triple'],
  focusStaff:[7,-90,16,15,'twinkle'], moonStaff:[6,-44,16,16,'moon']
};
const shape = {
  sword:[96,.50], dagger:[90,.62], axe:[102,.49],
  hammer:[104,.49], shield:[80,.47], staff:[101,.42]
};
const {cos,sin,PI,hypot,round}=Math;
const WHITE=[255,253,237], BLACK=[9,13,29];
const mix=(a,b,t)=>a.map((v,i)=>round(v+(b[i]-v)*t));
const rgb=hex=>Array.from(Buffer.from(hex.slice(1),'hex'));
function paint(skill,i){
  const [variant,bearing,cx,cy,sign]=design[skill.id];
  const color=rgb(skill.hue), deep=mix(BLACK,color,.48), hot=mix(color,WHITE,.82);
  const px=[];
  const light=new Float32Array(1024);
  const key=(x,y)=>32*y+x;
  const set=(x,y,c,glow=0)=>{
    x=round(x);y=round(y);
    if(x<1||y<1||x>=31||y>=31)return;
    px[key(x,y)]=c;
    if(!glow)return;
    for(let dy=-4;dy<=4;dy++)for(let dx=-4;dx<=4;dx++){
      if(x+dx<0||x+dx>=32||y+dy<0||y+dy>=32)continue;
      const q=key(x+dx,y+dy);
      light[q]=Math.max(light[q],glow*Math.exp(-.16*(dx*dx+dy*dy)));
    }
  };
  function beam(ax,ay,bx,by,c=color,w=1){
    const n=Math.max(1,Math.ceil(hypot(ax-bx,ay-by)));
    for(let j=0;j<=n;j++){
      const u=j/n;
      for(let k=0;k<w;k++)set(ax+(bx-ax)*u,ay+(by-ay)*u+k,c,.57);
    }
  }
  function spark(x,y,r){
    beam(x-r,y,x+r,y,color);
    beam(x,y-r,x,y+r,color);
    beam(x-r*.53,y,x+r*.53,y,hot);
    beam(x,y-r*.66,x,y+r*.66,hot);
    set(x,y,WHITE,1);
  }
  function wave(x,y,w,h,a,b){
    for(let j=0;j<=55;j++){
      const t=j/55,m=sin(t*PI),q=a+t*(b-a);
      set(x+w*cos(q),y+h*sin(q),color,.55);
      if(m>.25)set(x+(w-1)*cos(q),y+(h-1)*sin(q),hot,.9);
      if(m>.75)set(x+(w-2)*cos(q),y+(h-2)*sin(q),WHITE,.8);
    }
  }
  // Sample in the original atlas on a rotated grid. A close-up of the socket
  // and head keeps long weapons readable even at their smallest menu size.
  function weapon(angle,x0,y0,size=1,ghost=false){
    const [origin,ratio]=shape[skill.group],scale=ratio*size;
    const a=angle*PI/180;
    for(let y=2;y<30;y++)for(let x=2;x<30;x++){
      const dx=(x-x0)/scale,dy=(y-y0)/scale;
      const u=round(origin+dx*cos(a)+dy*sin(a)),v=round(56+dy*cos(a)-dx*sin(a));
      if(u<0||v<0||u>=160||v>=112)continue;
      const at=4*((groups.indexOf(skill.group)*112+v)*atlas.width+160*variant+u);
      const [r,g,b,alpha]=atlas.data.subarray(at,at+4);
      if(!alpha)continue;
      const intensity=Math.max(r,g,b);
      const c=intensity<48?BLACK:mix([r,g,b],WHITE,.08+.24*intensity/255);
      set(x,y,ghost?mix(deep,c,.5):c,intensity>80?.4:0);
    }
  }
  switch(sign){
    case 'speed':
    case 'triple':
    case 'pierce':
      for(let j=-1;j<=1;j++){
        const y=17+j*(sign==='triple'?8:5);
        const h=sign==='speed'?-9:sign==='triple'?-4:0;
        beam(3,y-h*.5,25,y+h*.5,color);
        beam(9,y-h*.25,21,y+h*.3,hot);
      }
      break;
    case 'cross': weapon(180-bearing,30-cx,cy,.95,true);break;
    case 'fan':
      weapon(-135,10,16,.85,true);
      weapon(-26,20,18,.85,true);
      break;
    case 'low':
      wave(15,17,14,9,.2,2.96);
      wave(14,20,12,9,.3,2.3);
      break;
    case 'vanish':
      for(let j=0;j<4;j++)beam(4+j*3,26,14+j*4,4,j%2?color:deep);
      break;
    case 'venom':
      for(const x of [8,15,23])wave(x,9+x%4,4,4,0,PI*1.85);
      break;
    case 'target':
      wave(19,16,10,10,0,2*PI);
      beam(19,3,19,29); beam(6,16,29,16);
      break;
    case 'moon':
      wave(16,16,13,13,-1.2,3.4);
      wave(17,14,10,10,-.4,2.2);
      break;
    case 'hook':
      wave(18,15,11,12,-2.1,2.4);
      beam(12,23,10,29,hot);beam(12,23,18,26,hot);
      break;
    case 'spiral':
      wave(16,16,13,12,0,2.8);
      wave(16,16,13,12,PI,6.0);
      wave(16,16,10,7,-2,3);
      break;
    case 'fall':
    case 'strike':
      for(const x of [8,15,23]){
        beam(x,4,x+3,22,color);beam(x+1,6,x+3,18,hot);
      }
      wave(16,24,13,3,0,6.28);
      break;
    case 'rock':
    case 'crack':
      for(const s of [-1,1]){
        beam(16,23,16+6*s,20,hot);beam(16+6*s,20,16+8*s,23);
        beam(16+8*s,23,16+13*s,17,hot);beam(16,23,16+10*s,28);
      }
      break;
    case 'echo':
    case 'shock':
      for(let j=0;j<3;j++)wave(16,sign==='echo'?16:22,13-3*j,(sign==='echo'?13:6)-j*2,0,2*PI);
      break;
    case 'fire':
    case 'wings':
      for(const s of [1,-1]){
        for(let j=0;j<3;j++){
          const x=16+s*(8+j*2);
          beam(x,20+j*2,x-s*(j+5),26,color);
          beam(x,20+j*2,x+s*2,6+j*4,hot);
          if(sign==='fire')beam(x+1,6+j*4,x-s*3,12+j*4,color);
        }
      }
      break;
    case 'guard':
      weapon(-15,8,16,.8,true);weapon(15,24,16,.8,true);
      break;
    case 'wall':
    case 'heal':
      wave(16,16,13,13,PI*.82,2.18*PI);
      beam(4,22,4,27);beam(28,22,28,27);beam(4,27,28,27);
      break;
    case 'sever':
      wave(12,17,15,12,-2,.9);
      beam(4,27,28,5,WHITE);
      break;
    case 'bolt':
      for(let j=0;j<2;j++){
        const x=11+16*j;
        beam(x,4,x-6,16);beam(x-6,16,x,13,hot);beam(x,13,x-5,26,hot);
      }
      break;
    case 'lift':
      for(let j=0;j<3;j++){
        beam(4,13+j*7,16,4+j*7,color);beam(16,4+j*7,28,13+j*7,hot);
      }
      break;
    case 'twinkle': spark(6,9,4); spark(25,21,4);break;
    default:throw Error(sign);
  }
  weapon(bearing,cx,cy);
  if(sign==='heal'){
    beam(10,15,22,15,WHITE,3);
    beam(15,10,15,22,WHITE);beam(16,10,16,22,WHITE);beam(17,10,17,22,WHITE);
  }
  const a=bearing*PI/180;
  if(['strike','fall','rock','crack'].includes(sign))spark(16,23,5);
  else if(['pierce','target','speed'].includes(sign))spark(26,14,4);
  else spark(cx+8*cos(a)-2*sin(a),cy+8*sin(a)+2*cos(a),3);
  for(let j=0;j<13;j++){
    const x=3+(i*17+j*13)%26,y=3+(i*11+j*j*5)%26;
    if(!px[key(x,y)])set(x,y,j%3?deep:color,.23);
  }
  // Four stepped brackets share a border with the first catalog.
  for(const dx of [-1,1])for(const dy of [-1,1]){
    const x=dx===1?1:30,y=dy===1?1:30;
    for(let j=1;j<=5;j++){
      set(x+j*dx,y,j===1?color:deep);
      set(x,y+j*dy,j===1?color:deep);
    }
    set(x+dx,y+dy,hot);set(x+2*dx,y+2*dy,deep);
  }
  for(let y=0;y<32;y++)for(let x=0;x<32;x++){
    const k=key(x,y),r=Math.max(0,1-hypot(x-16,y-16)/18);
    const ground=mix(BLACK,deep,.45*r);
    const c=px[k]||mix(ground,color,light[k]*.66);
    const out=4*((32*(i>>3)+y)*256+32*(i%8)+x);
    icons.data.set([...c,255],out);
  }
}
const skills=Engine.skills.slice(168);
assert.equal(skills.length,Object.keys(design).length);
skills.forEach(paint);
fs.writeFileSync(assets('extra-icons.png'),PNG.sync.write(icons));

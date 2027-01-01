// Cached pixel scenery for the three later exams. Unit and projectile coordinates stay fixed.
const terrain=new Map();
function landscape(mission){
  const canvas=document.createElement('canvas');
  canvas.width=480;canvas.height=270;
  const c=canvas.getContext('2d');
  const snow=mission==='citadel',autumn=mission==='pass';
  let seed=72;
  const rnd=n=>{seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed%n};
  const box=(x,y,w,h,fill)=>{c.fillStyle=fill;c.fillRect(Math.round(x),Math.round(y),w,h)};
  const sky=snow?['#152d50','#365073','#698db1']:autumn?['#55364d','#9b5052','#eda868']:['#141631','#333066','#9868aa'];
  for(let i=0;i<3;i++)box(0,i*32,480,38,sky[i]);
  for(let i=0;i<96;i++)box(rnd(480),rnd(62),1+rnd(2),1,'#fff4c499');
  for(let y=-16;y<=16;y++){
    const w=Math.round(Math.sqrt(256-y*y));
    box(338-w,41+y,w*2,1,autumn?'#ffdf89':'#e4edff');
  }
  for(let layer=0;layer<3;layer++){
    let y=38+layer*18;
    for(let x=0;x<480;x+=3){
      y=Math.min(81+layer*12,Math.max(20+layer*20,y+rnd(9)-4));
      box(x,y,3,110-y,['#21284252','#191c39a8','#111731'][layer]);
    }
  }
  const wall=snow?['#202944','#354866','#4c6381','#89aec7']:autumn?['#321f2b','#51313a','#72483c','#bd7643']:['#201e37','#393052','#4e4167','#a984ba'];
  const stone=(x,y,w,h)=>{
    box(x,y,w,h,wall[0]);box(x+1,y+1,w-2,h-3,wall[1+rnd(2)]);
    box(x+1,y+1,w-3,1,wall[3]);
    for(let i=0;i<6;i++)box(x+2+rnd(w-5),y+3+rnd(h-6),2,1,wall[0]+'77');
  };
  if(autumn){
    for(let x=-16;x<500;x+=14){
      const y=45+rnd(35);
      box(x,y,4,76,'#2b1b2b');
      for(let i=0;i<35;i++)box(x+rnd(34)-18,y+rnd(30)-18,4+rnd(10),4+rnd(6),['#512137','#762b35','#a6442f','#ce5f2d','#eda146'][rnd(5)]);
    }
  }else for(const x of [16,100,192,270,386,456]){
    const top=20+rnd(31);
    for(let y=top;y<112;y+=12)stone(x-10,y,22,13);
    stone(x-16,top-8,34,10);stone(x-14,88,30,14);
    box(x-5,top+2,11,36,snow?'#2959a2':'#713e93');
    box(x,top+8,1,20,'#ffdc9c');box(x-3,top+14,7,2,'#ffdc9c');
    if(snow)box(x-16,top-10,34,4,'#d4e9ff');
  }
  for(let i=0;i<2;i++)for(let x=-18*i;x<480;x+=36)stone(x,84+12*i,36,12);
  if(snow)for(let x=0;x<480;x+=6)box(x,82,6,2+rnd(5),'#c6e5f9');
  box(0,108,480,162,wall[0]);
  for(let row=0;row<10;row++)for(let x=-(row%2)*23;x<480;x+=46)stone(x,108+row*14,46,14);
  box(0,108,480,142,'#080f2080');
  for(let x=-10;x<480;x+=32)stone(x,239,32,18);
  for(let i=0;i<400;i++){
    const y=rnd(2)?103+rnd(11):232+rnd(18);
    box(rnd(480),y,2+rnd(6),2,snow?'#dceeff9e':autumn?'#e38946ad':'#ba86f57a');
  }
  if(!autumn)for(let i=0;i<4;i++){
    const x=68+i*114;
    for(let j=-12;j<=12;j++){
      const w=6-Math.abs(j)/2;
      box(x-w,82+j,Math.ceil(w*2),1,snow?'#38d3ff':'#ce6bff');
      box(x,82+j,1,1,'#fff1ff');
    }
  }
  return canvas;
}
function seasonField(c,mission,time){
  if(!terrain.has(mission))terrain.set(mission,landscape(mission));
  c.drawImage(terrain.get(mission),0,0);
  for(let i=0;i<54;i++){
    const y=(47*i+time*(.009+i%4*.003))%270;
    const x=(i*123+time*.011+Math.sin(y*.05)*6)%480;
    rect(x,y,mission==='pass'?3:1,2,mission==='citadel'?'#ebfcffd0':mission==='pass'?'#f8a447bb':'#febffab0');
  }
}

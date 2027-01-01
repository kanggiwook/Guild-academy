// Rebuild with node tools/armory.cjs (requires pngjs). The grip is the pivot.
// Cells are in game pixels. No interpolation, texturing or sprite dependencies.
const { PNG } = require('pngjs');
const { writeFileSync } = require('node:fs');
const { join } = require('node:path');
const assert = require('node:assert/strict');
const W=160, H=112;
const atlas = new PNG({ width:8*W, height:9*H });
const ink=0x190f24, white=0xfffff8;
const gold=[0x683036,0xad5324,0xef8e2b,0xffc558,0xfff2a5];
const wood=[0x402036,0x683039,0x984834,0xc87542,0xffb060];
const leather=[0x291529,0x482238,0x774032,0xa7613c,0xeb9b62];
const steel=[0x3a3059,0x665985,0x9991bf,0xd5cff5,0xfefbff];
const themes=[
  // Dark bevel to cutting edge, inlay, handle
  [steel, gold, wood],
  [[0x213457,0x175681,0x1c97be,0x69f8ef,0xe0ffff],steel,[0x1b223d,0x313254,0x255478,0x337e91,0x61c4cb]],
  [[0x4e1437,0x932044,0xe52a41,0xff6342,0xffdc85],gold,[0x39132d,0x5a1633,0x991e36,0xd33932,0xfb7d41]],
  [[0x1e3245,0x1e5c5a,0x259b67,0xa7e957,0xfaffcf],gold,[0x232237,0x313933,0x47603a,0x89903e,0xc8da64]],
  [[0x241544,0x503277,0x9242bc,0xd880fd,0xffdcff],steel,[0x241534,0x3c204d,0x5a3272,0x845aa0,0xb993cd]],
  [[0x713037,0xb35229,0xee9a28,0xffda59,0xffffc2],gold,[0x352546,0x654361,0xa57063,0xe2b878,0xffe5a2]],
  [[0x22265c,0x3453ac,0x558fea,0x74e9ff,0xebffff],steel,[0x201e3a,0x2a315d,0x374a83,0x6376bc,0xacbdff]],
  [[0x43122c,0x92133a,0xdf3216,0xff892c,0xffff81],gold,[0x160f25,0x30243c,0x4a3651,0x71536a,0xb77569]]
];
let cell, blade, trim, shaft, index;
// Each routine has its own local coordinate system through mirrored y values.
function dot(c,x,y) {
  assert(Number.isInteger(x)&&Number.isInteger(y)&&x>0&&x<W-1&&y>0&&y<H-1);
  cell[y*W+x]=c;
}
function box(c,x,y,r,b) {
  for(let j=y;j<=b;j++) for(let i=x;i<=r;i++) dot(c,i,j);
}
function line(c,x,y,...path) {
  for(let i=0;i<path.length;i+=2) {
    const X=path[i], Y=path[i+1], n=Math.max(Math.abs(X-x),Math.abs(Y-y));
    for(let a=0;a<n;a++) dot(c,Math.round(x+(X-x)*a/n),Math.round(y+(Y-y)*a/n));
    dot(c,X,Y);
    x=X; y=Y;
  }
}
function poly(c,...path) {
  const ys=path.filter((_,i)=>i%2);
  for(let y=Math.min(...ys);y<=Math.max(...ys);y++) {
    const cuts=[];
    for(let i=0;i<path.length;i+=2) {
      const j=(i+2)%path.length;
      const a=path[i+1], b=path[j+1];
      if((a<=y && y<b)||(b<=y && y<a))
        cuts.push(path[i]+(path[j]-path[i])*(y-a)/(b-a));
    }
    cuts.sort((a,b)=>a-b);
    for(let i=0;i<cuts.length;i+=2) box(c,Math.ceil(cuts[i]),y,Math.floor(cuts[i+1]),y);
  }
  line(c,...path,path[0],path[1]);
}
function gem(x,y,n=3,face=blade,frame=trim) {
  for(let j=-n;j<=n;j++) {
    const span=n-Math.abs(j);
    box(j<0?frame[3]:frame[1],x-span,y+j,x+span,y+j);
    if(span>0) box(face[j<0?3:j===0?2:1],x-span+1,y+j,x+span-1,y+j);
  }
  dot(white,x-1,y);
  dot(face[4],x,y-1);
}
function band(x,n=3,y=56,r=3,p=trim) {
  box(p[0],x,y-r,x+n-1,y+r);
  box(p[2],x,y-r,x+n-2,y+r-1);
  box(p[4],x,y-r,x+n-2,y-r+1);
  dot(p[3],x,y);
}
function grip() {
  box(leather[0],68,54,88,58);
  box(leather[2],68,54,88,56);
  for(let i=70;i<=84;i+=3) {
    line(leather[1],i,54,i-2,57);
    dot(leather[4],i+1,54);
  }
  band(70,2,56,2);
  band(84,3,56,3);
}
function sword() {
  grip();
  const [d,m,b,h,f]=blade;
  switch(index) {
    case 0: // Straight sword, silver bevels and a gilt rain guard
      poly(steel[0],87,52,116,52,125,56,116,60,87,60);
      poly(steel[2],89,52,116,52,125,56,90,56);
      poly(steel[3],90,52,115,52,124,56,90,54);
      line(white,90,52,116,52,125,56);
      poly(steel[1],90,56,123,56,115,59,90,59);
      poly(steel[2],95,59,123,56,116,60,91,60);
      line(steel[3],94,60,116,60,124,56);
      line(steel[3],90,55,119,55,124,56);
      line(white,101,52,98,55);
      line(white,102,52,99,55);
      line(steel[2],102,56,99,59);
      line(white,111,52,109,54);
      line(steel[2],111,56,109,58);
      poly(gold[1],86,49,89,49,91,53,91,59,89,63,86,63,87,56);
      poly(gold[3],86,49,89,49,90,53,87,57);
      line(gold[4],86,49,89,49,90,52);
      line(gold[2],86,62,89,60,90,58);
      break;
    case 1: // Curved, forward-swept sabre
      poly(d,87,53,102,53,114,50,124,45,129,40,125,49,117,55,105,59,87,60);
      poly(m,90,55,111,52,125,46,114,55,101,58,90,59);
      poly(h,90,53,105,52,116,49,129,40,119,51,107,55,91,56);
      line(f,90,53,105,52,116,49,129,40);
      line(b,96,58,110,55,118,52,126,45);
      line(f,98,54,112,52,118,50);
      line(f,120,48,125,44);
      line(steel[2],70,58,74,64,83,66,89,62,91,58);
      line(steel[4],71,58,75,63,83,65,89,61);
      poly(m,83,47,88,49,93,56,88,63,88,57);
      line(h,84,48,88,50,92,56);
      break;
    case 2: // Bloodstone cleaver
      poly(steel[0],87,51,96,48,118,48,129,56,116,64,97,64,88,61);
      poly(m,92,53,98,49,118,49,127,56,116,61,94,61);
      poly(b,95,54,102,50,118,50,126,55,109,52);
      poly(h,94,51,98,48,118,48,128,55,116,51);
      line(f,96,49,118,48,127,54);
      poly(steel[2],93,61,117,61,127,57,116,64,97,64);
      line(steel[3],98,64,116,64,127,57);
      poly(steel[0],89,54,112,54,122,56,113,58,89,58);
      line(h,91,56,114,56);
      for(const x of [99,105,111]) line(b,x+1,54,x-1,56,x+1,58);
      break;
    case 3: // Leaf blade
      poly(d,87,53,98,51,109,48,118,50,128,56,118,62,109,64,98,61,87,59);
      poly(m,91,56,110,48,127,56,110,62);
      poly(b,94,55,109,49,118,50,125,55,108,53);
      line(h,94,53,109,49,117,50,127,56);
      line(f,99,51,109,48,117,50);
      line(b,99,60,110,63,119,61,126,57);
      line(gold[3],92,56,121,56);
      for(const s of [-1,1]) {
        line(gold[2],103,56,109,56+s*4);
        line(h,110,56,114,56+s*3);
        poly(m,86,56,82,56+s*6,83,56+s*11,89,56+s*6,92,56);
        line(h,83,56+s*10,87,56+s*5,87,56);
      }
      break;
    case 4: // Serrated twin edges
      for(const s of [-1,1]) {
        poly(d,88,56,92,56+s*7,105,56+s*10,101,56+s*6,113,56+s*8,111,56+s*4,128,56+s*4,121,56);
        poly(m,91,56,102,56+s*9,98,56+s*4,111,56+s*7,107,56+s*3,125,56+s*4,118,56);
        line(h,92,56+s*5,104,56+s*10,100,56+s*5,113,56+s*8,110,56+s*4,127,56+s*4);
        line(b,103,56+s*2,117,56+s*2);
      }
      line(f,90,56,120,56);
      break;
    case 5: // Rapier with a swept basket
      poly(steel[1],88,53,105,54,129,56,105,58,88,59);
      line(white,90,53,108,54,129,56);
      line(h,91,56,124,56);
      line(steel[3],92,58,112,57);
      for(const s of [-1,1]) {
        line(m,69,56,75,56+s*8,83,56+s*9,92,56+s*5,95,56);
        line(h,70,56,75,56+s*7,83,56+s*8,92,56+s*4);
        line(b,80,56+s*7,88,56+s*4,91,56);
        dot(f,82,56+s*8);
      }
      break;
    case 6: // Crystal edge
      poly(d,89,54,109,48,129,56,106,63,89,58);
      poly(b,91,54,109,48,127,56,108,58);
      poly(h,91,54,109,48,105,54);
      poly(f,109,48,128,56,113,53);
      poly(m,91,56,106,54,118,56,105,61);
      poly(h,98,59,106,63,127,56,106,60);
      line(white,91,56,105,55,126,56);
      for(const s of [-1,1]) {
        poly(m,86,56,91,56+s*7,103,56+s*10,97,56+s*5,91,56);
        line(h,90,56+s*6,103,56+s*10,96,56+s*5);
      }
      break;
    case 7: // Ember greatsword
      poly(shaft[0],87,50,98,47,117,50,129,56,118,63,99,64,88,61);
      poly(shaft[2],89,52,99,48,119,51,127,56,113,53,99,54);
      poly(m,91,57,102,53,107,56,114,54,126,56,99,60);
      line(h,91,56,102,54,107,57,116,55,128,56);
      line(b,93,62,101,64,118,62,128,56);
      line(h,96,49,100,47,118,50,128,56);
      for(const x of [98,108,118]) line(b,x,58,x+2,60,x-1,63);
      break;
  }
  if(index>=2 && index!==5) for(const s of [-1,1]) {
    poly(trim[0],85,56,87,56+s*6,94,56+s*11,92,56+s*5,94,56);
    line(trim[3],86,56,88,56+s*6,93,56+s*10);
    line(trim[2],89,56,92,56+s*5);
  }
  gem(88,56,index===0?3:4);
  gem(68,56,3);
}
function spear() {
  const [d,m,b,h,f]=blade;
  box(shaft[0],37,54,119,58);
  box(shaft[2],38,54,117,56);
  line(shaft[3],39,54,117,54);
  line(shaft[1],38,57,116,57);
  line(shaft[4],100,54,116,54);
  if(index) {
    for(let x=66;x<=94;x+=4) {
      line(leather[0],x+2,54,x,58);
      line(leather[3],x+3,54,x+2,56);
    }
    band(64,2,56,2);
    band(95,2,56,2);
    gem(40,56,4);
    band(44,2,56,2);
  } else {
    band(36,5);
    band(44,2,56,2);
  }
  // A tapered, faceted spearhead with a bright upper facet.
  function tip(x,y,length,width,color=blade) {
    const [base,shade,mid,gleam,edge]=color, end=x+length;
    const heel=x+Math.floor(length*.24), half=Math.floor(width/2);
    poly(base,x,y,heel,y-width,end,y,heel,y+width);
    poly(shade,x+1,y,heel,y+width-1,end,y);
    poly(mid,x,y,heel,y-width,end,y);
    poly(gleam,heel,y-width,heel+2,y-half,end,y);
    line(edge,heel,y-width,end,y);
    line(gleam,x,y,end-2,y);
    line(mid,heel,y+width,end,y);
  }
  switch(index) {
    case 0:
      band(107,4);
      band(113,5);
      tip(117,56,25,5);
      line(steel[3],119,56,123,52);
      break;
    case 1:
      for(const s of [-1,1]) {
        const Y=56+10*s;
        poly(d,108,56,114,Y,124,Y,122,Y-3*s,116,Y-3*s,112,56);
        line(h,111,56,115,Y-2*s,124,Y-2*s);
        tip(120,Y,17,3);
      }
      tip(112,56,30,4);
      break;
    case 2:
      for(let j=0;j<3;j++) {
        const Y=[66,72,74][j];
        const X=92+j*6;
        poly(m,116,56,111,66,X+6,Y-1,X,Y+2,X+3,Y-3,106,61);
        line(b,113,58,108,65,X+6,Y-2,X,Y+1);
        line(h,112,57,107,64,X+6,Y-2);
      }
      tip(112,56,30,6,steel);
      line(b,116,56,130,56);
      band(114,3,56,4);
      break;
    case 3:
      poly(d,113,55,116,46,110,41,126,43,133,50,126,58,120,68,107,72,113,64);
      poly(b,115,53,119,46,113,42,125,44,131,50);
      line(f,110,41,126,43,133,50);
      line(h,118,44,125,45,131,50);
      line(m,118,47,122,49,123,52);
      poly(m,115,59,127,58,119,67,109,71);
      line(h,107,72,120,68,128,59);
      line(b,111,69,118,66,124,59);
      line(f,109,71,118,68);
      tip(116,56,26,4,steel);
      gem(117,56,4);
      break;
    case 4:
      poly(d,110,55,115,47,130,43,141,37,138,47,132,55,122,60,111,61);
      poly(m,112,54,122,47,133,44,141,38,132,53,118,58);
      poly(b,114,53,120,47,134,43,141,37,132,48);
      line(f,115,47,130,43,141,37);
      line(h,112,61,122,60,132,55,140,42);
      line(f,137,42,129,50,117,55);
      line(b,118,58,130,54,137,45);
      poly(steel[1],109,56,117,61,126,62,118,66,111,63);
      line(steel[4],111,63,118,66,126,62);
      break;
    case 5:
      for(const s of [-1,1]) {
        for(let i=0;i<3;i++) {
          const X=100+i*5,Y=56+s*(8+i*3);
          poly(m,X,Y,116,56,122,56,114+i*4,Y-2*s);
          line(h,X,Y,114+i*4,Y-2*s,118,56);
          line(b,X+4,Y-s,115+i*3,56+s*3);
        }
      }
      for(const s of [-1,1]) {
        line(h,108,56+s*8,113,56+s*7,116,56+s*5);
        line(b,111,56+s*10,116,56+s*8,123,56+s*7);
        line(f,114,56+s*13,120,56+s*10);
      }
      tip(111,56,31,7);
      line(white,117,56,138,56);
      gem(115,56,4,steel,gold);
      break;
    case 6:
      for(const s of [-1,1]) {
        poly(d,109,56,117,56+s*9,135,56+s*13,124,56+s*5);
        poly(b,112,56,117,56+s*8,135,56+s*13,122,56+s*6);
        line(f,117,56+s*9,135,56+s*13);
      }
      tip(109,56,33,6);
      break;
    case 7:
      for(const s of [-1,1]) {
        poly(shaft[1],109,56,114,56+s*8,130,56+s*10,142,56+s*3,119,56+s*4,116,56);
        poly(m,113,56,115,56+s*7,130,56+s*9,141,56+s*3,124,56+s*6);
        line(h,117,56+s*5,129,56+s*7,142,56+s*3);
        line(b,116,56+s*8,130,56+s*10,140,56+s*4);
      }
      tip(110,56,19,3);
      break;
  }
  if(index) {
    band(103,2,56,2);
    band(108,4);
    gem(111,56,3);
  }
}
function bow(drawn=false) {
  const [d,m,b,h,f]=blade;
  const woodBow=index===0;
  // String endpoints align with the nocks. Arrows belong to the animation.
  const notch=[57,53,54,55,52,52,54,52][index];
  const nockY=[22,21,22,22,21,22,22,21][index];
  const center=drawn?38:notch;
  line(0x4c3648,notch-1,nockY,center-1,52,notch-1,H-nockY);
  line(0xf9dfb6,notch,nockY,center,52,notch,H-nockY);
  for(const sign of [-1,1]) {
    const y=height=>56+sign*height;
    function local(fn,c,...points) {
      fn(c,...points.map((v,i)=>i%2?y(v):v));
    }
    const stroke=(...args)=>local(line,...args);
    const fill=(...args)=>local(poly,...args);
    const limb=woodBow?wood:shaft;
    const n=56-nockY;
    fill(limb[0],78,0,78,7,75,17,69,24,61,29,notch,n,notch+3,n,72,29,80,20,83,10,82,0);
    fill(limb[2],79,0,78,12,74,21,68,26,notch+1,n,70,28,79,19,82,9,81,0);
    stroke(limb[3],81,0,82,9,79,19,70,28,notch+1,n);
    stroke(limb[4],81,10,78,19,69,28);
    switch(index) {
      case 0:
        stroke(wood[1],79,8,76,18,69,25,61,30);
        stroke(gold[3],82,10,80,17);
        stroke(gold[2],76,17,80,18);
        stroke(gold[4],76,18,80,19);
        break;
      case 1:
        fill(m,76,11,78,18,70,26,60,29,52,36,51,31,58,25,66,24);
        stroke(h,51,34,57,27,67,25,76,17);
        stroke(f,61,26,69,24,75,19);
        fill(b,80,8,87,12,77,24,81,15);
        stroke(h,81,9,87,12,78,22);
        break;
      case 2:
        fill(d,76,7,84,11,83,22,74,31,62,33,71,26,77,18);
        fill(b,79,11,83,16,80,24,70,31,75,25);
        stroke(h,81,11,82,20,77,26);
        stroke(f,81,12,79,19,74,25);
        stroke(b,77,17,75,21,69,26);
        stroke(f,73,30,80,24);
        fill(m,76,17,69,20,65,24,73,23);
        break;
      case 3:
        for(const [x,j] of [[79,10],[76,17],[70,24]]) {
          fill(d,x-3,j,x+6,j+1,x+5,j+10,x,j+8);
          fill(b,x-2,j,x+4,j+2,x+5,j+10,x,j+5);
          stroke(h,x-1,j,x+4,j+8);
          stroke(f,x+1,j+1,x+4,j+3);
        }
        stroke(h,73,18,64,25,57,27);
        break;
      case 4:
        fill(d,76,12,85,6,87,15,83,22,72,26,68,31,57,33,65,27);
        fill(m,78,12,84,8,82,20,73,24);
        stroke(h,84,8,85,15,81,21,72,24);
        stroke(b,81,13,81,17,78,20,73,22);
        stroke(f,82,13,81,16);
        stroke(b,76,14,70,22,59,28);
        for(let j=0;j<3;j++) {
          const x=78-j*6,t=16+j*5;
          fill(m,x,t,x-7,t-2,x-2,t+4);
          stroke(h,x-6,t-2,x,t);
        }
        break;
      case 5:
        for(let i=0;i<4;i++) {
          const x=81-i*5,v=8+i*6;
          fill(m,x-4,v,x+4,v,x+8,v+8,x,v+5);
          stroke(h,x-1,v,x+4,v+1,x+8,v+8);
          stroke(f,x+1,v,x+5,v+3);
        }
        stroke(b,78,10,76,18,65,27);
        stroke(f,80,9,77,17,69,24);
        break;
      case 6:
        for(let i=0;i<3;i++) {
          const x=77-i*7,v=7+i*8;
          fill(d,x,v,x+8,v+4,x+4,v+16,x-3,v+7);
          fill(b,x,v,x+7,v+4,x+4,v+16);
          stroke(f,x,v,x+7,v+4,x+4,v+16);
          stroke(h,x-2,v+6,x+4,v+14);
        }
        break;
      case 7:
        fill(shaft[1],77,9,89,7,82,22,71,31,58,38,62,29,78,19);
        fill(m,81,13,87,9,81,22,69,30,75,22);
        stroke(h,88,8,81,17,82,21,72,29);
        stroke(b,76,24,69,29,61,34);
        stroke(f,84,13,79,19,77,22);
        stroke(b,84,14,82,21,67,32,59,37);
        fill(shaft[3],71,22,67,29,55,32);
        stroke(h,77,17,69,22,59,29);
        break;
    }
    fill(trim[1],notch-1,n,notch+3,n-4,notch+7,n-3,notch+1,n+1);
    stroke(trim[4],notch,n,notch+4,n-2);
    if(!woodBow) gem(80,y(10),3);
    box(trim[0],76,y(7)-1,84,y(7)+1);
    box(trim[2],76,y(7)-1,83,y(7));
    dot(trim[4],82,y(7)-1);
  }
  box(leather[0],78,50,82,62);
  for(let j=51;j<=61;j+=3) {
    line(leather[2],78,j,82,j+1);
    line(leather[3],79,j-1,81,j);
  }
}
// The second and fourth points of each outline define the shoulders of a knife.
function dagger(){
  grip();
  const [d,m,b,h,f]=blade;
  const edges=[
    [87,52,96,52,108,56,97,60,87,60],
    [87,53,96,52,108,46,104,54,98,59,87,60],
    [87,52,93,50,103,53,110,56,102,60,96,58,94,61,87,60],
    [87,54,99,50,108,56,99,62,87,58],
    [87,53,92,52,97,54,101,51,110,51,107,56,100,56,95,60,87,59],
    [87,53,99,54,112,56,99,58,87,59],
    [87,51,94,54,99,52,109,56,98,60,94,58,87,61],
    [87,51,102,51,109,53,103,56,107,60,94,59,87,62]
  ][index];
  const [X,Y]=edges.slice(4,6);
  poly(d,...edges);
  poly(b,87,56,...edges.slice(0,6));
  line(f,...edges.slice(0,6));
  line(m,...edges.slice(4));
  line(h,88,56,96,55,X,Y);
  if(index===1)line(f,98,59,104,54,108,46);
  if(index===4||index===7)line(h,...edges.slice(4,10));
  for(const s of [-1,1]){
    const flare=[0,4,-3,3,-4,-5,2,4][index];
    poly(trim[1],85,56,86+flare,56+7*s,89,56+5*s,90,56);
    line(trim[3],86+flare,56+7*s,88,56+4*s,88,56);
    if(index===6||index===2)line(h,88,56+4*s,98,56+8*s);
    if(index===5)line(trim[2],86+flare,56+7*s,74,56+5*s,69,56);
  }
  gem(88,56,3);
  gem(69,56,2);
}
function haft(end){
  box(shaft[0],end,53,116,59);
  box(shaft[2],end,54,115,57);
  line(shaft[4],end,54,115,54);
  line(shaft[3],end+3,55,109,55);
  for(let i=69;i<89;i+=4) {
    line(leather[0],i+3,54,i,58);
    line(leather[3],i+4,54,i+1,58);
  }
  band(end,4,56,4);
  band(67,2);
  band(89,2);
  band(100,3,56,4);
  gem(end,56,3);
}
function axe(){
  haft(58);
  const [d,m,b,h,f]=blade;
  for(const s of [1,-1]) {
    const Y=n=>56+s*n;
    const edge=[16,17,18,16,16,19,17,18][index];
    const hook=[101,99,94,105,99,98,100,96][index];
    if(s<0&&[0,2,3,4].includes(index)) {
      const tip=[8,0,13,12,16][index];
      poly(d,107,54,111,Y(tip),115,Y(tip),119,54);
      poly(b,109,54,111,Y(tip),115,Y(tip),115,54);
      line(f,111,Y(tip),115,Y(tip),117,53);
      continue;
    }
    // Cutting edges flare from the central socket. The beard varies by forging.
    poly(d,106,56,104,Y(8),hook,Y(edge-3),112,Y(edge),123,Y(edge-2),126,Y(8),119,Y(6),117,56);
    poly(m,108,56,106,Y(9),hook+3,Y(edge-3),112,Y(edge-1),122,Y(edge-3),124,Y(8),115,Y(5));
    poly(b,110,Y(4),108,Y(10),hook+4,Y(edge-4),115,Y(edge-5),121,Y(9));
    poly(h,hook,Y(edge-3),111,Y(edge-3),121,Y(edge-5),126,Y(8),123,Y(edge-2),112,Y(edge));
    line(f,hook,Y(edge-3),112,Y(edge),123,Y(edge-2),126,Y(8));
    if(index===2||index===7) {
      poly(d,112,Y(7),116,Y(9),115,Y(14),110,Y(9));
      line(h,114,Y(9),114,Y(12));
    } else if(index===3||index===6) {
      poly(m,115,Y(5),131,Y(edge-4),122,Y(4));
      line(f,131,Y(edge-4),122,Y(4),116,Y(4));
    } else if(index===4) {
      line(f,117,Y(10),110,Y(11),108,Y(9),111,Y(8));
    }
  }
  if(index%2) {
    poly(m,115,51,130,56,115,61);
    line(h,115,51,129,56,116,56);
  }
  band(105,4,56,5);
  gem(112,56,6);
}
function hammer(){
  haft(59);
  const [d,m,b,h,f]=blade;
  const half=[10,9,11,8,9,12,9,11][index];
  const center=113;
  const left=center-half,right=center+half;
  for(const s of [-1,1]){
    const Y=n=>56+s*n;
    const r=[13,12,15,13,12,14,13,14][index];
    if(s<0&&[1,4,7].includes(index)) {
      poly(d,left,56,right,56,right-3,Y(9),center,Y(17),left+3,Y(9));
      line(f,center,Y(17),right-3,Y(9),right,56);
      poly(b,left+4,Y(9),center,Y(17),center,Y(5));
      continue;
    }
    const flare=[0,3,2,1,4,0,2,3][index];
    poly(d,left,56,left,Y(7),left-flare,Y(r-3),left-flare,Y(r),right+flare,Y(r),right+flare,Y(r-3),right,Y(7),right,56);
    poly(m,left+1,56,left+1,Y(7),left+3,Y(10),right-1,Y(10),right-1,56);
    line(b,left+2,56,left+2,Y(8),right-1,Y(8));
    line(h,right-2,56,right-2,Y(9));
    line(trim[2],left,Y(7),right,Y(7));
    line(h,left-flare,Y(r-2),right+flare,Y(r-2));
    line(f,left-flare,Y(r),right+flare,Y(r));
    if(index===6||index===2)for(const x of [left+2,center,right-2]){
      poly(b,x-2,Y(r),x,Y(r+4),x+2,Y(r));
      line(f,x,Y(r+4),x+2,Y(r));
    }
  }
  if(index===3||index===5) {
    for(const i of [-1,1])line(trim[3],left,56+i*5,right,56+i*5);
    gem(125,56,4);
  }
  gem(center,56,6,trim,blade);
  gem(center,56,3);
}
function disk(x,y,r,c){
  for(let dy=-r;dy<=r;dy++){
    const dx=Math.round(Math.sqrt(r*r-dy*dy));
    box(c,x-dx,y+dy,x+dx,y+dy);
  }
}
function shield(){
  const [d,m,b,h,f]=blade;
  // Kite, buckler, tower, leaf, scalloped, sunburst, octagon and dragon crest.
  const halves=[
    [0,-21,9,-17,16,-16,15,0,12,11,0,23],
    [0,-18,7,-17,13,-13,17,-7,18,0,17,7,13,13,7,17,0,18],
    [0,-21,13,-21,17,-17,17,17,13,21,0,21],
    [0,-22,12,-15,16,-4,14,9,8,17,0,21],
    [0,-19,17,-22,12,-11,18,-4,14,5,16,13,0,22],
    [0,-23,6,-15,15,-16,14,-8,21,0,14,8,15,16,5,15,0,23],
    [0,-20,10,-20,17,-12,17,12,10,20,0,20],
    [0,-16,7,-15,18,-22,16,-7,19,0,13,9,0,23]
  ][index];
  for(const s of [-1,1]) {
    const contour=k=>halves.map((a,i)=>Math.round(i%2?56+a*k:80+a*s*k));
    poly(ink,...contour(1));
    poly(s<0?trim[3]:trim[1],...contour(.95));
    line(s<0?trim[4]:trim[2],...contour(.95));
    poly(d,...contour(.81));
    poly(s<0?b:m,...contour(.74));
    line(s<0?h:b,...contour(.64));
    if(index===2||index===6){
      line(d,80+s*10,44,80+s*10,68);
      for(const y of [41,71])gem(80+s*11,y,2);
    } else if(index===1||index===5) {
      for(const y of [-8,0,8])gem(80+s*(y?12:15),56+y,2);
    } else {
      line(h,80+s*9,49,80+s*8,58,80,68);
    }
    const x=80+s*10;
    if(index===3||index===7){
      poly(d,80,56,x,47,x,53,80,62);
      line(f,80,56,x,47);
    } else {
      poly(trim[0],80,52,x,56,80,60);
      line(trim[3],80,52,x,56);
    }
  }
  poly(trim[1],80,42,83,55,80,70,77,55);
  line(trim[4],80,43,80,66);
  gem(80,56,7);
  if(index===1||index===5)disk(80,56,3,trim[3]);
  dot(white,79,55);
}
function staff(){
  haft(41);
  const [d,m,b,h,f]=blade;
  const cx=121;
  gem(46,56,4);
  band(58,2);
  band(106,3,56,5);
  for(const s of [-1,1]) {
    const Y=n=>56+s*n;
    switch(index){
      case 0:
      case 1:
      case 4:
        poly(trim[1],107,56,112,Y(9),123,Y(12),131,Y(7),121,Y(9),113,Y(4));
        line(trim[3],109,56,113,Y(8),124,Y(11),130,Y(8));
        if(index===1)line(h,114,Y(8),118,Y(12),126,Y(14));
        if(index===4)gem(125,Y(11),3);
        break;
      case 2:
      case 5:
        for(let a=0;a<3;a++){
          const X=110+5*a,T=Y(8+3*a);
          poly(m,117,56,X,T,X+5,T+3*s,126,56);
          line(f,X,T,X+5,T+3*s);
          line(h,X+3,T,X+3,Y(4));
        }
        break;
      default:
        poly(d,107,56,115,Y(10),124,Y(9),135,Y(14),130,Y(8),114,Y(4));
        line(f,109,56,115,Y(10),124,Y(9),135,Y(14));
        line(b,113,Y(6),126,Y(9));
        gem(115,Y(8),3);
    }
  }
  if([0,3,5,6].includes(index)) {
    gem(cx,56,9);
    poly(f,cx-2,54,cx,51,cx+3,56,cx,59);
  } else {
    disk(cx,56,8,trim[0]);
    disk(cx,56,7,trim[3]);
    disk(cx,56,6,m);
    disk(cx+1,55,5,b);
    disk(cx+2,54,3,h);
    disk(cx+3,53,2,f);
    dot(f,cx-3,59);
  }
}
for(const [row,render] of [sword,spear,bow,dagger,axe,hammer,shield,staff,()=>bow(true)].entries()) {
  for(index=0;index<8;index++) {
    cell=new Uint32Array(W*H);
    [blade,trim,shaft]=themes[index];
    render();
    assert(cell[56*W+80], 'Missing grip');
    // Keep the outline off all four borders, even when tiles are packed.
    const neighbors = [-W-1,-W,-W+1,-1,1,W-1,W,W+1];
    for(let y=1;y<H-1;y++) for(let x=1;x<W-1;x++) {
      const i=y*W+x;
      const color=cell[i] || (neighbors.some(j=>cell[i+j])?ink:0);
      if(!color) continue;
      const dest=((y+H*row)*atlas.width+x+W*index)*4;
      atlas.data.writeUInt32BE(color*256+255,dest);
    }
  }
}
writeFileSync(join(__dirname,'../assets/armory.png'),PNG.sync.write(atlas));

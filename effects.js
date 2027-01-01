// The battle and the practice preview share the same clock. Zero is the hit frame.
// Draw entirely from elapsed time so that pausing or seeking preserves every spark.
const Effects = (() => {
  const palettes = {
    earth: ['#6b382a', '#b8682d', '#fbb34d', '#fff0a3'],
    shadow: ['#311443', '#7624ab', '#d94cec', '#ffe3ff'],
    light: ['#de7634', '#ffbe32', '#fff393', '#ffffff'],
    fire: ['#be1435', '#ff4a19', '#ffb125', '#fff5a2'],
    blood: ['#8f114a', '#f01947', '#ff6650', '#ffe4ad'],
    sun: ['#e65a23', '#ff9a24', '#ffe352', '#fffedd'],
    frost: ['#274ebe', '#328cff', '#56e8ff', '#f2ffff'],
    jade: ['#14727c', '#0dc1a4', '#69ffcf', '#efffff'],
    leaf: ['#168258', '#5ae253', '#caff5a', '#ffffcf'],
    holy: ['#058565', '#0de998', '#98ff9b', '#ffffdc'],
    storm: ['#5225cc', '#9c5aff', '#e6a3ff', '#ffffff'],
    soul: ['#a41964', '#f53194', '#ff93c2', '#fff3ff']
  };
  const schemes = {
    cleave:'fire', rush:'sun', riposte:'sun', execute:'fire', flurry:'fire', rend:'blood',
    pierce:'jade', sweep:'jade', pin:'frost', skewer:'frost', thrust:'jade', banner:'sun',
    double:'leaf', rain:'leaf', snipe:'sun', venom:'leaf', snare:'sun', mark:'blood',
    mend:'holy', aegis:'storm', nova:'frost', chain:'storm', haste:'jade', drain:'soul'
  };
  const elements = {
    ice:'frost', wind:'jade', nature:'leaf', dagger:'blood',axe:'fire',hammer:'earth',shield:'frost',staff:'jade'
  };
  const accents = {
    moon:'frost', tide:'jade', vamp:'soul', verdict:'light', sentinel:'sun',
    fissure:'earth', vortex:'storm', wheel:'fire', blitz:'light', scissor:'blood',
    briar:'leaf', serpent:'leaf', anchor:'frost', stomp:'earth', vanguard:'light',
    drill:'storm', fork:'jade', trident:'frost', harpoon:'soul', palisade:'earth', hook:'jade',
    frostTip:'frost', resin:'fire', burst:'fire', smoke:'shadow', signal:'sun',
    bounty:'light', windshot:'jade', corrode:'leaf', hunter:'soul', hawk:'sun'
  };
  const { sin, cos, abs, round, PI } = Math;
  const tau = 2 * PI;
  const clamp = n => Math.min(1, Math.max(0, n));
  const ease = n => 1 - (1 - clamp(n)) ** 3;
  const noise = i => (sin(13.37*i + 12)*47331.37 % 1 + 1) % 1;

  function draw(ctx, skill, from, to, age, targets = [to]) {
    if (age <= -.28 || age >= .8) return;
    const id = skill.fx || skill.id;
    const enhanced = skill.id !== id && skill.element;
    const element = skill.element;
    const tint = enhanced && (accents[skill.id] || elements[element] || element);
    const colors = palettes[tint] || palettes[schemes[id]];
    if (!colors) return;
    const {x} = to, y = to.y - 19, sx = from.x, sy = from.y - 19;
    const t = age, hit = Math.max(0,t), wind = clamp(1 + t/.28);
    const frame = Math.floor(t*24);
    const angle = Math.atan2(y-sy,x-sx);
    const facing = x < sx ? -1 : 1;
    ctx.save();
    ctx.globalAlpha *= clamp(wind*4)*clamp((.8-t)*4);

    let lastInk;
    function dot(X,Y,w,c,h=w) {
      const a = round(w), b = round(h);
      if (a<1 || b<1) return;
      if(lastInk!==c) {ctx.fillStyle=colors[c]; lastInk=c;}
      ctx.fillRect(round(X-(a-1)/2),round(Y-(b-1)/2),a,b);
    }
    function line(X,Y,X2,Y2,w,c) {
      if(w<.5) return;
      const n = Math.max(1,Math.ceil(Math.max(abs(X2-X),abs(Y2-Y))));
      for (let i=0;i<=n;i++) dot(X+(X2-X)*i/n,Y+(Y2-Y)*i/n,w,c);
    }
    function star(X,Y,r) {
      dot(X,Y,r*2,1,2);
      dot(X,Y,2,1,r*2.6);
      for (let i=-1;i<=1;i+=2) {
        line(X-r*.47,Y+i*r*.47,X+r*.47,Y-i*r*.47,1,2);
      }
      dot(X,Y,r*.7,2);
      dot(X,Y,r*1.6,3,1);
      dot(X,Y,1,3,r*2.2);
      dot(X,Y,r*.38,3);
    }
    function ring(X,Y,r,ratio,start,span,width,c) {
      const n = Math.ceil(abs(span*r));
      for(let i=0;i<n;i++) {
        const a = start + i*span/n;
        dot(X+r*cos(a),Y+r*ratio*sin(a),width,c);
      }
    }
    function seal(X,Y,r) {
      ring(X,Y,r,.28,0,tau,2,0);
      for(let i=0;i<4;i++) {
        const a = t*4 + PI/2*i;
        ring(X,Y,r,.28,a,1.35,1,2);
        dot(X+r*cos(a),Y+.28*r*sin(a),3,3);
      }
    }
    // Two offset, tapered contours and torn tongues of light on the trailing rim.
    function blade(X,Y,size,ratio,rotation,a,span,w) {
      if(w<.5) return;
      const n = Math.ceil(size*abs(span)*1.32);
      const cs = cos(rotation), sn = sin(rotation);
      const tip = (b,r) => {
        const dx=cos(b)*r, dy=sin(b)*r*ratio;
        return [X+facing*(dx*cs-dy*sn), Y+dx*sn+dy*cs];
      };
      // Flame tips rake back from the curve. Each tip curls at its own speed.
      for(let i=1;i<=10 && w>2;i++) {
        const u=(i+noise(i)*.65)/11;
        const b=a+span*u, pulse=sin(frame*.48+i*5);
        const reach=colors===palettes.fire ? 1.65 : 1;
        const length=w*sin(PI*u)*(.91+noise(i)*.66+pulse*.35)*reach;
        for(let j=0;j<length;j++) {
          const v=j/length;
          const [tx,ty]=tip(b-.11*v*v,size+j);
          dot(tx,ty,.58*w*(1-v)+.8,0);
          if(j<length*.66) dot(tx,ty,.39*w*(1-v)+.7,1);
        }
        if(pulse>.2) {
          const [tx,ty]=tip(b-.35,size+length+4);
          dot(tx,ty,1.6,1);
          dot(tx,ty,1,2);
        }
      }
      const offsets=[.09,.02,-.19,-.32], widths=[1,.76,.43,.16];
      for (let layer=0;layer<4;layer++) {
        for(let i=0;i<n;i++) {
          const u=i/n, b=a+span*u;
          const thick=w*sin(PI*u)**.7;
          const [tx,ty]=tip(b,size+thick*offsets[layer]);
          dot(tx,ty,thick*widths[layer],layer);
        }
      }
    }
    function burst(X,Y,dt,count=15,spread=37) {
      if (dt<0 || dt>.7) return;
      if(dt<.19) star(X,Y,15*(1-dt/.19));
      for(let i=0;i<count;i++) {
        const u=(dt-noise(i)*.07)/(.24+.38*noise(i+94));
        if(u<0 || u>1) continue;
        const a=i*2.4+noise(i)*.7;
        const d=spread*(.45+noise(i+4)*.75)*ease(u);
        const px=X+d*cos(a), py=Y+d*.73*sin(a)+u*(u*22-15);
        const tail=(1-u)*7;
        line(px,py,px-tail*cos(a),py-tail*sin(a),1,0);
        dot(px,py,3.3*(1-u),i%2+1);
        if(u<.48) dot(px,py,1,3);
      }
    }
    // A pointed ray with a hot leading edge, for both arrows and lance attacks.
    function ray(X,Y,a,length,w) {
      if(w<.5) return;
      const dx=cos(a), dy=sin(a);
      for(let layer=0;layer<4;layer++) {
        for(let i=0;i<length;i++) {
          const taper=Math.min(i/9,1-i/length);
          dot(X-dx*i,Y-dy*i,taper*w*(1-layer*.28),layer);
        }
      }
    }
    function arrow(X,Y,dt,curve=0,offset=0) {
      if(dt<-.27 || dt>.16) return;
      const u=clamp(1+dt/.27), z=dt>0?1-dt/.16:1;
      const start=sx+Math.sign(X-sx)*Math.min(27,Math.abs(X-sx)*.6);
      const px=start+(X-start)*u, py=sy+(Y-sy)*u-curve*sin(u*PI)+offset;
      const a=Math.atan2(Y-sy-curve*PI*cos(u*PI),X-start);
      ray(px,py,a,Math.min(42,Math.hypot(X-sx,Y-sy)*u)*z,5*z);
      for(const sign of [-1,1]) line(px,py,px-7*cos(a+.55*sign),py-7*sin(a+.55*sign),2*z,2);
    }
    function lance(X,Y,dt,w) {
      if(dt<-.17 || dt>.26) return;
      const u=ease((dt+.17)/.22);
      const a=Math.atan2(Y-sy,X-sx), d=Math.hypot(X-sx,Y-sy);
      const z=clamp(1-dt/.26);
      const l=(d+21)*u;
      ray(sx+l*cos(a),sy+l*sin(a),a,l*z,w*z);
    }
    function pillar(X,Y,dt,w) {
      if(dt<-.25 || dt>.38) return;
      const z=clamp(1-dt/.38), floor=Y+16, h=Math.max(100,floor+1);
      const bottom=floor-h*(1-clamp(1+dt/.16))**2;
      for(let i=0;i<11;i++) {
        const px=X+(11+noise(i)*8)*(i%2?-1:1);
        const py=bottom-((t+.28)*210+noise(42+i)*100)%90;
        dot(px,py,z*2,i%3,19*noise(i+2)+1);
      }
      if(dt>=0) {
        for(let i=0;i<9;i++) {
          const a=PI+PI*(i+.5)/9;
          const r=(18+16*noise(i)+17*ease(dt/.3));
          ray(X+r*cos(a),floor+.8*r*sin(a),a,r,13*z);
        }
      }
      for(let i=0;i<4;i++) {
        const width=(w*(1-.27*i)+2)*z;
        dot(X,(floor-h+bottom)/2,width,i,h+bottom-floor);
        if(dt<0) continue;
        for(let j=0;j<13;j++) {
          dot(X,floor-12+j,width*(1+2.1*(j/12)**3),i,1);
        }
      }
      if(dt>=0) {
        seal(X,floor,14+27*ease(dt/.43));
        if(dt>.085) {
          const r=32*z;
          line(X-r,floor-12,X-.4*r,floor-15,3*z,0);
          line(X-.4*r,floor-15,X+.45*r,floor-10,4*z,2);
          line(X+.45*r,floor-10,X+r,floor-14,2*z,0);
        }
      }
    }
    function focus(X,Y,r) {
      for (let i=0;i<4;i++) {
        const a=PI*i/2;
        ring(X,Y,r,.95,a+.25,1.06,2,1);
        line(X+(r-5)*cos(a),Y+(r-5)*sin(a),X+(r+4)*cos(a),Y+(r+4)*sin(a),2,2);
      }
    }
    function lightning(X,Y,X2,Y2,dt) {
      if(dt<-.04 || dt>.39) return;
      const n=Math.max(5,Math.ceil(Math.hypot(X2-X,Y2-Y)/9));
      for(let layer=0;layer<3;layer++) {
        let px=X, py=Y;
        for(let i=1;i<=n;i++) {
          const u=i/n, j=i+frame*7;
          const amp=i===n?0:15;
          const nx=X+(X2-X)*u+amp*(noise(j)-.5);
          const ny=Y+(Y2-Y)*u+amp*(noise(j+54)-.5);
          line(px,py,nx,ny,[5,3,1][layer]*clamp(1.4-dt*3.6),[0,1,3][layer]);
          if(i%3===2 && layer===1) line(nx,ny,nx-12,ny-15*noise(j),1,2);
          px=nx; py=ny;
        }
      }
    }

    // A fixed seal per spell. No animation state is carried over between casts.
    function sigil(seed) {
      const sides=3+seed%5;
      const step=tau/sides;
      const r=22+13*(1-wind)+hit*22;
      for(let i=0;i<sides;i++) {
        const a=seed+t*3+step*i;
        const X=x+r*cos(a), Y=y+r*sin(a)*.72;
        if(t<.15) {
          line(X,Y,x+r*cos(a+step),y+r*sin(a+step)*.72,1,1);
          ring(x,y,r+4,.72,a,step*.73,1,2);
        }
        dot(X,Y,4,0);
        dot(X,Y,2,3);
      }
    }
    function magic(seed) {
      if(t<.24) sigil(seed);
      if(['meteor','fireball','boulder'].includes(skill.id) && t<.14) {
        const meteor=skill.id!=='fireball';
        const startX=meteor ? x+60 : sx, startY=meteor ? y-102 : sy;
        const px=startX+(x-startX)*wind, py=startY+(y-startY)*wind;
        const size=clamp(1-t/.14);
        const a=Math.atan2(y-startY,x-startX);
        ray(px,py,a,48*wind,15*size);
        for(let k=0;k<4;k++) {
          const r=(10-2*k)*size;
          for(let j=-r;j<=r;j++) dot(px,py+j,2*Math.sqrt(Math.max(0,r*r-j*j)),k,1);
        }
      }
      if(skill.id==='phoenix') {
        for(const side of [-1,1]) {
          for(let i=0;i<5;i++) {
            const a=-PI/2+side*(.44+i*.16);
            const r=38+7*sin(t*10);
            ray(x+r*cos(a),y+r*sin(a)-12+i*4,a,31,swing(t,10));
          }
        }
      }
      const count=6+seed%5;
      for(let i=0;i<count;i++) {
        const u=(t+.085-.21*noise(seed+i))/.61;
        if(u<=0 || u>=1) continue;
        const a=seed+i*tau/count;
        const size=sin(PI*u), reach=28+noise(i+seed+1)*17;
        const r=10+ease(u)*reach*.73;
        const X=x+r*cos(a), Y=y+.82*r*sin(a);
        switch(element) {
          case 'fire': {
            const py=Y+11-31*u;
            const px=X+3*sin(u*12+a);
            ray(px,py-8*size,-PI/2+.36*sin(frame*.6+i),14*size,7*size);
            dot(px,py+size,3*size,2,6*size);
            dot(px,py-10*size,1,2);
            break;
          }
          case 'ice':
            for(let j=0;j<6;j++) {
              const b=a+j*PI/3+u*1.6;
              line(X,Y,X+cos(b)*5*size,Y+sin(b)*5*size,1,2);
            }
            dot(X,Y,3*size,3);
            break;
          case 'storm': {
            const b=a+.18*sin(i+frame);
            const px=x+(r+12)*cos(b), py=y+(r+12)*sin(b)*.82;
            line(X,Y,px,py,3*size,1);
            line(X,Y,px,py,1,3);
            line(px,py,px+5*cos(a+1),py+5*sin(a+1),2*size,2);
            dot(X,Y,4*size,3);
            break;
          }
          case 'earth': {
            const px=x+reach*cos(a)*ease(u);
            const py=y+16-(18+22*noise(i))*4*u*(1-u)+9*sin(a);
            dot(px,py,9*size,0,10*size);
            dot(px,py-1,7*size,1);
            dot(px-1,py-3,4*size,2,2);
            line(x,y+17,px,y+17+9*sin(a),size,1);
            break;
          }
          case 'wind':
            if(i<4) blade(x,y+18-44*u,reach,.32,.24*sin(a),a+u*6,2.4,4*size);
            break;
          case 'light':
            dot(X,Y,1,2,30*size);
            star(X,Y,5*size);
            break;
          case 'shadow': {
            const px=x+cos(a+u*3)*r, py=y+sin(a+u*3)*r*.7;
            blade(px,py,7,1,a+u*5,0,3.95,6*size);
            dot(px,py,2*size,2);
            break;
          }
          case 'nature': {
            const px=X+4*sin(u*6+a), py=Y-10*u;
            const b=a+u*4;
            ray(px+7*cos(b),py+7*sin(b),b,14,10*size);
            dot(px+6,py-5,2*size,2);
            break;
          }
        }
      }
    }
    function weapon(seed) {
      const count=2+seed%3;
      const spin=seed%2?1:-1;
      if(skill.id==='jab'){
        ray(x+facing*18,y,angle,58,swing(t,5));
      }else if(skill.id==='overhead'){
        ray(x,y+14,PI/2,76,swing(t,9));
      }else if(['wheel','vortex','cyclone','windmill'].includes(skill.id)){
        for(let i=0;i<2;i++)blade(sx,sy+4,57+i*7,.32,0,t*10+i*PI,4,swing(t,7));
      }else if(element==='hammer'||element==='shield'){
        ring(x,y+17,12+hit*85,.28,0,tau,swing(t,6),2);
        for(let i=0;i<6;i++){
          const a=PI*(i+1)/7;
          ray(x+cos(a)*hit*100,y+15-sin(a)*hit*85,-a,11,swing(t,5));
        }
      }else if(element==='sword'||element==='dagger'||element==='axe') {
        const crossing=['fang','scissor','shred','blitz'].includes(skill.id);
        for(let i=0;i<count;i++) {
          const dt=t-i*.09;
          const a=seed+i*tau/count+dt*spin*5;
          if(crossing) {
            const b=i%2?-.85:.85;
            ray(x+26*cos(b),y+26*sin(b),b,52,swing(dt,8));
          } else {
            blade(x,y,30+i*5,.8,seed,a,1.8,swing(dt,5));
          }
        }
      } else if(element==='spear'||element==='staff') {
        if(skill.id==='hook' && t<.48) {
          const X=sx+(x-sx)*wind, Y=sy+(y-sy)*wind;
          const n=Math.max(1,round(Math.hypot(X-sx,Y-sy)/5));
          for(let i=0;i<n;i++) {
            const u=i/n;
            ring(sx+(X-sx)*u,sy+(Y-sy)*u+sin(u*PI)*hit*30,2,1,0,tau,1,i%2+1);
          }
          blade(X,Y,11,1,angle,-1.2,4.3,5);
        }
        for(let i=0;i<count;i++) {
          const off=(i-(count-1)*.5)*13;
          const dt=t-.05*i;
          if(dt<-.16 || dt>.42) continue;
          const a=angle+spin*off*.016;
          const r=46*ease((dt+.16)/.31)-13;
          const X=x+r*cos(a)-off*sin(angle), Y=y+r*sin(a)+off*cos(angle);
          ray(X,Y,a,31,swing(dt,7));
          for(const s of [-1,1]) line(X,Y,X-8*cos(a+s*.61),Y-8*sin(a+s*.61),swing(dt,2),2);
        }
      } else {
        for(let i=0;i<count;i++) arrow(x,y,t-i*.083,spin*(i%2?1:-1)*(19+i*5),i*2);
        if(t<.27) {
          for(let i=0;i<count+2;i++) {
            const a=seed+i*tau/(count+2);
            const r=18+(1-wind)*27+hit*33;
            ray(x+r*cos(a),y+r*sin(a),a+PI,11,7);
          }
        }
      }
    }
    function swing(dt,w=8) { return w*clamp(1+dt/.18)*clamp(1-dt/.36); }
    if(enhanced) {
      let seed=0;
      for(const ch of skill.id) seed=(seed*31+ch.charCodeAt(0))%997;
      if(skill.group==='magic') magic(seed);
      else weapon(seed);
    }
    if(t<0) {
      const r=8+20*(1-wind);
      for(let i=0;i<7;i++) {
        const a=i*tau/7+wind;
        dot(sx+r*cos(a),sy+r*sin(a),2,1+i%3);
      }
      star(sx+facing*13,sy,wind*7);
    }
    switch(id) {
      case 'cleave':
        blade(x,y,41,.86,.12,-4.8+ease((t+.18)/.59)*4.15,3.3,swing(t,10));
        break;
      case 'rush':
        for(let i=-1;i<=1;i++) lance(x,y+i*12,t+i*.018,i===0?10:4);
        blade(x,y,33,.52,-.8,-3.2+wind*1.3+hit*6,2.9,swing(t,6));
        break;
      case 'riposte':
        for(let i=0;i<2;i++) blade(sx,sy,27,1,0,i*PI+t*10,2.9,swing(t,5));
        if(t>=0) blade(x,y,39,.68,.93,-2.6+t*7,2.8,swing(t,8));
        break;
      case 'execute':
        if(t<0) seal(x,y+16,39-wind*21);
        pillar(x,y,t,23);
        break;
      case 'flurry':
        for(let i=0;i<3;i++) {
          const dt=t-.3*i;
          blade(x,y,34,.46,-.94+i*.94,dt*10-2.5,3,swing(dt,8));
          burst(x,y,dt,6,28);
        }
        break;
      case 'rend':
        for(let i=-1;i<=1;i++) {
          const dt=t-.054*i;
          blade(x+i*9,y+i*4,35,.42,-1.04,-3+ease((dt+.12)/.28)*.95,2.82,swing(dt,6));
        }
        break;
      case 'pierce':
        targets.forEach(u=>lance(u.x,u.y-19,t,12));
        for(let i=0;i<3;i++) {
          const u=(t+.14-i*.04)/.36;
          if(u>0&&u<1) ring(x+(i-1)*17,y,5+u*14,1,0,tau,2*(1-u),2);
        }
        break;
      case 'sweep':
        for(let i=0;i<3;i++) blade(x,y,45,.63,-.21,t*10+i*tau/3,2,swing(t,8));
        break;
      case 'pin':
        lance(x,y+13,t,8);
        seal(x,y+18,13+(1-wind)*22+hit*10);
        if(t>=0) for(let i=-1;i<=1;i++) {
          const a=-PI/2+i*.62;
          ray(x+23*cos(a),y+18+23*sin(a),a,24,8*(1-t));
        }
        break;
      case 'skewer':
        lance(x,y,t,16);
        for(let i=0;i<2;i++) {
          blade(x,y,29,1.12,angle,t*11+PI*i,2.75,swing(t,5));
        }
        break;
      case 'thrust':
        for(let i=0;i<(skill.id==='jab'?1:2);i++) {
          const dt=t-i*.5, dy=i===0?-5:5;
          lance(x+6*i,y+dy,dt,11);
          lance(x,y+dy*2.5,dt-.035,4);
          burst(x,y+dy,dt,11,31);
        }
        break;
      case 'double':
        arrow(x,y,t,14,-2);
        arrow(x,y,t-.3,-9,2);
        burst(x,y,t-.3,9);
        break;
      case 'rain':
        for(let i=0;i<11;i++) {
          const dt=t-i*.046;
          const target=targets[i%targets.length] || to;
          const px=target.x+(i===0?0:(noise(i)*2-1)*35), py=target.y-19+noise(i+4)*20;
          if(dt>-.25 && dt<.16) {
            const u=clamp(-dt/.25);
            ray(px-36*u,py-107*u,1.25,40,5*clamp(1-dt/.16));
          }
          burst(px,py,dt,4,18);
        }
        break;
      case 'snipe':
        if(t<.25) focus(x,y,33-19*wind+hit*55);
        if(t>-.08 && t<.25) {
          const length=Math.hypot(x-sx,y-sy)+43;
          const l=length*ease((t+.08)/.12);
          ray(sx+l*cos(angle),sy+l*sin(angle),angle,l,11*clamp(1-t/.25));
        }
        break;
      case 'venom':
        arrow(x,y,t,23);
        for(let i=0;i<13;i++) {
          const u=(t-noise(i)*.23)/.55;
          if(u<=0 || u>=1) continue;
          const px=x+sin(i*8+u*1.3)*23, py=y+12-44*u;
          const r=2+noise(i+7)*4;
          ring(px,py,r,1,0,tau,2*(1-u),1);
          dot(px-r*.65,py-r*.65,2,3);
        }
        break;
      case 'snare':
        arrow(x,y+14,t,19);
        if(t>=0) {
          const r=29-ease(t/.34)*11;
          seal(x,y+16,r);
          for(let i=-2;i<=2;i++) {
            const h=(12+8*cos(i))*ease(t/.25);
            for(const s of [-1,1]) line(x+i*7,y+16,x+i*7+9*s,y+16-h,1,2);
          }
        }
        break;
      case 'mark':
        arrow(x,y,t,5);
        focus(x,y,19+(1-wind)*19+3*sin(hit*9));
        for(const s of [-1,1]) line(x,y-26,x+s*7,y-33+sin(t*12)*3,3,2);
        break;
      case 'chain': {
        let px=sx, py=sy;
        targets.forEach((u,i)=>{
          const dt=t-i*.07;
          lightning(px,py,u.x,u.y-19,dt);
          lightning(u.x+9,u.y-94,u.x,u.y-19,dt-.036);
          burst(u.x,u.y-19,dt);
          px=u.x; py=u.y-19;
        });
        break;
      }
      case 'nova':
        seal(x,y+16,12+ease(t/.6)*31);
        for(let i=0;i<11;i++) {
          const a=i*tau/11;
          const dt=t-i*.013;
          if(dt<0 || dt>.57) continue;
          const r=7+ease(dt/.37)*(26+noise(i)*17);
          const px=x+r*cos(a), py=y+r*.65*sin(a);
          ray(px,py,a,22,13*(1-dt/.57));
          star(px,py,4*sin(PI*dt/.57));
        }
        break;
      case 'drain': {
        const receiver=targets.find(u=>u.id && u.id!==to.id) || from;
        const rx=receiver.x, ry=receiver.y-19;
        arrow(x,y,t,-10);
        for(let i=0;i<7;i++) {
          const u=(t-i*.046)/.47;
          if(u<0 || u>1) continue;
          const X=x+(rx-x)*u, Y=y+(ry-y)*u+sin(PI*u)*(i%2?1:-1)*(11+i*2);
          dot(X,Y,7,0);
          dot(X,Y,5,1);
          star(X,Y,4);
        }
        if(t>.41) seal(rx,ry+17,20);
        burst(x,y,t);
        break;
      }
      case 'mend':
      case 'aegis':
      case 'haste':
      case 'banner':
        targets.forEach(u=>{
          const X=u.x, Y=u.y-19;
          seal(X,Y+18,14+wind*5+hit*7);
          if(id==='aegis') {
            for(let i=0;i<4;i++) blade(X,Y,23+wind*4,1,0,i*PI/2+t*3,1.48,4);
            for(let i=0;i<6;i++) {
              const a=i*PI/3;
              line(X+cos(a)*25,Y+sin(a)*25,X+cos(a+PI/3)*25,Y+sin(a+PI/3)*25,1,2);
            }
          } else if(id==='banner') {
            const px=X+16, py=Y-25;
            line(px,py+40,px,py,2,2);
            for(let i=0;i<20;i++) {
              const yy=py+2*sin(i*.25-t*12);
              dot(px-i,yy,1,i<2?3:0,14-.33*i);
              dot(px-i,yy,1,1,10-.33*i);
              dot(px-i,yy-6+i*.17,1,2,2);
            }
            for(let i=-3;i<=3;i++) dot(px-8+i,py+2*sin(2-t*12),1,3,7-2*abs(i));
            star(px,py-9,5);
          } else if(id==='haste') {
            for(let i=0;i<3;i++) {
              const px=X+facing*(-22+(t*90+i*15+45)%45);
              for(const s of [-1,1]) {
                line(px,Y+4,px-facing*9,Y+4+s*10,4,0);
                line(px,Y+4,px-facing*9,Y+4+s*10,2,2);
                line(px,Y+4,px-facing*5,Y+4+s*6,1,3);
              }
            }
          } else {
            for(let i=0;i<9;i++) {
              const v=(wind*.3+hit*1.4+i*.27)%1;
              const px=X+sin(i*2.4+v)*19, py=Y+17-56*v;
              const w=sin(PI*v);
              dot(px,py,3*w,1,9*w);
              dot(px,py,9*w,1,3*w);
              dot(px,py,1,3,7*w);
              dot(px,py,7*w,3,1);
            }
          }
          if(t>=0) star(X,Y-17,6*clamp(1-t/.33));
        });
        break;
    }
    if(!['drain','chain','mend','haste','banner','aegis','thrust','flurry'].includes(id)) {
      targets.forEach((u,i)=>burst(u.x,u.y-19,t,i?8:15,i?22:38));
    }
    ctx.restore();
  }
  return {draw};
})();

// All views use the same unarmed 96 x 96 sprite. Position is relative to the feet.
// Each entry stores near-hand x, far-hand x, glove height in the cell, weapon finish.
const StudentArt = (() => {
  const grips = [
    [36,60,66,0],[43,65,64,0],[36,61,65,2],[42,65,66,4],
    [31,65,63,5],[45,67,65,3],[41,65,65,5],[43,63,65,1],
    [38,60,64,2],[42,63,63,6],[32,63,61,5],[43,63,63,2],
    [41,66,63,3],[43,67,62,6],[39,63,64,0],[43,65,64,5],
    [36,61,64,5],[40,63,65,1],[40,64,64,4],[44,67,63,5],
    [36,62,65,5],[43,65,64,2],[42,67,63,7],[45,67,64,4],
    [37,64,65,0],[42,65,66,3],[37,63,63,6],[31,66,65,7],
    [43,67,65,4],[41,66,65,1],[33,65,65,0],[41,64,64,4],
    [38,64,65,5],[42,67,64,2],[42,69,64,3],[45,69,64,7],
    [45,70,65,6],[44,69,67,7],[31,68,62,5],[43,69,64,1],
    [39,68,62,3],[44,71,62,5],[39,68,62,4],[38,66,63,3],
    [39,65,65,3],[44,68,64,4],[36,64,63,6],[51,75,64,2],
    [42,66,66,5],[40,62,65,6],[40,71,63,7],[44,71,64,1],
    [43,67,65,1],[44,66,64,3],[38,69,65,5],[39,66,64,0],
    [44,69,64,2],[43,68,62,4],[43,72,62,7],[41,68,64,5],
    [35,67,64,2],[39,63,64,5],[36,64,61,3],[36,62,62,6],
    [35,66,63,1],[42,68,62,7],[38,66,63,6],[41,66,63,2],
    [39,65,64,3],[41,65,63,5],[37,65,64,4],[46,70,64,4]
  ];
  // Keys: rest, inhale, four running steps, draw, strike. Boots pivot under the knees.
  const motion = [
    [0,0,0,0], [0,-2,0,0], [2,-2,.32,-.25], [3,0,-.16,.65],
    [4,-3,-.42,.28], [2,0,.55,-.16], [-3,1,.1,.15], [6,0,-.19,-.26]
  ];
  // Draw a tapered arm between the elbow and wrist on the sprite pixel grid.
  function forearm(c,x,y,tx,ty){
    const steps=Math.max(Math.abs(tx-x),Math.abs(ty-y));
    if(steps<3)return;
    const point=t=>[Math.round(x+(tx-x)*t),Math.round(y+(ty-y)*t+Math.min(3,steps/8)*4*t*(1-t))];
    function dot(x,y,r,color){
      c.fillStyle=color;
      for(let i=-r;i<=r;i++){
        const span=Math.round(Math.sqrt(r*r-i*i));
        c.fillRect(x-span,y+i,span*2+1,1);
      }
    }
    for(const [rim,offset,tone] of [[1,0,'#1a0d24'],[0,0,'#492235'],[-1,-1,'#733a2d'],[-3,-2,'#b26940']]){
      for(let j=0;j<=steps;j+=2){
        const t=j/steps,[px,py]=point(t);
        dot(px,py+offset,Math.round(5.5-2*t)+rim,tone);
      }
    }
    if(steps<10)return;
    const a=Math.atan2(ty-y,tx-x);
    c.save();c.translate(...point(1-7/steps));c.rotate(a);
    c.fillStyle='#29132a';c.fillRect(-2,-6,4,12);
    c.fillStyle='#bb6630';c.fillRect(-1,-5,2,10);
    c.fillStyle='#ffdb86';c.fillRect(-1,-4,2,4);
    c.restore();
  }
  // Swept silhouettes taper behind the leading edge and fade on follow-through.
  function streak(c,weapon,strength){
    if(!strength)return;
    c.save();
    c.globalAlpha*=strength;
    for(const [width,color] of [[8,'#ff9c374d'],[4,'#ffd76799'],[1.5,'#ffface']]){
      c.beginPath();
      if(weapon==='sword')c.arc(-11,1,53-width/2,-1.97*strength,-.04);
      else {c.moveTo(46-77*strength,-3);c.lineTo(47,-3)}
      c.strokeStyle=color;c.lineWidth=width;c.stroke();
    }
    c.restore();
  }
  function draw(c,profile,weapon,pose=0,showEffects=true){
    if(!sprites.students.naturalWidth||!sprites.armory.naturalWidth)return;
    const {id,look}=profile;
    const [near,far,y,legacyFinish]=grips[look?.body??id];
    const finish=look?.gear??legacyFinish;
    // Numeric key poses are also used for stills and regression tests.
    if(weapon&&(pose===6||pose===7))pose=Attack.sample(weapon,pose===6?-100:0);
    const action=typeof pose==='object'?pose:null;
    const [dx,dy,rear,front]=action?[action.dx,action.dy,0,0]:motion[pose];
    const source=look?Appearance.compose(look):sprites.students;
    const x0=look?0:id%12*96, y0=look?0:Math.floor(id/12)*96;
    c.save();
    c.imageSmoothingEnabled=false;
    c.translate(dx-48,dy-94);
    const body=(x,y,w,h)=>c.drawImage(source,x0+x,y0+y,w,h,x,y,w,h);
    if(pose===0){
      body(0,0,96,96);
    }else{
      // Keep the rear boot planted. Rotation connects the knee to the shifting hip.
      for(const [left,knee,angle] of [[0,29,rear],[48,69,front]]){
        c.save();
        if(action){
          const travel=(left?0.7*action.step:0)-dx;
          c.translate(knee+travel,94-dy);
          c.rotate(-travel/35);
          c.translate(-knee,-94);
        }else{
          c.translate(knee,76);
          c.rotate(angle);
          c.translate(-knee,-76+(pose===1?2:0));
        }
        body(left,74,48,22);
        c.restore();
      }
      body(0,0,96,78);
    }
    const row=Students.keys.indexOf(weapon);
    if(row<0){
      if(action){
        const reach=far+action.x;
        forearm(c,far,y,reach,y+action.y);
        c.translate(action.x,action.y);body(far-4,y-4,9,8);
      }
      c.restore();return;
    }
    const grip=weapon==='sword'?near:far;
    let gx=grip,gy=y,angle;
    if(action){
      gx+=action.x;gy+=action.y;angle=action.angle;
    }else if(weapon==='sword')angle=[30,27,21,33,26,37][pose];
    else if(weapon==='spear')angle=[-60,-57,-37,-29,-35,-27][pose];
    else{
      // The bow always opens toward the archer, including running and idle.
      gx+=21;gy-=6;angle=[40,37,42,44,38,41][pose];
    }
    forearm(c,grip,y,gx,gy);
    const glove=(origin,x,y2)=>{
      c.save();c.translate(x-origin,y2-y);
      body(origin-4,y-4,9,8);
      c.restore();
    };
    // The support hand follows the shaft or the nocked arrow.
    const pulling=action?.drawn;
    const cast=action?.cast||0;
    const free=weapon==='sword'?far:near;
    if(cast){
      const x=free+Math.round(cast*13),handY=y-Math.round(17*cast);
      forearm(c,free,y,x,handY);
      glove(free,x,handY);
      if(showEffects){
        c.fillStyle='#bbf6ff';
        c.fillRect(x-1,handY-6,3,Math.round(8*cast));
        c.fillRect(x-4,handY-3,Math.round(10*cast),2);
      }
    }
    const radians=angle*Math.PI/180;
    const thrust=weapon==='spear'&&action&&angle>-32;
    const release=weapon==='bow'&&!cast&&action&&action.time>=0&&action.time<210;
    const settle=release?(1-action.time/210)**2:0;
    const offX=release?near+Math.round((far-5-near)*settle):pulling?gx-38:Math.round(gx-25*Math.cos(radians));
    const offY=release?y-Math.round(20*settle):pulling?gy-4:Math.round(gy-25*Math.sin(radians));
    if(pulling||release||thrust)forearm(c,near,y,offX,offY);
    c.save();
    c.translate(gx,gy);c.rotate(radians);
    const pivot=weapon==='spear'?Math.round(69+18*Math.min(1,Math.max(0,(angle+60)/44))):80;
    if(weapon==='bow')c.scale(.91,.91);
    if(showEffects&&action?.trail)streak(c,weapon,action.trail);
    c.drawImage(sprites.armory,finish*160,(pulling?3:row)*112,160,112,-pivot,-56,160,112);
    if(pulling){
      c.fillStyle='#22152e';c.fillRect(-42,-6,58,4);
      c.fillStyle='#ffe4a1';c.fillRect(-42,-5,58,2);
      c.fillStyle='#edfbff';c.fillRect(13,-7,4,6);c.fillRect(17,-5,4,2);
      c.fillStyle='#f9ad46';c.fillRect(-40,-7,6,2);c.fillRect(-40,-3,6,2);
    }
    c.restore();
    glove(grip,gx,gy);
    if(pulling||release||thrust)glove(near,offX,offY);
    c.restore();
  }
  return {draw};
})();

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
    // The elbow bends down during reach, then straightens at full extension.
    const bend=Math.min(5,steps*.17,125/steps);
    const point=t=>[Math.round(x+(tx-x)*t),Math.round(y+(ty-y)*t+bend*4*t*(1-t))];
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
        dot(px,py+offset,Math.round(4.5-1.5*t)+rim,tone);
      }
    }
    if(steps<10)return;
    const a=Math.atan2(ty-y,tx-x);
    if(steps>=20){
      c.save();c.translate(...point(.35));c.rotate(a);
      c.fillStyle='#331c34';c.fillRect(-3,-5,6,10);
      c.fillStyle='#6a3745';c.fillRect(-2,-4,4,7);
      c.fillStyle='#d18a5f';c.fillRect(-2,-4,4,2);
      c.fillStyle='#f6b65c';c.fillRect(0,-1,2,2);
      c.restore();
    }
    c.save();c.translate(...point(1-7/steps));c.rotate(a);
    c.fillStyle='#29132a';c.fillRect(-2,-6,4,12);
    c.fillStyle='#bb6630';c.fillRect(-1,-5,2,10);
    c.fillStyle='#ffdb86';c.fillRect(-1,-4,2,4);
    c.restore();
  }
  const rad=Math.PI/180;
  const length={sword:46,spear:56,dagger:29,axe:41,hammer:39,shield:18,staff:46};
  // The streak is generated in weapon space, except for turns around the hips.
  function streak(c,weapon,action){
    const radius=length[weapon];
    if(!radius||!action?.trail||action.orbit)return;
    c.save();
    c.globalAlpha*=action.trail;
    const tint='#'+(action.tint||0xffb14d).toString(16).padStart(6,'0');
    for(const [width,color] of [[9,tint+'50'],[5,tint+'a0'],[1.5,'#ffface']]){
      c.beginPath();
      if(action.sweep!==undefined){
        const a=1.35*(action.sweep-1);
        c.ellipse(-16,0,radius+16,13,.08,a-2.4*action.trail,a);
      }else if(action.linear){
        c.moveTo(radius-(radius+20)*action.trail,-3);
        c.lineTo(radius,-3);
      }else{
        const side=action.upward?1:-1;
        c.arc(0,0,radius-width/2,side*1.93*action.trail,0,side>0);
      }
      c.strokeStyle=color;c.lineWidth=width;c.stroke();
    }
    c.restore();
  }
  function orbit(c,action,phase){
    c.save();
    c.globalAlpha*=action.trail;
    for(const [r,h,w,color] of [[75,18,9,'#ff783550'],[73,17,4,'#ffb644c0'],[71,16,2,'#fff4b0']]){
      c.beginPath();
      c.ellipse(48,49,r,h,-.08,phase-3.6*action.trail,phase);
      c.strokeStyle=color;c.lineWidth=w;c.stroke();
    }
    c.restore();
  }
  function draw(c,profile,weapon,pose=0,showEffects=true){
    if(!sprites.students.naturalWidth||!sprites.armory.naturalWidth)return;
    const {id,look}=profile;
    const [near,far,y,legacyFinish]=grips[look?.body??id];
    const finish=look?.gear??legacyFinish;
    if(weapon&&(pose===6||pose===7))pose=Attack.sample(weapon,pose===6?-100:0);
    const action=typeof pose==='object'?pose:null;
    const [dx,dy,rear,front]=action?[action.dx,action.dy,0,0]:motion[pose];
    const source=look?Appearance.compose(look):sprites.students;
    const x0=look?0:id%12*96,y0=look?0:Math.floor(id/12)*96;
    const body=(x,y,w,h)=>c.drawImage(source,x0+x,y0+y,w,h,x,y,w,h);
    const turn=(action?.turn||0)*rad;
    const facing=Math.cos(turn)<0?-1:1;
    const depth=Math.sin(turn);
    const lean=(action?.lean||0)*rad;
    const lift=action?.lift||0;
    c.save();
    c.imageSmoothingEnabled=false;
    c.translate(dx-48,dy-94-lift);
    if(pose!==0){
      // Pivot around the ankle. Only the lead foot advances on a lunge.
      for(const [left,knee,angle] of [[0,29,rear],[48,69,front]]){
        c.save();
        if(action){
          const travel=(left?0.7*action.step:0)-dx+(left?-1:1)*Math.abs(depth)*9;
          c.translate(knee+travel,94-dy);
          c.rotate(-travel/32+(left?1:-1)*lift*.017);
          c.translate(-knee,-94);
        }else{
          c.translate(knee,76);
          c.rotate(angle);
          c.translate(-knee,-76+(pose===1?2:0));
        }
        body(left,74,48,22);
        c.restore();
      }
    }
    if(showEffects&&action?.orbit)orbit(c,action,turn);
    // During a full turn the shoulders face the opposite way midway through,
    // and the weapon goes behind the body before coming across the foreground.
    c.translate(48,72);
    c.rotate(lean);
    c.scale(facing,1);
    c.translate(-48,-72);
    const torso=()=>body(0,0,96,pose===0?96:78);
    const behind=depth>.29;
    if(!behind)torso();
    const row=Students.keys.indexOf(weapon);
    if(row<0){
      if(action){
        const reach=far+action.x;
        forearm(c,far,y,reach,y+action.y);
        c.translate(action.x,action.y);body(far-4,y-4,9,8);
      }
      c.restore();return;
    }
    const pole=weapon==='spear'||weapon==='staff';
    const extended=pole||weapon==='bow'||weapon==='shield';
    const grip=extended?far:near, free=extended?near:far;
    const [sx,sy,start]=Attack.idle[weapon];
    const swing=pole?[0,3,23,31,25,33]:weapon==='bow'?[0,-3,2,4,-2,1]:[0,-3,-9,3,-4,7];
    const angle=action?action.angle:start+swing[pose];
    const gx=grip+(action?action.x:sx),gy=y+(action?action.y:sy);
    const radians=angle*rad-lean*facing;
    const glove=(origin,x,y2)=>{
      c.save();c.translate(x-origin,y2-y);
      body(origin-4,y-4,9,8);
      c.restore();
    };
    // Bow string contact is at atlas (38,52). Rotate the fingers along with
    // the arrow so high volleys and kneeling aim stay connected to the nock.
    const pulling=!!action?.drawn;
    const release=weapon==='bow'&&!action?.cast&&action&&action.time>=0&&action.time<210;
    const thrust=pole&&action&&!action.cast&&Math.cos(radians)>.64;
    const settle=release?(1-action.time/210)**2:0;
    const cos=Math.cos(radians),sin=Math.sin(radians);
    const handBack=pulling?38:25;
    const offX=release?near+Math.round((far-5-near)*settle):
      Math.round(gx-handBack*cos+(pulling?4*sin:0));
    const offY=release?y-Math.round(20*settle):
      Math.round(gy-handBack*sin-(pulling?4*cos:0));
    forearm(c,grip,y,gx,gy);
    if(pulling||release||thrust)forearm(c,near,y,offX,offY);
    c.save();
    c.translate(gx,gy);
    c.rotate(radians);
    const pivot=pole?Math.round(69+18*Math.min(1,Math.max(0,(angle+60)/44))):80;
    if(weapon==='bow')c.scale(.91,.91);
    if(action?.depth)c.scale(action.depth,1);
    if(action?.orbit)c.scale(.25+.75*Math.abs(Math.cos(turn)),1);
    if(showEffects)streak(c,weapon,action);
    c.drawImage(sprites.armory,finish*160,(pulling?8:row)*112,160,112,-pivot,-56,160,112);
    if(pulling){
      c.fillStyle='#22152e';c.fillRect(-42,-6,58,4);
      c.fillStyle='#ffe4a1';c.fillRect(-42,-5,58,2);
      c.fillStyle='#edfbff';c.fillRect(13,-7,4,6);c.fillRect(17,-5,4,2);
      c.fillStyle='#f9ad46';c.fillRect(-40,-7,6,2);c.fillRect(-40,-3,6,2);
    }
    c.restore();
    if(weapon!=='shield')glove(grip,gx,gy);
    if(pulling||release||thrust)glove(near,offX,offY);
    if(behind)torso();
    const cast=action?.cast;
    if(cast){
      const x=free+action.handX,handY=y+action.handY;
      forearm(c,free,y,x,handY);
      glove(free,x,handY);
      if(showEffects){
        c.save();
        c.translate(x,handY);
        c.rotate(action.palm*rad);
        c.globalAlpha*=cast;
        c.fillStyle='#'+(action.castTint||action.tint).toString(16).padStart(6,'0');
        c.fillRect(1,-5,9,10);
        c.fillRect(-2,-2,15,4);
        c.fillStyle='#fffde0';
        c.fillRect(4,-8,2,16);
        c.fillRect(-3,-1,17,2);
        c.fillRect(3,-2,5,5);
        c.restore();
      }
    }
    c.restore();
  }
  return {draw};
})();

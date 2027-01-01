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
  function draw(c,profile,weapon,pose=0){
    if(!sprites.students.naturalWidth||!sprites.armory.naturalWidth)return;
    const {id,look}=profile;
    const [near,far,y,legacyFinish]=grips[look?.body??id];
    const finish=look?.gear??legacyFinish;
    const [dx,dy,rear,front]=motion[pose];
    const source=look?Appearance.compose(look):sprites.students;
    const x0=look?0:id%12*96, y0=look?0:Math.floor(id/12)*96;
    c.save();
    c.imageSmoothingEnabled=false;
    c.translate(dx-48,dy-94);
    const body=(x,y,w,h)=>c.drawImage(source,x0+x,y0+y,w,h,x,y,w,h);
    if(pose===0){
      body(0,0,96,96);
    }else{
      // The upper tunic covers the leg joints. The feet are planted during idle.
      for(const [left,knee,angle] of [[0,29,rear],[48,69,front]]){
        c.save();
        c.translate(knee,76);
        c.rotate(angle);
        c.translate(-knee,-76+(pose===1?2:0));
        body(left,74,48,22);
        c.restore();
      }
      body(0,0,96,78);
    }
    const row=Students.keys.indexOf(weapon);
    if(row<0){c.restore();return}
    const draw=pose===6, strike=pose===7;
    const grip=weapon==='sword'?near:far;
    let gx=grip,gy=y,angle;
    if(weapon==='sword'){
      angle=[30,27,21,33,26,37,-109,-5][pose];
      if(draw){gx-=5;gy-=9}
      if(strike){gx=far+14;gy-=10}
    }else if(weapon==='spear'){
      angle=[-60,-57,-37,-29,-35,-27,-18,-4][pose];
      if(draw){gx-=15;gy-=3}
      if(strike){gx+=13;gy-=10}
    }else{
      angle=[11,9,12,15,12,11,0,-4][pose];
      if(draw||strike){gx+=26;gy-=14}
    }
    // Extend the bracer from the belt towards the grip during the attack.
    if(draw||strike){
      for(const [color,width] of [['#190f24',10],['#5d3441',7],['#b1693e',3]]){
        c.strokeStyle=color;c.lineWidth=width;
        c.beginPath();c.moveTo(grip,y);c.lineTo(gx,gy);c.stroke();
      }
    }
    c.save();
    c.translate(gx,gy);c.rotate(angle*Math.PI/180);
    // Rest the bow with the string outside the silhouette, then turn it to aim.
    if(weapon==='bow'&&!draw&&!strike)c.scale(-1,1);
    const pivot=weapon==='spear'?(pose>5?87:69):80;
    if(weapon==='bow'&&!draw&&!strike)c.scale(.86,.86);
    c.drawImage(sprites.armory,finish*160,row*112,160,112,-pivot,-56,160,112);
    if(weapon==='bow'&&draw){
      c.fillStyle='#22152e';c.fillRect(-36,-3,54,4);
      c.fillStyle='#ffe4a1';c.fillRect(-35,-2,52,2);
      c.fillStyle='#edfbff';c.fillRect(14,-4,4,6);c.fillRect(18,-2,3,2);
    }
    c.restore();
    // Reuse the individual glove's original highlights over the handle.
    c.save();
    c.translate(gx-grip,gy-y);
    body(grip-4,y-3,8,6);
    c.restore();c.restore();
  }
  return {draw};
})();

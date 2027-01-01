// Key poses in sprite pixels. Zero is contact for melee, release for bows.
// [ms, hip x, hip y, forward step, grip x/y offset, weapon degrees, trail strength]
const Attack=(()=>{
  const keys={
    '':[[-235,0,0,0,0,0,0,0],[-86,-4,2,0,-5,-7,0,0],[0,6,0,7,25,-12,0,0],
      [55,6,0,7,25,-12,0,0],[260,0,0,0,0,0,0,0]],
    sword:[
      [-330, 0,0,0,  0,  0,  30,0],
      [-260,-2,1,0, -6,-10,  56,0],
      [-230,-3,2,0,-10,-20,  90,0],
      [-160,-6,4,0,-13,-19, 172,0],
      [-100,-7,4,0,-12,-20, 221,0],
      [ -72,-6,3,2, -9,-20, 225,0],
      [ -36, 0,0,5,  3,-27, 270,.4],
      [   0, 8,1,9, 29,-15, 350,1],
      [  43, 8,1,9, 29,-15, 350,.85],
      [ 100, 9,4,9, 26, -9, 386,.45],
      [ 154, 8,4,9, 21,-10, 396,0],
      [ 233, 4,2,7, 13, -8, 393,0],
      [ 323,-1,0,1, -1, -3, 382,0],
      [ 405, 0,0,0,  0,  0, 390,0]
    ],
    spear:[
      [-300, 0,0,0,  0,  0,-60,0],
      [-226,-2,1,0, -5, -1,-47,0],
      [-125,-7,4,0,-14, -6,-14,0],
      [ -85,-7,4,0,-15, -8, -8,0],
      [ -52,-4,3,5, -8, -9, -6,.15],
      [   0, 9,2,12,14,-11, -4,1],
      [  58, 9,2,12,14,-11, -4,.65],
      [ 117, 7,3,12,10, -9,  0,.24],
      [ 206, 2,3,7, -7, -6,-14,0],
      [ 320,-1,0,0, -2, -1,-64,0],
      [ 400, 0,0,0,  0,  0,-60,0]
    ],
    bow:[
      [-320, 0,0,0, 21,-6,  40,0],
      [-260,-1,2,0, 23,-8,  32,0],
      [-180,-2,1,2, 30,-12,  9,0],
      [-116,-3,0,3, 34,-16,  0,0],
      [ -25,-3,0,3, 34,-16,  0,0],
      [   0,-4,0,3, 36,-16, -3,0],
      [  55,-5,1,3, 36,-15, -6,0],
      [ 137,-3,1,3, 32,-13,  4,0],
      [ 244, 0,1,0, 23, -6, 43,0],
      [ 332, 0,0,0, 21, -6, 40,0]
    ]
  };
  function sample(weapon,time){
    const timeline=keys[weapon];
    if(!timeline||time<timeline[0][0]||time>=timeline.at(-1)[0])return 0;
    const i=timeline.findIndex(k=>k[0]>time);
    const a=timeline[i-1],b=timeline[i];
    const phase=(time-a[0])/(b[0]-a[0]);
    const [,dx,dy,step,x,y,angle,trail]=a.map((value,j)=>value+(b[j]-value)*phase);
    return {dx:Math.round(dx),dy:Math.round(dy),step:Math.round(step),
      x:Math.round(x),y:Math.round(y),angle,trail,time,
      drawn:weapon==='bow'&&time>=-155&&time<0};
  }
  function spell(weapon,time){
    if(time< -280||time>=320)return 0;
    const rest=sample(weapon,keys[weapon][0][0]);
    const amount=Math.sin(Math.PI*(time+280)/600)**2;
    return {...rest,time,dy:Math.round(-3*amount),cast:amount};
  }
  function flight(weapon,fx){
    if(weapon!=='bow')return 0;
    if(!fx)return 200;
    if(fx==='snipe')return 80;
    return fx==='rain'?250:270;
  }
  // The simulation stores impacts. Animation is a pure function of the seek position.
  // An impact over time is not a new attack. Prefer an actual cast over its other hits.
  function active(weapon,tick,events,casts,skills){
    let best;
    for(const event of events){
      if(event.from!=='leon')continue;
      const skill=skills[event.skill];
      if(skill&&!casts.some(c=>c.skill===event.skill&&c.tick===event.tick))continue;
      if(skill?.group==='magic')continue;
      const time=(tick-event.tick)*100+flight(weapon,skill?.fx);
      if(best&&Math.abs(time)>=Math.abs(best.pose.time))continue;
      const pose=sample(weapon,time);
      if(pose)best={event,pose};
    }
    if(best)return best;
    // A spell may produce a cast with no damage event (e.g. a shield).
    for(const event of casts){
      if(skills[event.skill]?.group!=='magic')continue;
      const pose=spell(weapon,(tick-event.tick)*100);
      if(pose)return {pose,event};
    }
  }
  // Recoil is visual only. It peaks just after contact, then settles back into stance.
  function recoil(ms){
    return ms<0||ms>=180?0:ms<36?ms/36:(1-(ms-36)/144)**2;
  }
  return {sample,spell,flight,active,recoil};
})();
if(typeof module!=='undefined')module.exports=Attack;

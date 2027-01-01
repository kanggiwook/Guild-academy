// Wide-field combat only. Keep decisions and temporary waypoints out of saves.
// Each action commits to a destination for several ticks unless an attack is due.
const Tactics = (() => {
  const dist=(u,t)=>Math.hypot(t.x-u.x,t.y-u.y);
  const alive=u=>u.hp>0;
  const nearest=(u,list)=>list.reduce((a,b)=>!a||dist(u,b)<dist(u,a)?b:a,null);
  const clamp=(n,lo,hi)=>Math.max(lo,Math.min(n,hi));
  const metricsFor={'측면 진입':'flanks','측면 압박':'flanks','거리 확보':'retreats',
    '진로 차단':'intercepts','엄폐 이동':'repositions','우회':'repositions','재배치':'repositions','합류':'repositions'};
  // Local coordinates relative to a line of approach. Positive side is clockwise.
  function offset(u,t,forward,side=0) {
    const d=dist(u,t)||1,dx=(t.x-u.x)/d,dy=(t.y-u.y)/d;
    return {x:u.x+dx*forward-dy*side,y:u.y+dy*forward+dx*side};
  }

  function create({arena,nav,units,allies,enemies,metrics,tactic,options}) {
    const [leon,vet,herb]=allies;
    const [g1,g2,g3]=enemies;
    const doctrine=options.maneuver||'adaptive';
    const state=new Map();
    const clear=(u,p)=>nav.clear(u,p,10);
    const legal=p=>nav.walkable(p);
    let contact=null;
    for(const [i,u] of units.entries()){
      const ranged=u.range>=110;
      const side=((arena.seed+i)%2)?1:-1;
      state.set(u,{side,ranged,lock:0,plan:null,next:0,anchor:{x:u.x,y:u.y},lastTurn:0,
        victim:null,tracking:null,role:u===leon?doctrine:ranged?'kite':u===vet?'hold':u===g3?'flank':'adaptive'});
      u.intent=u===herb?'대열 유지':u===g2?'경계':'행군';
      u.target=null;
    }
    Object.assign(metrics,{marchDistance:0,tacticalDistance:0,flanks:0,retreats:0,intercepts:0,repositions:0});
    metrics.speed=Math.round(leon.speed*10);
    metrics.marchSpeed=Math.round(march(leon)*10);

    function march(u) { return clamp(6.4+u.speed*.80,9.5,12); }
    function objective(u,tick,defaultTarget) {
      const b=state.get(u),ally=allies.includes(u);
      if(!ally&&u.taunted>tick&&alive(leon))return leon;
      const hostiles=(ally?enemies:allies).filter(alive);
      if(!hostiles.length)return null;
      // Intercept an attacker before it reaches a civilian or a ranged partner.
      const protectedUnit=u===leon&&tactic==='guard'?(herb||vet):u===vet?leon:null;
      let best=Infinity,chosen=null;
      for(const t of hostiles){
        const d=dist(u,t);
        let score=d;
        if(t===defaultTarget)score-=u===leon?230:165;
        if(t===b.victim&&b.lock>tick)score-=100;
        if(t.hp<=u.damage&&d<u.range+28)score-=180;
        if(d<=u.range&&nav.clear(u,t))score-=u.ready<=tick?180:70;
        if(protectedUnit&&alive(protectedUnit)){
          const threat=dist(protectedUnit,t);
          if(threat<270)score-=(270-threat)*1.5;
          if(t.target===protectedUnit.id&&threat<350)score-=90;
        }
        if(ally&&tactic==='front'&&t===g1)score-=180;
        if(ally&&u===vet&&t.target==='leon')score-=75;
        // A guard physically blocking the path draws attacks from pursuers.
        if(t===herb&&hostiles.some(a=>a!==herb&&dist(u,a)<85))score+=225;
        if(tick>455)score=d+(nav.clear(u,t)?0:65);
        if(score<best){best=score;chosen=t}
      }
      if(chosen!==b.victim){
        b.victim=chosen;b.lock=tick+12;b.plan=null;b.tracking=null;
      }
      return chosen;
    }

    function setPlan(b,goal,intent,until) {
      b.plan={goal,intent,until};
      return b.plan;
    }
    // Prefer a clear side rather than reversing direction on every update.
    function sidePoint(u,t,forward,width) {
      const b=state.get(u);
      let best=-Infinity,chosen;
      for(const sign of [b.side,-b.side]){
        const p=offset(u,t,forward,width*sign);
        if(!legal(p)||!clear(u,p))continue;
        const score=Math.min(nav.wallDistance(p),45)+(nav.clear(p,t)?35:0)-
          (nav.mud(p)?40:0)+(nav.cover(p)?55:0)+(sign===b.side?20:0);
        if(score>best){best=score;chosen=p}
      }
      return chosen;
    }
    function coverPoint(u,t) {
      if(nav.cover(u))return null;
      let best=100,point=null;
      for(const r of arena.cover){
        const p={x:clamp(u.x,r.x+9,r.x+r.w-9),y:clamp(u.y,r.y+9,r.y+r.h-9)};
        const travel=dist(u,p);
        if(travel>=best||dist(t,p)>u.range||dist(t,p)<80)continue;
        if(legal(p)&&clear(u,p)&&nav.clear(p,t)){best=travel;point=p}
      }
      return point;
    }
    // A crowd can close a corner even though the static visibility graph is open.
    // Score a fan of temporary exits by clearance, crowding and route progress.
    function escape(u,t,tick) {
      const b=state.get(u);
      let best=-Infinity,chosen;
      for(let i=0;i<12;i++){
        const a=i*Math.PI/6;
        const p=offset(u,t,60*Math.cos(a),60*Math.sin(a)*b.side);
        if(!legal(p)||!clear(u,p))continue;
        const crowded=units.some(v=>v!==u&&alive(v)&&dist(v,p)<38);
        const score=Math.min(60,nav.wallDistance(p))+.4*(dist(u,t)-dist(p,t))+
          (nav.clear(p,t)?60:0)-(crowded?120:0);
        if(score>best){best=score;chosen=p}
      }
      if(!chosen)return;
      b.side*=-1;
      b.tracking=null;
      return setPlan(b,chosen,'재배치',tick+11);
    }

    function step(u,t,goal,intent,tick,limit=Infinity) {
      const b=state.get(u);
      if(tick<u.rooted){u.intent='속박';return}
      const d=dist(u,t),fast=d>240&&intent!=='재배치'&&intent!=='순찰';
      const mud=nav.mud(u);
      let amount=fast?march(u):u.speed;
      if(u.slowed>tick)amount*=.5;
      if(mud)amount*=u===leon ? .60+(clamp(options.attrs?.기동??10,1,20)-10)*.025 : .60;
      if(u===leon){
        if(mud)metrics.mudTicks++;
        if(!nav.clear(u,t))metrics.blockedTicks++;
      }
      u.intent=intent;
      const moved=nav.move(u,goal,Math.min(amount,limit),units);
      if(u===leon){
        if(fast)metrics.marchDistance+=moved;
        const action=metricsFor[intent];
        if(action){
          metrics.tacticalDistance+=moved;
          if(b.action!==intent||tick-b.lastMove>3){b.action=intent;b.travel=0}
          b.lastMove=tick;
          if(b.travel<16&&b.travel+moved>=16)metrics[action]++;
          b.travel+=moved;
        }
      }
      // Detect oscillation by net displacement, not accumulated foot travel.
      if(!b.tracking)b.tracking={x:u.x,y:u.y,tick};
      if(tick-b.tracking.tick>=9){
        if(dist(u,b.tracking)<15&&dist(u,goal)>22)escape(u,t,tick);
        b.tracking=null;
      }
    }

    function escort(u,tick) {
      const team=[leon,vet].filter(alive);
      const threat=nearest(u,enemies.filter(alive));
      if(!threat||!team.length)return;
      const ally=nearest(u,team),d=dist(u,threat);
      u.target=ally.id;
      if(d<155&&tick<475){
        const back=sidePoint(u,threat,-55,36);
        if(back&&dist(back,ally)<210){step(u,threat,back,'대피',tick);return}
      }
      if(dist(u,ally)>145){
        const behind=offset(ally,nearest(ally,enemies.filter(alive)),-95);
        const goal=legal(behind)?behind:ally;
        step(u,ally,goal,'대열 합류',tick);
      }else u.intent='대열 유지';
    }

    // The rear unit watches the second line until first contact. Its patrol is
    // interrupted by a threat, and a timer prevents indefinite separation.
    function patrol(u,t,tick) {
      if(u!==g2||tick>=185||(contact!==null&&tick>=contact+110)||dist(u,t)<415)return false;
      const b=state.get(u);
      if(!b.plan||b.plan.until<=tick){
        b.side*=-1;
        const home=b.anchor;
        const marker=offset(home,t,80,112*b.side);
        const goal=legal(marker)&&clear(u,marker)?marker:sidePoint(u,t,16,88)||home;
        if(legal(goal))setPlan(b,goal,'순찰',tick+28);
      }
      if(b.plan&&dist(u,b.plan.goal)>6)step(u,t,b.plan.goal,'순찰',tick);
      else u.intent='경계';
      return true;
    }

    function maneuver(u,t,tick,d) {
      const b=state.get(u),role=b.role;
      const readyIn=u.ready-tick;
      const partner=u===leon?vet:leon;
      const teammate=allies.includes(u)&&alive(partner);
      // Break a losing duel to regroup. Once committed to an exit, follow it
      // unless a new opponent forces close contact.
      if(teammate&&u.hp<u.maxHp*.38&&d<145&&dist(u,partner)>145&&tick>b.lastTurn+70){
        b.lastTurn=tick;
        return setPlan(b,partner,'합류',tick+15);
      }
      if(d>u.range+50){
        const guard=u===leon&&tactic==='guard'?(herb||vet):u===vet?leon:null;
        if(guard&&alive(guard)&&t.target===guard.id&&dist(guard,t)<390&&d<320){
          const pivot=offset(t,guard,Math.min(65,dist(t,guard)*.4));
          if(legal(pivot)&&dist(u,pivot)>24)return setPlan(b,pivot,'진로 차단',tick+8);
        }
        if((role==='flank'||u.type==='wolf')&&d<425&&d>145){
          const point=sidePoint(u,t,Math.min(116,d*.5),96);
          if(point)return setPlan(b,point,'측면 진입',tick+16);
        }
        if(b.ranged&&d<310){
          const point=coverPoint(u,t);
          if(point)return setPlan(b,point,'엄폐 이동',tick+12);
        }
        return null;
      }
      if(role==='hold') {
        const behind=herb||partner;
        if(alive(behind)&&readyIn>=4&&d<=u.range&&dist(t,behind)<240){
          const point=offset(t,behind,u.range*.86);
          if(legal(point)&&clear(u,point)&&dist(u,point)>29)return setPlan(b,point,'진로 차단',tick+Math.min(9,readyIn));
        }
        return null;
      }
      if(b.ranged&&readyIn>2&&!nav.cover(u)){
        const point=coverPoint(u,t);
        if(point)return setPlan(b,point,'엄폐 이동',tick+Math.min(readyIn,12));
      }
      if(readyIn<3||d>u.range+10)return null;
      if(role==='kite'||(b.ranged&&role!=='flank')){
        const retreat=d<u.range*.75||!b.ranged;
        const forward=retreat?-Math.min(70,(readyIn-2)*u.speed*.62):10;
        const point=sidePoint(u,t,forward,b.ranged?48:24);
        if(point)return setPlan(b,point,retreat?'거리 확보':'재배치',tick+Math.min(readyIn-1,b.ranged?10:6));
      }
      if(role==='flank'||u.swings%2===1||nav.wallDistance(u)<38){
        const point=sidePoint(u,t,Math.min(24,d*.45),Math.min(66,d*.96));
        if(point)return setPlan(b,point,'측면 압박',tick+Math.min(readyIn-1,10));
      }
      return null;
    }

    // Return a target only when the caller may resolve a normal attack this tick.
    function act(u,tick,defaultTarget) {
      if(u===herb){escort(u,tick);return}
      const t=objective(u,tick,defaultTarget);
      const b=state.get(u);
      u.target=t?.id||null;
      if(!t)return;
      const d=dist(u,t);
      if(d<245&&contact===null)contact=tick;
      if(patrol(u,t,tick))return;
      if(b.plan?.intent==='순찰')b.plan=null;
      const ready=u.ready<=tick;
      const inRange=d<=u.range&&nav.clear(u,t);
      if(inRange&&ready){
        b.plan=null;b.tracking=null;
        u.intent=b.ranged?'조준 사격':'근접 타격';
        return t;
      }
      if(b.plan&&(tick>=b.plan.until||dist(u,b.plan.goal)<7||tick>465))b.plan=null;
      if(!b.plan&&tick>=b.next&&tick<=465){
        const order=maneuver(u,t,tick,d);
        if(order)b.next=order.until+(order.intent==='측면 진입'?30:4);
      }
      if(b.plan){
        step(u,t,b.plan.goal,b.plan.intent,tick);
      }else if(!inRange){
        const direct=nav.clear(u,t);
        const intent=!direct&&d<300?'우회':d>240?'행군':b.ranged?'사선 확보':'압박';
        step(u,t,t,intent,tick,direct?d-u.range+.2:Infinity);
      }else{
        u.intent=b.role==='hold'?'진형 유지':b.ranged?'재장전':'다음 공격';
        b.tracking=null;
      }
    }

    function finish(){
      metrics.marchDistance=Math.round(metrics.marchDistance);
      metrics.tacticalDistance=Math.round(metrics.tacticalDistance);
    }
    return {act,finish};
  }

  return {create};
})();
if(typeof module!=='undefined')module.exports=Tactics;

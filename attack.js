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
  // Each row is [skill, movement, wind-up ms, extension px, angle °, grip height px,
  // ...later impacts in ms]. Follow-ups share their timing with the combat rules.
  const kinds={
    cut:'가로 베기',thrust:'직선 찌르기',overhead:'내려찍기',spin:'회전 베기',
    leap:'도약 공격',low:'하단 쓸기',rise:'올려치기',dash:'돌진 공격',hook:'걸어 당기기',
    guard:'방어 자세',parry:'받아치기',cross:'교차 베기',reverse:'역수 공격',
    recoil:'후퇴 공격',smash:'지면 강타',twirl:'무기 회전',plant:'세워 막기',
    throw:'어깨 위 투척',drill:'나선 찌르기',bash:'밀어치기',drive:'연속 찌르기',
    aim:'조준 사격',volley:'고각 사격',quick:'속사',kneel:'무릎 사격',evade:'후퇴 사격',
    push:'손바닥 발사',gather:'끌어당기기',lift:'들어 올리기',drop:'내리누르기',
    ward:'결계 전개',circle:'원 그리기',channel:'집중 발사',ground:'지면 시전',
    toss:'곡선 투척',blink:'도약 시전',bless:'축복 시전',flick:'손목 튕기기'
  };
  const catalog=new Map();
  function define(group,rows){
    for(const [id,kind,windup,reach,angle,height,...later] of rows){
      catalog.set(id,{id,group,kind,label:kinds[kind],windup,reach,angle,height,hits:[0,...later]});
    }
  }
  define('sword',[
    ['cleave','cut',320,32,-8,-14],
    ['rush','dash',260,34,-10,-12],
    ['riposte','guard',280,20,-68,-11],
    ['execute','leap',425,30,18,-19],
    ['flurry','cross',270,28,-15,-15,300,600],
    ['rend','rise',310,29,-21,-17],
    ['duel','thrust',300,34,-9,-19],
    ['avenger','parry',340,28,-28,-12],
    ['wheel','spin',470,33,-3,-12,800],
    ['fang','cut',240,35,11,-18],
    ['pommel','reverse',255,38,161,-14],
    ['rescue','dash',355,33,15,-20],
    ['shred','overhead',325,33,-6,-11],
    ['tide','low',395,30,9,-7],
    ['oath','plant',375,17,-79,-20],
    ['moon','rise',405,28,-33,-16],
    ['blitz','drive',210,31,-12,-18,200,400],
    ['fissure','smash',430,32,27,-8],
    ['sentinel','parry',390,26,-49,-10],
    ['vortex','spin',395,28,-23,-9],
    ['vamp','hook',325,30,-16,-19],
    ['scissor','cross',340,29,5,-21,700],
    ['fervor','twirl',410,18,-60,-14],
    ['verdict','overhead',475,35,13,-15],
    ['jab','thrust',245,37,0,-14],
    ['overhead','overhead',410,31,7,-16]
  ]);
  define('spear',[
    ['pierce','thrust',300,23,-4,-13],
    ['sweep','cut',380,20,6,-17],
    ['pin','low',310,19,14,-9],
    ['skewer','dash',350,26,-6,-12],
    ['thrust','drive',280,22,0,-15,500],
    ['banner','plant',400,5,-86,-14],
    ['harpoon','hook',380,28,-2,-12],
    ['palisade','guard',320,13,-48,-18],
    ['rampart','parry',360,19,-13,-12],
    ['angler','hook',310,22,18,-16],
    ['fork','rise',285,24,-15,-20],
    ['lance','dash',410,30,2,-17],
    ['briar','cut',310,24,-17,-13],
    ['anchor','smash',430,19,22,-9],
    ['serpent','drill',315,20,-12,-14],
    ['gale','drive',220,28,-7,-11,300,600,900],
    ['standard','plant',355,11,-69,-24],
    ['drill','drill',400,26,-4,-18,700],
    ['cast','throw',420,29,-8,-23],
    ['forked','cut',360,19,10,-19],
    ['hook','hook',345,16,-33,-9],
    ['stomp','smash',395,12,21,-4,1000],
    ['vanguard','thrust',220,25,-9,-8],
    ['trident','leap',385,23,12,-22]
  ]);
  define('bow',[
    ['double','quick',280,32,-3,-15,300],
    ['rain','volley',390,28,-46,-25],
    ['snipe','aim',465,39,-3,-20],
    ['venom','kneel',335,34,-8,-16],
    ['snare','kneel',350,31,9,-13],
    ['mark','aim',345,33,-12,-21],
    ['ricochet','quick',270,30,14,-11,600],
    ['hunter','aim',405,35,-6,-24],
    ['hawk','volley',365,32,-29,-21],
    ['barrage','quick',235,35,-6,-22,400,800,1200,1600],
    ['burst','volley',335,34,-35,-19],
    ['frostTip','kneel',380,37,4,-22],
    ['signal','volley',410,24,-57,-28],
    ['smoke','evade',295,27,-24,-18],
    ['needle','kneel',425,39,-2,-19],
    ['longbow','aim',485,40,-11,-23],
    ['toxic','volley',310,31,-22,-16],
    ['resin','quick',250,38,7,-21],
    ['feint','evade',245,33,-9,-20],
    ['bounty','aim',395,38,6,-21],
    ['harrier','evade',325,35,-1,-17,500],
    ['windshot','quick',210,39,-14,-23],
    ['beacon','volley',375,30,-40,-26],
    ['corrode','kneel',320,33,-15,-18]
  ]);
  define('dagger',[
    ['knifeRush','dash',230,35,-4,-10],
    ['twinCut','cross',180,32,6,-14,200],
    ['kidney','thrust',195,36,-10,-13],
    ['ankle','low',250,35,17,-4],
    ['fade','recoil',200,31,-19,-16],
    ['needleFan','twirl',280,27,-11,-13],
    ['viper','drill',240,38,12,-21],
    ['cutpurse','hook',205,31,8,-11],
    ['stiletto','drive',175,35,-3,-15,200,400,600],
    ['sidestep','parry',255,27,-34,-14],
    ['nightfall','leap',305,33,14,-16,400],
    ['vendetta','reverse',270,35,81,-19]
  ]);
  define('axe',[
    ['chop','overhead',365,27,-12,-17],
    ['crescent','rise',350,33,-28,-12],
    ['beard','hook',355,36,-22,-14],
    ['cyclone','spin',445,30,-12,-13,500,1000],
    ['sunder','smash',400,30,4,-17],
    ['hew','cut',410,35,-4,-20],
    ['wildFury','cross',310,27,-17,-18,500],
    ['stump','low',345,30,1,-10],
    ['splitRock','leap',480,29,5,-16],
    ['axeGuard','guard',335,26,-58,-15],
    ['redArc','rise',395,33,-16,-20],
    ['timber','overhead',490,34,-1,-20]
  ]);
  define('hammer',[
    ['slam','overhead',420,31,-14,-14],
    ['tremor','smash',395,32,13,-11],
    ['mallet','overhead',350,34,-26,-18],
    ['anvil','leap',495,29,7,-17],
    ['quakeRing','spin',480,30,4,-16],
    ['rattle','cut',390,32,-18,-13],
    ['drive','smash',430,29,-7,-12,800],
    ['ram','dash',360,35,-1,-13],
    ['blacksmith','plant',415,20,-80,-17],
    ['upheaval','rise',460,32,-8,-14],
    ['bell','twirl',470,29,-23,-20],
    ['crusher','overhead',510,35,5,-18]
  ]);
  define('shield',[
    ['bash','bash',245,28,-9,-9],
    ['bulwark','guard',375,23,-4,-14],
    ['intercept','dash',310,26,9,-19],
    ['provoke','plant',385,17,22,-21],
    ['reboundGuard','parry',305,26,-22,-11],
    ['shieldWall','guard',430,30,5,-9],
    ['shieldRush','dash',365,33,-8,-12],
    ['rim','overhead',320,26,34,-14],
    ['refuge','plant',335,19,-24,-10],
    ['ironLine','bash',400,33,-13,-15],
    ['buckler','rise',275,29,-35,-13],
    ['lastStand','guard',455,24,-17,-22]
  ]);
  define('staff',[
    ['staffJab','thrust',260,20,-2,-11],
    ['poleSweep','low',340,20,9,-6],
    ['vault','leap',410,27,8,-17],
    ['willow','parry',325,23,-26,-17],
    ['windmill','twirl',385,19,-18,-10,500],
    ['staffLock','hook',375,22,-29,-13],
    ['warding','guard',340,18,-42,-17],
    ['pressure','drill',250,29,-11,-15],
    ['resonance','spin',435,23,-15,-12,900],
    ['flow','cross',290,20,1,-19,300,600],
    ['focusStaff','plant',355,13,-82,-21],
    ['moonStaff','rise',385,27,-32,-14]
  ]);
  // For spells the extension, heading and height describe the free casting hand.
  define('magic',[
    ['fireball','toss',320,31,-18,-14],
    ['meteor','drop',470,23,30,-8],
    ['forge','ground',355,16,20,-4],
    ['wildfire','circle',395,33,14,-11],
    ['ash','flick',245,27,-17,-16],
    ['ember','toss',250,28,-9,-21],
    ['flare','channel',365,34,-4,-18],
    ['pyre','lift',400,24,-59,-29],
    ['torch','ward',340,26,-48,-18],
    ['blaze','circle',450,31,-20,-23],
    ['phoenix','bless',430,16,-79,-37],
    ['fuse','flick',265,22,14,-13],
    ['nova','circle',360,24,-15,-18],
    ['icicle','push',280,33,-6,-16,800],
    ['glacier','lift',455,29,-42,-21],
    ['hail','drop',385,30,20,-16],
    ['winter','ward',410,17,-59,-25],
    ['rime','gather',320,30,5,-15],
    ['permafrost','ground',410,28,26,-2],
    ['shard','flick',215,33,1,-17],
    ['mirror','ward',295,25,-31,-21],
    ['crystal','lift',365,15,-66,-33],
    ['thaw','bless',375,27,-22,-18],
    ['iceberg','ground',470,31,7,-6],
    ['chain','push',275,34,-10,-22],
    ['thunder','drop',420,22,17,-11],
    ['static','flick',230,22,-22,-22],
    ['overload','channel',450,28,-4,-17],
    ['tempest','circle',420,26,-42,-26],
    ['bolt','blink',305,37,-6,-13],
    ['rod','lift',320,19,-77,-30],
    ['charge','gather',385,18,-10,-21],
    ['plasma','channel',365,37,2,-21],
    ['flash','flick',205,35,-4,-16],
    ['echo','push',265,31,-1,-12,800,1600],
    ['maul','drop',455,30,32,-4],
    ['quake','ground',395,32,32,1],
    ['boulder','toss',440,27,-23,-12],
    ['wall','lift',385,23,-32,-25],
    ['fault','push',340,34,11,-9],
    ['sand','circle',390,32,21,-8],
    ['clay','ward',345,18,-16,-18],
    ['spike','flick',260,30,22,-7,600],
    ['sink','gather',425,25,31,-9],
    ['obsidian','toss',295,34,-8,-19],
    ['fort','ward',455,23,-6,-26],
    ['golem','push',395,37,4,-15],
    ['strata','ground',480,22,48,2],
    ['haste','bless',280,24,-50,-22],
    ['gust','push',300,35,-13,-14],
    ['tailwind','lift',335,31,-33,-23],
    ['vacuum','gather',365,33,-3,-16],
    ['zephyr','bless',330,28,-14,-25],
    ['twister','circle',450,27,-40,-29],
    ['draft','lift',350,20,-75,-35],
    ['razor','flick',260,32,-23,-22],
    ['breeze','blink',270,33,-20,-18],
    ['vane','circle',315,33,-18,-13],
    ['squall','drop',385,27,29,-6],
    ['whistle','flick',240,27,-4,-20],
    ['mend','bless',355,24,-32,-28],
    ['aegis','ward',390,29,-51,-24],
    ['halo','circle',425,15,-70,-33],
    ['judgment','drop',465,28,15,-13],
    ['prism','toss',325,28,-23,-24],
    ['sunbeam','channel',395,38,-1,-18],
    ['oathLight','ward',355,17,-33,-20],
    ['grace','bless',445,20,-65,-32],
    ['radiance','lift',395,27,-52,-31],
    ['sanctuary','ward',470,30,-45,-28],
    ['crusade','blink',355,25,-17,-19],
    ['dawn','channel',440,28,-25,-28],
    ['drain','gather',410,32,-6,-19],
    ['curse','flick',335,24,-26,-17],
    ['assassin','blink',240,33,-12,-14,300],
    ['eclipse','lift',470,19,-72,-36],
    ['shade','blink',315,29,7,-9],
    ['plague','toss',360,33,-33,-23],
    ['shackle','gather',345,28,-22,-20],
    ['nightmare','ground',430,24,28,-4],
    ['specter','flick',305,35,-11,-18,500,1000],
    ['blood','gather',385,35,14,-15],
    ['void','circle',470,22,-8,-16],
    ['omen','drop',355,29,19,-7],
    ['vine','flick',280,29,26,-6],
    ['forest','bless',410,26,-43,-27],
    ['thorn','ward',320,25,-27,-14],
    ['spores','toss',345,32,-34,-24],
    ['nectar','bless',365,18,-23,-19],
    ['wolf','blink',375,31,-1,-13,400],
    ['swarm','toss',310,25,-12,-17,400,800,1200,1600],
    ['sapling','lift',325,19,-57,-24],
    ['oak','ward',415,24,-7,-14],
    ['ivy','gather',375,27,14,-12],
    ['lotus','circle',405,21,-59,-34],
    ['fangs','push',260,33,3,-11]
  ]);
  function profile(skill){
    return catalog.get(typeof skill==='string'?skill:skill?.id);
  }
  function name(skill){return profile(skill)?.label || '기본 공격'}
  const idle={
    '':[0,0,0], sword:[0,0,30], spear:[0,0,-60], bow:[21,-6,40],
    dagger:[0,-3,21], axe:[0,-6,13], hammer:[1,-6,16],
    shield:[6,-7,-9], staff:[0,-2,-68]
  };
  const basics={dagger:'kidney',axe:'chop',hammer:'slam',shield:'bash',staff:'staffJab'};
  const bowFlight={snipe:80,hawk:80,longbow:80,rain:250,burst:250};
  const clamp=n=>Math.min(1,Math.max(0,n));
  const round=Math.round;
  function flight(weapon,fx){
    if(weapon!=='bow')return 0;
    if(!fx)return 200;
    if(fx==='snipe')return 80;
    return fx==='rain'?250:270;
  }
  // Contact-relative keyframes. Optional columns after trail are torso inclination,
  // height off the ground and rotation around the vertical axis (not a wrist spin).
  function interpolate(track,time){
    if(!track||time<track[0][0]||time>=track.at(-1)[0])return 0;
    const i=track.findIndex(k=>k[0]>time);
    const a=track[i-1],b=track[i],u=(time-a[0])/(b[0]-a[0]);
    const value=j=>(a[j]||0)*(1-u)+(b[j]||0)*u;
    return {dx:round(value(1)),dy:round(value(2)),step:round(value(3)),
      x:round(value(4)),y:round(value(5)),angle:value(6),trail:value(7),
      lean:value(8),lift:round(value(9)),turn:value(10),time};
  }
  // Build once per move and striking hand. The same keys run backwards on seek.
  const tracks=new Map();
  function melee(weapon,p,n,phase){
    const config=weapon+'-'+p.id+'-'+(n%2);
    let track=tracks.get(config);
    const kind=p.kind==='cross'?(n%2?'rise':'diagonal'):p.kind;
    if(!track){
      const [ix,iy,idleAngle]=idle[weapon];
      const rest=[0,0,0,ix,iy,idleAngle];
      const pole=weapon==='spear'||weapon==='staff';
      const r=p.reach-(n%2?3:0),a=p.angle+(n%2?(p.kind==='cross'?-23:9):0);
      const y=p.height+(n%2?5:0);
      // Milestones are load, advance, impact, follow-through and recovery.
      let load,advance,hit,follow;
      let finish=rest;
      let hold=.14;
      const lead=pole?8:19;
      switch(kind){
        case 'thrust':
        case 'drive':
        case 'dash':
        case 'bash': {
          const dash=kind==='dash',bash=kind==='bash';
          const shift=dash?16:bash?12:9;
          load=[dash?-11:-6,dash?7:3,0,-13,y+3,a+(bash?-19:0),0,-7];
          advance=[-2,3,5,-3,y,a,.15,1];
          hit=[shift,1,shift+5,r,y,a,1,dash?12:7];
          follow=[shift-2,3,shift+3,r-6,y+2,a+3,.37,5];
          break;
        }
        case 'overhead':
        case 'smash':
        case 'leap': {
          const hop=kind==='leap', heavy=kind==='smash';
          load=[-7,hop?6:1,0,-6,weapon==='axe'?-24:-30,heavy?-145:-131,0,-9,hop?6:0];
          advance=[0,-2,5,lead,pole?-26:-24,-89,.35,1,hop?19:0];
          hit=[8,heavy?7:3,12,r,y,a,1,heavy?14:9,hop?5:0];
          follow=[9,6,12,r-3,y+4,Math.min(a+15,23),.3,11];
          hold=heavy?.23:.15;
          break;
        }
        case 'spin':
          // Swing through the far side, present the back and cross on the near side.
          load=[-5,5,-3,pole?12:24,-12,-11,.45,4,0,145];
          advance=[2,1,5,pole?17:28,-17,-4,.8,-3,4,265];
          hit=[9,2,13,r,y,a,1,9,0,360];
          follow=[7,5,12,r-6,y+2,a+12,.45,10,0,391];
          finish=[...rest,0,0,0,360];
          break;
        case 'twirl':
          load=[-3,3,0,0,-11,-185,0,-5];
          advance=[0,-1,4,lead,-15,-314,.65,4];
          hit=[7,0,9,r,y,a-360,1,7];
          follow=[6,1,8,r-2,y-5,a-442,.55,2];
          finish=[0,0,0,ix,iy,idleAngle-360];
          break;
        case 'rise':
        case 'low': {
          const low=kind==='low';
          load=[-8,6,0,-9,low?-2:1,low?8:35,0,-3];
          advance=[1,7,6,6,1,low?16:25,.25,8];
          hit=[9,low?8:-1,13,r,y,a,1,low?12:-4,low?0:4];
          follow=[6,low?5:0,10,r-5,low?y-3:y-10,a-(low?22:48),.5,low?5:-6];
          break;
        }
        case 'hook':
        case 'drill':
        case 'recoil': {
          const drill=kind==='drill',recoil=kind==='recoil';
          load=[-4,3,0,-8,drill?2:-16,a-32,0,-5];
          advance=[0,0,4,r-13,y-9,a+11,.35,1];
          hit=[10,2,13,r,y,a,1,9];
          follow=[recoil?-9:drill?6:-5,2,recoil?-5:5,drill?r-3:0,y+8,a+(drill?17:35),.4,-7,recoil?8:0];
          break;
        }
        case 'guard':
        case 'plant':
        case 'parry': {
          const block=kind==='guard',high=kind==='plant';
          load=[-6,4,0,-3,-12,high?-35:-59,0,-8];
          advance=[-3,3,4,r-9,y-6,a-19,0,1];
          hit=[block?-2:4,block?6:1,8,r,y,a,high?0:block?.25:1,4];
          follow=[block?-3:2,3,6,r-4,y+2,a+(block?4:20),0,-2];
          hold=kind==='parry'?.12:.36;
          break;
        }
        case 'throw':
          load=[-8,0,0,-19,-29,9,0,-12];
          advance=[-1,-2,7,1,-32,-14,.3,3,7];
          hit=[11,-1,14,r,y,a,1,10,5];
          follow=[9,4,11,13,-9,6,.32,9];
          break;
        case 'reverse':
          load=[-6,1,0,-6,-22,76,0,-8];
          advance=[0,0,4,13,-24,110,.3,3];
          hit=[8,2,11,r,y,a,1,10];
          follow=[6,5,8,r-9,y+4,a+19,.36,7];
          break;
        case 'cut': // A flat sweep starts behind the hip and opens out at waist level.
          load=[-7,4,0,-14,-9,-10,0,-6];
          advance=[-2,2,4,3,-12,-12,.4,2];
          hit=[9,2,12,r,y,a,1,9];
          follow=[8,4,12,r-4,y+4,a+14,.49,11];
          break;
        default: // Diagonal cut
          load=[-8,3,1,-12,-19,-129,0,-8];
          advance=[-1,0,5,lead,-24,-65,.42,2];
          hit=[9,2,11,r,y,a,1,9];
          follow=[8,5,12,r-4,y+4,a+26,.38,8];
      }
      track=[[-1,...rest],[-.47,...load],[-.17,...advance],[0,...hit],
        [hold,...hit],[hold+.2,...follow],[1,...finish]];
      tracks.set(config,track);
    }
    const pose=interpolate(track,phase);
    if(!pose)return 0;
    if(kind!=='spin'&&kind!=='twirl'){
      pose.trail*=clamp((phase+.23)/.12)*clamp((.58-phase)/.2);
    }
    pose.linear=['thrust','drive','dash','bash','throw','drill','hook'].includes(kind);
    if(kind==='cut'){
      pose.sweep=clamp((phase+.65)/.78);
      pose.depth=.35+.65*clamp((phase+.33)/.33);
    }
    pose.upward=kind==='rise';
    pose.guard=kind==='guard'||kind==='plant';
    pose.orbit=kind==='spin';
    return pose;
  }
  function shoot(p,n,t){
    const kind=p.kind, crouch=kind==='kneel', jump=kind==='evade';
    const angle=p.angle+(n%2?6:0);
    const dx=jump?-10:crouch?3:-4,dy=crouch?8:0;
    const y=p.height+(n%2?3:0);
    const x=p.reach-(n%2?4:0);
    const hold=kind==='aim'?.6:kind==='quick'?.36:.48;
    const rest=[0,0,0,...idle.bow];
    const pose=interpolate([
      [-1,...rest],[-.75,-1,3,1,25,-8,23,0,-3],
      [-hold,dx,dy,5,x-2,y,angle+2,0,-3,jump?4:0],
      [0,dx,dy,6,x,y,angle,0,-4,jump?10:0],
      [.14,dx-3,dy+1,6,x,y-2,angle-7,0,-8,jump?11:0],
      [.5,-1,dy/2,3,x-3,y+6,angle+11,0,-2],[1,...rest]
    ],t);
    if(pose)pose.drawn=t>=-hold&&t<0;
    return pose;
  }
  function magic(weapon,p,n,t){
    const [ix,iy,angle]=idle[weapon];
    const u=t<0?1+t:1-t;
    const cast=Math.sin(Math.PI*u/2);
    const lead=t<0?Math.sin(Math.PI*u):0;
    const kick=clamp((t+.25)/.25)*clamp((.45-t)/.45);
    let x=p.reach*cast, y=p.height*cast;
    let lean=0,dy=0,lift=0;
    switch(p.kind){
      case 'push': x-=lead*19; y-=lead*12; lean=9*kick; break;
      case 'gather': x+=lead*16-16*kick; y-=lead*11; lean=-7*kick; break;
      case 'lift': x+=lead*14; y+=lead*16; dy=6*lead; lift=5*kick; break;
      case 'drop': x-=lead*9; y-=lead*32; dy=6*kick; lean=10*kick; break;
      case 'ward': x-=lead*20; y-=lead*14; dy=5*cast; lean=-6*cast; break;
      case 'circle': x+=lead*18*Math.cos(t*7); y+=lead*22*Math.sin(t*7); break;
      case 'channel': x-=lead*24; y+=lead*6; dy=3*cast; lean=-9*lead+5*kick; break;
      case 'ground': y-=lead*23; lean=14*kick; dy=10*kick; break;
      case 'toss': x-=lead*22; y-=lead*26; lean=8*(kick-lead); break;
      case 'blink': lift=13*cast; x-=lead*11; lean=11*cast; break;
      case 'bless': lift=4*cast; x-=lead*14; y+=lead*7; lean=-5*cast; break;
      case 'flick': x-=lead*15; y+=lead*16; lean=5*kick; break;
    }
    const left=weapon==='bow'||weapon==='spear'||weapon==='staff'||weapon==='shield';
    const staff=weapon==='staff';
    return {
      dx:round((p.reach-20)*.38*kick-3*lead),dy:round(dy),lean,lift:round(lift),step:round(6*kick),
      x:round(ix+(staff?16:-7)*cast),y:round(iy-(staff?15:5)*cast),
      angle:angle+(staff?p.angle-angle:left?-9:17)*cast,trail:0,
      cast,handX:round(x+cast*(left?8:0)),handY:round(y+(n%2?4:0)),
      palm:p.angle
    };
  }
  function sample(weapon,time){
    if(basics[weapon])return motion(weapon,basics[weapon],time);
    const pose=interpolate(keys[weapon],time);
    if(!pose)return 0;
    pose.drawn=weapon==='bow'&&time>=-155&&time<0;
    pose.linear=weapon==='spear';
    return pose;
  }
  function spell(weapon,time){return motion(weapon,'mend',time)}
  // ms measures time since impact. For bows only the archer's release is earlier.
  function motion(weapon,skill,ms){
    const p=profile(skill);
    if(!p)return sample(weapon,ms+flight(weapon,skill?.fx));
    if(!(weapon in idle))return 0;
    const spell=p.group==='magic';
    const travel=p.group==='bow'?(skill.fx?flight('bow',skill.fx):bowFlight[p.id]||270):0;
    const release=ms+travel;
    const hits=p.hits;
    let n=0;
    while(n+1<hits.length && release>=(hits[n]+hits[n+1])/2)n++;
    // A fractional tick such as 7.3 can land infinitesimally before release.
    const time=round((release-hits[n])*1000)/1000;
    const load=n?(hits[n]-hits[n-1])/2:p.windup;
    const recover=n+1<hits.length?(hits[n+1]-hits[n])/2:
      spell?380:p.group==='bow'?365:Math.max(295,p.windup*.98);
    if(time< -load||time>=recover)return 0;
    const u=time/(time<0?load:recover);
    const pose=spell?magic(weapon,p,n,u):p.group==='bow'?shoot(p,n,u):melee(weapon,p,n,u);
    if(!pose)return 0;
    pose.time=time;
    pose.hit=n;
    pose.tint=parseInt(skill.hue?.slice(1),16)||0xffc068;
    return pose;
  }
  // Cascaded status damage does not swing the weapon again. A cast can have no hits
  // at all. Its own animation still plays, including any scheduled repeated strikes.
  function active(weapon,tick,events,casts,skills){
    let best,score=Infinity;
    const spells=new Map();
    function consider(event,skill){
      const pose=motion(weapon,skill,(tick-event.tick)*100);
      if(!pose)return;
      if(skill?.group==='magic')spells.set(event.tick,pose);
      const weight=Math.abs(pose.time)+(skill?0:170);
      if(weight>=score)return;
      score=weight;
      best={event,pose};
    }
    for(const cast of casts){
      if(cast.from!=='leon'||!skills[cast.skill])continue;
      consider(cast,skills[cast.skill]);
    }
    for(const event of events)if(event.from==='leon'&&!event.skill)consider(event);
    // At the same tick a free hand can channel a blessing during a melee action.
    const simultaneous=best&&spells.get(best.event.tick);
    if(simultaneous && best.event.skill && !best.pose.cast &&
       ['sword','axe','hammer','dagger','shield'].includes(weapon)){
      const {cast,handX,handY,palm,tint}=simultaneous;
      Object.assign(best.pose,{cast,handX,handY,palm,castTint:tint});
    }
    return best;
  }
  // Recoil is visual only. It peaks just after contact, then settles back into stance.
  function recoil(ms){
    return ms<0||ms>=180?0:ms<36?ms/36:(1-(ms-36)/144)**2;
  }
  return {sample,spell,flight,active,recoil,profile,name,motion,idle};
})();
if(typeof module!=='undefined')module.exports=Attack;

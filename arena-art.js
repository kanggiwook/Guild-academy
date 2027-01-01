// Arena maps use their own visual seed. Drawing a replay cannot advance the simulation.
const ArenaArt=(()=>{
  const grounds=new Map(),sprites=new Map();
  const colors=s=>s.split(' ').map(hex=>'#'+hex);
  const themes={
    canal:{
      floor:'1a2e36 30444a 36494c 354849 304448 49605e',
      rock:'101b2b 1a3040 2d4557 485e6b 82959a b2bcad',
      leaf:'0b1c28 112f33 1e493c 346744 5e8a3c a6ba4b',
      sky:'113947 1c606d 31919a 70ddd6',mark:'#b3b86e',light:'#60f7e9'
    },
    ruins:{
      floor:'1d1c35 39314a 3f3650 38354c 403950 554a63',
      rock:'190f2f 2b1c43 4b3661 695380 9985ab c9afd0',
      leaf:'180e31 30204a 543068 793977 b45c88 f496aa',
      sky:'171532 382452 654584 bb689d',mark:'#d998d0',light:'#e58aff'
    },
    pass:{
      floor:'372831 584241 5a4642 614b43 59423c 775d4b',
      rock:'221728 402838 644347 885f54 bb8970 e5b98b',
      leaf:'2c1b2e 5c2332 912f33 c44824 ee7c23 fbc249',
      sky:'bc584e ea8555 f6ab60 ffce72',mark:'#f9c277',light:'#ffc25f'
    },
    citadel:{
      floor:'233046 3a5067 455870 3f566d 43546c 5b6a83',
      rock:'121731 222e4e 35496b 536b89 93b2d1 d9f4ff',
      leaf:'101833 172f49 245065 386c85 94bfde e6fcff',
      sky:'16274c 2d5379 5083aa 9dbed6',mark:'#b3ddff',light:'#74dfff'
    }
  };
  function surface(w,h){
    const c=document.createElement('canvas');
    c.width=w;c.height=h;
    return c;
  }
  function painter(c){
    const box=(x,y,w,h,color)=>{
      c.fillStyle=color;
      c.fillRect(Math.round(x),Math.round(y),Math.round(w),Math.round(h));
    };
    const line=(x,y,u,v,color,width=1)=>{
      const n=Math.ceil(Math.max(Math.abs(u-x),Math.abs(v-y)))||1;
      for(let j=0;j<=n;j++)box(x+(u-x)*j/n,y+(v-y)*j/n,width,width,color);
    };
    const oval=(x,y,w,h,color)=>{
      for(let j=-h;j<=h;j++){
        const dx=Math.round(w*Math.sqrt(1-j*j/(h*h)));
        box(x-dx,y+j,2*dx+1,1,color);
      }
    };
    // Scan converted contour, retaining sharp diagonals at a 1 px grid.
    const poly=(color,...p)=>{
      const ys=p.filter((_,i)=>i%2);
      for(let y=Math.min(...ys),bottom=Math.max(...ys);y<bottom;y++){
        let xs=[];
        for(let i=0,k=p.length-2;i<p.length;k=i,i+=2){
          const a=p[i+1],b=p[k+1];
          if((a<=y)!==(b<=y))xs.push(Math.round(p[i]+(p[k]-p[i])*(y-a)/(b-a)));
        }
        xs.sort((a,b)=>a-b);
        for(let i=0;i<xs.length;i+=2)box(xs[i],y,Math.max(1,xs[i+1]-xs[i]),1,color);
      }
    };
    function glow(x,y,r,color){
      const g=c.createRadialGradient(x,y,1,x,y,r);
      g.addColorStop(0,color+'8a');g.addColorStop(.5,color+'31');g.addColorStop(1,color+'00');
      box(x-r,y-r,2*r,2*r,g);
    }
    return {box,line,oval,poly,glow};
  }
  function build(a,mission){
    const bg=surface(600,400),c=bg.getContext('2d');
    const {box,line,oval,poly,glow}=painter(c);
    const theme=themes[mission],floor=colors(theme.floor),s=colors(theme.rock);
    const leaf=colors(theme.leaf),sky=colors(theme.sky),{mark,light}=theme;
    const canal=mission==='canal',ruins=mission==='ruins',pass=mission==='pass',snow=mission==='citadel';
    let seed=(a.seed^0x253d84a7)>>>0;
    const rnd=n=>{seed=(Math.imul(seed,1664525)+1013904223)>>>0;return Math.floor(seed/4294967296*n)};
    const flames=[],flowers=[];
    function stone(x,y,w,h){
      box(x,y,w,h,s[0]);box(x+1,y+1,w-2,h-3,s[1]);
      const tone=s[2+rnd(2)];
      box(x+1,y+1,w-3,h-5,tone);
      box(x+2,y+1,w-5,1,s[4]);box(x+1,y+2,1,h-6,s[3]);
      box(x+2+rnd(w/3),y+1,rnd(w/3),1,s[5]);
      for(let i=0;i<w/3;i++)box(x+2+rnd(w-6),y+2+rnd(h-5),1+rnd(3),1,s[rnd(2)?1:5]+'47');
      if(w>12&&!rnd(3)){
        const k=x+4+rnd(w-9);
        line(k,y,k-2,y+3,s[1]);line(k-2,y+3,k+1,y+5,s[1]);
      }
    }
    function bush(x,y,r){
      oval(x,y+3,r+2,Math.ceil(.69*r),leaf[0]);
      for(let j=0;j<5;j++){
        const dx=x+(j<4?rnd(r*1.5)-r*.75:0),dy=y+(j<4?rnd(r*.6)-2:-r*.38);
        const w=3+rnd(r*.5);
        oval(dx,dy,w+2,Math.ceil(w*.75),leaf[1]);
        oval(dx,dy-2,w,Math.ceil(w*.62),leaf[2]);
        for(let i=0;i<w*2;i++){
          const ax=rnd(w*2)-w,ay=rnd(w)-w*.6+Math.abs(ax)*.42;
          box(dx+ax-1,dy+ay-3,2+rnd(4),1+rnd(3),leaf[ay<0?3:2]);
          if(ay<0&&!rnd(3))box(dx+ax,dy+ay-3,1+rnd(3),1,leaf[4+rnd(2)]);
        }
        if(snow)for(let i=-w+2;i<w;i+=2)box(dx+i,dy-w*.74+Math.abs(i)*.32,2,2+rnd(3),leaf[4+rnd(2)]);
      }
    }
    function grass(x,y,palette,h){
      for(let i=0;i<5;i++){
        const dx=x+rnd(7)-3,dy=y-1-rnd(h),lean=rnd(7)-3;
        line(dx,y,dx+lean,dy,palette[2+rnd(2)]);
        box(dx+lean,dy,1,2,palette[4+rnd(2)]);
      }
    }
    function gem(x,y,h){
      const w=Math.round(h*.47);
      poly(s[0],x,y-h-2,x+w+2,y,x,y+h+2,x-w-2,y);
      poly(light,x,y-h,x+w,y,x,y+h,x-w,y);
      poly('#522f8399',x-w,y,x,y,x,y+h);
      poly('#edffff',x,y-h,x-w+1,y,x,y);
      box(x,y-h+2,1,h*2-4,'#ffffffb0');
      glow(x,y,2*h,light);
    }
    function banner(x,y){
      const royal=snow?'#2c60af':ruins?'#813999':'#982631';
      for(let i=-9;i<=9;i++){
        const h=27+Math.abs(i);
        box(x+i,y,1,h+2,s[0]);box(x+i,y,1,h,Math.abs(i)===8?'#e4b968':royal);
      }
      box(x-7,y,4,26,'#19132c55');box(x+5,y,1,29,'#fff4c32a');
      poly('#ffdf80',x,y+4,x+5,y+12,x,y+24,x-5,y+12);
      poly(royal,x,y+9,x+2,y+12,x,y+18,x-2,y+12);
      box(x-12,y-2,25,2,'#d5a758');
    }
    function plinth(x,y,h,w,torch){
      const l=x-Math.floor(w/2);
      stone(l-3,y-9,w+6,10);
      for(let i=y-16;i>y-h;i-=8)stone(l,i,w,10);
      stone(l-2,y-h,w+4,9);
      if(snow)for(let i=-1;i<w+2;i++)box(l+i,y-h-1,1,rnd(4)+2,s[5]);
      if(torch){
        poly(s[0],x-10,y-h-7,x+11,y-h-7,x+5,y-h,x-4,y-h);
        box(x-7,y-h-6,15,1,'#e69242');box(x-4,y-h-3,9,2,'#935142');
        glow(x,y-h-9,31,snow?light:'#ff8d37');
        flames.push([x,y-h-6]);
      }
    }
    // The perimeter lies outside the playable stone platform.
    box(0,0,600,400,s[0]);
    for(let i=0;i<4;i++)box(0,i*10,600,12,sky[i]);
    if(canal){
      box(0,0,600,400,'#0d3544');
      for(let i=0;i<1900;i++){
        const y=rnd(400),x=rnd(600);
        if(y<55||y>366||x<20||x>560)box(x,y,2+rnd(23),1+rnd(2),sky[rnd(4)]+'80');
      }
      for(let row=0;row<4;row++)for(let x=-18*(row%2);x<600;x+=36)stone(x,row*10-3,36,11);
      for(const [x,r] of [[138,18],[300,31],[462,18]]){
        for(let i=0;i<4;i++)oval(x,26,r+7-i*3,r+6-i*3,[s[0],s[3],s[1],s[0]][i]);
        box(x-r+2,23,r*2-3,14,s[0]);
        for(let i=-r+3;i<r-3;i+=7)box(x+i,8,2,21,s[2]);
        for(let i=-r+3;i<=r-3;i++){
          box(x+i,23+rnd(3),1,21+rnd(4),sky[1+rnd(2)]);
          box(x+i,27+rnd(9),1,11,sky[3]+'ae');
        }
        for(let i=0;i<50;i++)box(x-r+rnd(r*2),43+rnd(6),1+rnd(5),1+rnd(3),rnd(2)?'#83f0e0':'#ecfff9');
        gem(x,11,9);
      }
      for(const x of [48,105,171,248,352,429,495,552])plinth(x,38,46,24,false);
    }else{
      for(let i=0;i<92;i++)box(rnd(600),rnd(34),1+rnd(2),1,'#fffbe8ae');
      const sun=321+rnd(61);
      if(pass)for(let i=0;i<26;i++)box(rnd(600),rnd(19),10+rnd(75),1+rnd(2),'#ffdf8177');
      oval(sun,18,13,13,pass?'#fff1aa':'#f9efff');
      glow(sun,16,27,pass?'#ffce55':'#aec4ff');
      for(let layer=0;layer<3;layer++){
        const color=[s[3],s[2],s[1]][layer];
        for(let x=-30;x<660;x+=24+rnd(32)){
          const y=5+rnd(14)+layer*9;
          if(snow){
            box(x,y,20,44,color);
            poly(color,x-2,y,x+10,y-16,x+22,y);
            for(let k=3;k<20;k+=6)box(x+k,y+4,2,3,'#ffdc8388');
          }else{
            poly(color,x-64,50,x-27,y+8,x-17,y+12,x,y,x+4,y+1,x+40,50);
            if(pass)poly('#ffc57644',x-16,y+12,x,y,x-7,y+10,x-4,y+9,x-21,y+24);
          }
        }
      }
      if(pass){
        for(let x=-4;x<620;x+=18)bush(x,34+rnd(9),12+rnd(15));
        for(const x of [58,175,450,547]){
          box(x-4,3,8,40,s[0]);box(x-3,4,2,33,s[2]);
          line(x,26,x-16,10,s[0],4);line(x,24,x+16,8,s[0],4);
          bush(x,3,22);bush(x+14,8,14);bush(x-18,7,15);
        }
        for(const y of [32,43]){box(0,y,600,7,s[0]);box(0,y+1,600,3,'#9e5233');box(0,y+1,600,1,'#eaaa5c')}
        for(let x=0;x<600;x+=43)plinth(x,56,29,12,false);
      }else{
        for(let row=0;row<2;row++)for(let x=-15*(row%2);x<600;x+=30)stone(x,33+row*10,30,11);
        if(snow)for(let x=0;x<600;x+=34)plinth(x,44,19,19,false);
        for(const x of [43,170,300,430,557]){
          plinth(x,54,ruins?28+rnd(34):56,32,false);
          if(snow||x===300)banner(x,10);
          else{
            gem(x,22,13);
            for(const side of [-1,1])gem(x+side*12,31,7);
          }
        }
      }
    }
    // Worn pavers, flecks and the inlaid compass at the center of the court.
    box(18,52,564,324,floor[0]);
    for(let row=0;row<20;row++){
      const y=53+16*row;
      for(let x=19;x<581;){
        const step=29+rnd(26);
        const w=x+step>570?581-x:step;
        box(x,y,w-1,15,floor[1+rnd(4)]);
        box(x+1,y,w-3,1,floor[5]);
        box(x+1,y+14,w-3,1,s[0]+'47');
        if(w>18){
          for(let i=0;i<6;i++)box(x+3+rnd(w-8),y+1+rnd(12),1+rnd(4),1,rnd(2)?'#fff4cc14':'#0f0a1d25');
          if(!rnd(6)){
            const u=x+6+rnd(w-14);
            line(u,y,u-3,y+5,floor[0]);line(u-3,y+5,u+2,y+7,floor[0]);
            line(u+2,y+7,u-1,y+11,floor[0]);
          }
        }
        x+=w;
      }
    }
    const centerX=300,centerY=211;
    for(const radius of [59,55,42,17]){
      for(let i=0;i<400;i++){
        const x=centerX+radius*Math.sin(i*.016),y=centerY+.72*radius*Math.cos(i*.016);
        box(x,y,1,1,mark+'70');
      }
    }
    for(let i=0;i<8;i++){
      const a=i*Math.PI/4,b=a+Math.PI/8,r=i%2?38:52;
      const x=centerX+Math.sin(a)*r,y=centerY+Math.cos(a)*r*.72;
      for(const k of [b,b-Math.PI/4])line(x,y,centerX+Math.sin(k)*20,centerY+Math.cos(k)*14,mark+'8c',2);
      if(!(i%2))box(x-2,y-2,5,5,mark+'91');
    }
    for(let i=0;i<128;i++){
      const x=19+rnd(560),y=55+rnd(310);
      for(let j=0;j<9;j++)box(x+rnd(15)-8,y+rnd(7)-4,1+rnd(5),1+rnd(2),leaf[2+rnd(3)]+'66');
      if(pass&&!rnd(2)){
        box(x,y,4,2,leaf[3]+'b0');box(x+2,y-1,3,1,leaf[5]+'99');
      }
    }
    if(snow)for(let i=0;i<68;i++){
      const x=20+rnd(560),y=rnd(2)?55+rnd(5):370-rnd(8);
      oval(x,y,rnd(15)+6,rnd(4)+2,leaf[4]+'94');
      for(let j=0;j<12;j++)box(x+rnd(30)-16,y+rnd(10)-5,1+rnd(6),1+rnd(2),s[5]+'88');
    }
    for(const y of [56,367])for(let x=19;x<581;x+=4){
      box(x,y,4,1,mark+'80');
      if(!rnd(3))grass(x,y+2,leaf,5);
      if(snow)box(x,y-3,5,rnd(6),s[5]+'a3');
    }
    for(let y=54;y<373;y+=22)for(const x of [4,581])stone(x,y,15,22);
    for(let x=-10;x<610;x+=32)stone(x,372,32,12);
    for(let x=8;x<610;x+=18)if(Math.abs(x-300)>66||!canal)bush(x,400,15+rnd(17));
    for(const side of [0,600])for(let y=0;y<410;y+=18)bush(side,y,9+rnd(13));
    for(const x of [77,223,377,523]){
      plinth(x,57,25,17,true);
      if(!canal)plinth(x,390,16,17,false);
    }
    for(const x of [0,600])for(const y of [34,380])bush(x,y,32);
    for(let i=0;i<14;i++){
      box(18,53+i,564,1,'rgba(12,10,30,'+(.28-i*.018)+')');
      box(18,371-i,564,1,'rgba(12,10,27,'+(.25-i*.018)+')');
    }
    // The two passable surfaces keep a broken but clearly rectangular rim.
    for(const {x,y,w,h} of a.mud||[]){
      box(x,y,w,h,'#39202c');
      box(x+1,y+1,w-2,h-2,'#b06b42');
      box(x+2,y+3,w-4,h-5,'#674237');
      for(let i=0;i<w*h/30;i++){
        const u=x+4+rnd(w-9),v=y+4+rnd(h-7);
        box(u,v,1+rnd(6),1+rnd(2),['#492935','#804b38','#945333','#ac693a'][rnd(4)]);
      }
      for(let i=0;i<6;i++){
        const r=5+rnd(10),u=x+16+rnd(w-32),v=y+8+rnd(h-16);
        oval(u,v,r,5,'#452332');oval(u,v+1,r,4,'#884d33');
        box(u-r+1,v+2,5,1,'#dfa259');box(u+1,v-1,5,1,'#b16a34');
        box(u+1,v+5,r-2,1,'#ba783a');
      }
      function clod(u,v){
        oval(u,v,3+rnd(3),2,'#402330');box(u-2,v-1,6,2,'#8d5537');box(u-1,v-2,4,1,'#ce8f48');
      }
      for(let i=0;i<w;i+=4)for(const v of [y,y+h-2]){
        if(!rnd(4))clod(x+i,v);else box(x+i,v-1+rnd(4),3,2,'#8d5537');
      }
      for(let i=0;i<h;i+=4)for(const u of [x,x+w-1]){
        if(!rnd(4))clod(u,y+i);else box(u+rnd(5)-2,y+i,2,4,'#a2623a');
      }
    }
    const reeds=colors('102029 142e2c 204b37 377443 659843 a9be55');
    for(const {x,y,w,h} of a.cover||[]){
      box(x,y,w,h,reeds[1]);box(x+2,y+1,w-4,h-4,reeds[2]);
      for(let j=6;j<h+3;j+=6)for(let i=3;i<w;i+=8){
        const u=x+i+rnd(3),v=y+j-rnd(3);
        oval(u,v-1,5,2,reeds[1]);
        const len=5+rnd(7);
        const tone=rnd(2)?3:2;
        poly(reeds[tone],u-5,v,u-7,v-6,u-2,v-3,u-2,v-len,u+1,v-5,u+5,v-9,u+3,v);
        line(u,v-1,u+3,v-7,reeds[tone+1]);
        line(u-2,v-4,u-3,v-len,reeds[tone+1]);
        if(!rnd(5)){
          const dx=rnd(5)-2;
          line(u,v-2,u+dx,v-10,reeds[4]);
          box(u+dx,v-12,2,4,rnd(2)?'#c59351':'#c8cd6f');
          box(u+dx,v-12,1,2,'#ffdea0');
          if(!rnd(3))flowers.push([u+dx,v-12]);
        }
      }
    }
    for(const {x,y,w,h} of a.blocks||[]){
      box(x+4,y+6,w+3,h,'#0b0b2288');box(x+2,y+2,w+2,h+1,'#1111267f');
      box(x-1,y-1,w+2,h+2,s[0]);
      const edge=y+h-17;
      for(let i=0;i<2;i++){
        const split=Math.round(w*(i?.35:.6));
        stone(x+1,edge+i*8,split,9);stone(x+split,edge+i*8,w-split-1,9);
      }
      const rows=Math.max(1,Math.round((h-13)/15));
      for(let i=0;i<rows;i++){
        const v=y+Math.floor(i*(h-14)/rows),size=Math.ceil((h-14)/rows);
        const split=Math.floor(w*(.32+rnd(35)*.01));
        stone(x,v,split,size+1);stone(x+split,v,w-split,size+1);
      }
      box(x+1,edge,w-2,3,s[1]);
      box(x,edge-1,w,2,s[4]);
      box(x+1,edge-1,w-3,1,s[5]);
      for(const u of [x,x+w-9]){
        stone(u,edge+1,9,15);box(u,edge+2,9,1,s[4]);
      }
      const mid=Math.floor(x+w/2),v=Math.round(y+(h-15)/2);
      if(ruins||!rnd(3)){
        oval(mid,v,10,8,s[0]);oval(mid,v,9,7,s[2]);gem(mid,v,6);
      }else{
        stone(x+3,y-4,14,11);stone(x+w-18,y-3,13,10);
      }
      for(let i=1;i<w;i+=3){
        if(!rnd(2))grass(x+i,y+rnd(4),leaf,6);
        if(snow)box(x+i,y-1,3,3+rnd(4),s[5]);
        if(!rnd(4))grass(x+i,y+h,leaf,5);
      }
      for(const u of [x+3,x+w-5])if(rnd(3))bush(u,y+3,6+rnd(3));
    }
    return {bg,flames,flowers,light};
  }
  function draw(c,a,mission,t=0){
    if(!Object.hasOwn(themes,mission))mission='canal';
    const key=JSON.stringify([mission,a.seed,a.blocks,a.cover,a.mud]);
    if(!grounds.has(key)){
      if(grounds.size>=4)grounds.delete(grounds.keys().next().value);
      grounds.set(key,build(a,mission));
    }
    const {bg,flames,flowers,light}=grounds.get(key),{box,poly}=painter(c);
    c.save();
    c.imageSmoothingEnabled=false;
    c.drawImage(bg,0,0);
    for(const [x,y] of flowers)box(x+Math.sin(t*.004+x),y,2,1,'#ffeaac');
    const snow=mission==='citadel',ruins=mission==='ruins',pass=mission==='pass';
    for(const [x,y] of flames){
      const flame=Math.floor(4*Math.sin(t*.014+x)),dx=Math.round(3*Math.sin(t*.009+x));
      poly(snow?'#29bfff':'#ff4f1f',x-5,y,x-4,y-8,x-2,y-5,x+dx,y-14+flame,x+5,y-7,x+5,y);
      poly(snow?'#85f8ff':'#ffce47',x-3,y,x+dx,y-9,x+3,y);
      box(x-1,y-4,2,4,'#fffdd7');box(x-dx,y-16+flame,1,2,light);
    }
    for(let i=0;i<45;i++){
      const y=(i*117+t*(snow?.018:pass?.022:-.008)+Math.sin(t*.002+i)*5)%400;
      const x=(i*277+Math.sin(t*.002+i)*8+t*(pass?.011:.003))%600;
      const bright=Math.sin(t*.002-i)>.3;
      if(pass)box(x,y,3,Math.sin(t*.008+i)>0?2:1,bright?'#f6ad42bd':'#cc472a94');
      else if(snow)box(x,y,bright?2:1,2,'#f3fcffb8');
      else if(bright)box(x,y<0?400+y:y,2,1,ruins?'#faafffba':'#d4fc648b');
    }
    if(mission==='canal'){
      for(const x of [138,300,462])for(let i=0;i<10;i++){
        const y=25+Math.round((i*11+t*.038)%18);
        box(x-12+(i*17)%28,y,1,4,'#ecffffbc');
        box(x-16+(i*15)%32,y+20,4,1,'#67f4e5ac');
      }
    }
    for(const m of a.mud||[])for(let i=0;i<5;i++){
      const x=m.x+5+i*17%(m.w-10),y=m.y+7+i*23%(m.h-14),h=Math.floor((t*.005+i*7)%11);
      if(h<4){
        box(x,y-h,5,h+1,'#573436');box(x+1,y-h,2,1,'#e4b768');
        box(x+2,y+1,4,1,'#b37a46');
      }
    }
    c.restore();
  }
  // 40 logical pixels from crown to feet. Limbs, ears, wings and heads are
  // drawn in independent local frames, then outlined as a single silhouette.
  const ink='#150f23',ivory='#fff5d3',gleam='#ffffff';
  const gold=colors('612a32 9f4d27 de822c ffb737 ffe572 fff9bd');
  const steel=colors('262442 3e3f63 5d6689 8d9dbc c4d4e5 effffe');
  const red=colors('491537 82204a c52f42 f15335 ff9b4e ffd681');
  const jade=colors('13313a 1d5550 308053 62ac4e a7dc67 e2ff94');
  const purple=colors('27173e 44246b 673998 9e5cba dc88ec ffcfff');
  const ice=colors('17325e 2b5883 378baf 4dd1ef 8af4ff e4fcff');
  const lava=colors('461332 882337 e64232 ff9337 fff870 fffff5');
  function sprite(type,pose,boss){
    const body=surface(84,72),c=body.getContext('2d');
    const {box,line,poly,oval}=painter(c);
    c.translate(40,24);
    const cast=pose===6,hit=pose===7;
    const [stride,bob,sway]=[[0,0,0],[0,-1,0],[4,-1,1],[1,-3,1],[-4,-1,1],[-1,-2,1],[0,2,-3],[2,-1,4]][pose];
    const metal=boss?gold:steel;
    function part(x,y,f,flip=1){
      c.save();c.translate(x,y);c.scale(flip,1);f();c.restore();
    }
    function jewel(x,y,r,p){
      poly(ink,x,y-r-1,x+r+1,y,x,y+r+2,x-r-1,y);
      poly(p[3],x,y-r,x+r,y,x,y+r+1,x-r,y);
      poly(p[1],x,y,x+r,y,x,y+r+1);
      poly(p[5],x,y-r,x,y,x-r+1,y);
      box(x-1,y-1,2,2,gleam);
    }
    function crown(x,y){
      if(!boss)return;
      part(x,y,()=>{
        poly(gold[1],-8,-7,-3,-4,0,-9,3,-4,8,-7,6,1,-6,1);
        poly(gold[3],-7,-6,-3,-3,0,-8,3,-3,7,-6,5,-1,-5,-1);
        box(-6,-2,13,2,gold[4]);box(-5,0,11,1,gold[1]);
        for(const [u,v] of [[-7,-7],[0,-9],[7,-7]])box(u-1,v,2,2,ivory);
        jewel(0,-3,2,lava);
      });
    }
    function boot(x,y,main){
      oval(x,y-5,3,4,main[0]);
      box(x-3,y-6,7,4,main[1]);box(x-3,y-6,6,1,main[3]);
      box(x-3,y-3,8,3,ink);box(x-1,y-3,5,2,main[2]);box(x+1,y-3,2,1,main[4]);
    }
    function shoulder(x,y,p){
      part(x,y,()=>{
        poly(ink,-7,-1,-4,-5,3,-6,7,-3,8,3,0,6,-7,4);
        poly(p[1],-6,-1,-3,-5,3,-5,6,-3,7,3,0,5,-6,3);
        poly(p[3],-6,0,-3,-5,3,-5,6,-3,0,0);
        line(-5,-2,-2,-5,p[4]);line(-5,2,-1,3,p[4]);line(-1,3,6,1,p[3]);
        box(-2,-4,3,1,p[5]);box(2,-2,2,2,p[2]);
      });
    }
    function wolf(){
      const fur=boss?gold:steel;
      const x=2+sway,y=19+bob;
      // Tail and the far pair of legs.
      part(-11+sway,22+bob,()=>{
        const u=pose%2?4:0;
        poly(fur[1],4,-2,-4,-6,-11,-5,-17,-11+u,-15,-2,-9,3,-2,4,4,2);
        poly(fur[3],1,-3,-5,-7,-9,-6,-16,-10+u,-12,-2,-7,-1,-3,-3);
        poly(fur[5],-11,-5,-16,-11+u,-15,-4,-11,-1,-12,-4);
      });
      function paw(x,h,step,p){
        const u=x+step,v=h-Math.abs(step)%3;
        poly(p[1],x-3,y+5,x+3,y+5,u+1,v-3,u+4,v-2,u+4,v,u-2,v,u-3,v-4);
        line(x+2,y+7,u,v-4,p[3],2);
        box(u-2,v-3,6,2,p[4]);box(u+3,v-2,2,2,p[5]);box(u+1,v-1,1,1,p[2]);
      }
      paw(-7,38,-stride,steel);paw(9,38,stride,steel);
      oval(-3+sway,25+bob,14,7,fur[1]);oval(-5+sway,22+bob,10,5,fur[2]);
      poly(fur[4],x-18,y+2,x-9,y-3,x+3,y-3,x,y+4,x-4,y+1,x-9,y+3,x-8,y,x-13,y+3);
      paw(-12,40,stride-2,fur);paw(5+sway,40,hit?7:-stride,fur);
      part(x,y,()=>{
        poly(fur[0],-10,1,-3,-9,6,-9,12,2,10,10,6,15,4,12,-1,16,0,10,-10,11,-6,7,-15,6,-8,1);
        poly(fur[3],-15,-1,-6,-2,-9,-7,-2,-6,2,-12,12,-4,11,7,5,14,3,9,-3,12,-2,6,-10,8,-6,3);
        poly(fur[5],-13,-1,-6,-2,-8,-7,-2,-5,1,-9,6,-5,4,2,0,9,0,4,-6,6,-4,1);
        line(1,5,4,11,red[3],2);jewel(5,10,2,boss?lava:ice);
      });
      part(9+sway+(hit?3:0),17+bob+(cast?-3:0),()=>{
        poly(fur[1],5,-4,8,-12,11,-14,11,-2);
        poly(fur[3],-5,-5,-2,-9,6,-9,10,-4,9,0,14,1,13,5,7,7,-2,7,-7,1);
        poly(fur[1],-5,-5,-10,-12,-3,-10,0,-6,-1,0);
        poly(red[2],-7,-10,-3,-8,-2,-5);
        poly(fur[5],-5,-6,-1,-10,5,-9,9,-5,4,-5,2,0,-3,-2);
        poly(fur[1],0,-1,6,-2,9,0,5,5,-1,4,-4,0);
        poly(ink,0,-3,8,-2,7,1,4,2,2,0);
        box(4,-1,3,2,boss?lava[4]:ice[4]);box(6,-1,1,2,ink);
        poly(fur[5],4,3,7,0,14,1,12,5,7,6,2,9,2,5,-4,6,-2,3);
        box(11,0,4,3,ink);box(12,0,2,1,fur[2]);
        if(hit){poly(ink,6,4,13,4,10,10,5,9);box(7,7,4,2,red[3]);box(6,9,6,1,ivory)}
        else line(6,4,12,4,ink);
        poly(gleam,7,4,10,4,8,8);
        crown(3,-8);
      });
    }
    function orc(){
      const skin=boss?red:jade;
      boot(6+stride,38-Math.max(0,-stride),steel);
      boot(-5-stride,40-Math.max(0,stride),metal);
      part(sway,bob,()=>{
        // The axe swings through a raised wind-up and across the target.
        if(cast)line(8,21,14,16,skin[1],4);
        part(cast?15:10,cast?15:24,()=>{
          const dx=hit?16:cast?-3:5,dy=hit?1:cast?-18:-14;
          line(-dx/3,-dy/3,dx,dy,ink,4);
          line(1-dx/3,1-dy/3,dx+1,dy+1,'#b65a32',2);
          part(dx,dy,()=>{
            poly(ink,-5,-6,1,-4,10,-7,12,-1,11,5,8,8,0,4,-5,5);
            poly(metal[1],-4,-5,1,-3,10,-6,11,-1,10,5,8,7,0,3,-4,4);
            poly(metal[3],-4,-5,2,-2,9,-5,10,0,4,2,-3,1);
            poly(metal[5],8,-6,10,-6,11,0,10,5,8,7,8,4,9,-1);
            jewel(1,0,2,red);
          });
          oval(2,1,4,5,skin[0]);box(0,-2,6,5,skin[2]);box(1,-2,5,2,skin[4]);
        });
        poly(steel[0],-10,17,7,17,10,31,6,34,-8,33,-11,30);
        box(-8,19,16,11,skin[1]);box(-2,20,9,7,skin[2]);
        line(-2,21,6,27,'#783528',3);
        box(-8,28,17,4,ink);box(-6,29,15,2,'#a65538');
        box(0,28,5,5,gold[3]);box(1,29,3,3,ink);
        poly(red[2],-6,31,-1,32,-3,37,-5,36);
        const f=hit?11:cast?-4:0;
        line(-9,20,-10+f,27,skin[0],6);oval(-9+f,29,5,5,skin[0]);
        box(-12+f,26,8,6,skin[2]);box(-12+f,27,6,2,skin[4]);
        for(let i=0;i<3;i++)box(-11+f+i*2,30,1,2,skin[1]);
        shoulder(-10,21,metal);
        poly(ivory,-14,19,-18,13,-11,17);
        poly(skin[2],-5,9,-14,7,-10,14,-5,17);
        poly(skin[4],-8,11,-14,7,-7,9);
        oval(2,13,10,9,skin[0]);oval(3,12,10,8,skin[2]);
        oval(4,11,8,6,skin[3]);
        poly(red[1],-8,10,-9,5,-5,6,-8,1,-2,3,1,-1,7,1,10,6,5,5,1,8);
        poly(red[3],-7,2,-1,4,2,0,7,2,9,6,4,4,-1,7);
        box(2,1,4,1,red[4]);box(-7,14,2,4,gold[4]);
        poly(ink,-2,9,5,12,7,12,12,9,12,14,8,16,2,15);
        box(2,12,3,2,gold[4]);box(10,12,2,2,gold[4]);
        poly(skin[1],5,13,9,13,10,16,6,17);
        box(3,17,10,4,skin[1]);box(2,17,10,1,ink);
        if(hit)box(4,18,7,2,red[2]);
        for(const u of [1,10])poly(ivory,u,14,u+3,19,u+1,20);
        box(5,20,5,1,skin[3]);
        crown(2,4);
      });
    }
    function slime(){
      const p=boss?purple:colors('103345 0b6770 11967e 21d695 74ffad dbffbf');
      const r=16+bob+(cast?3:hit?5:0),h=13-bob-(cast?3:0),x=sway+Math.round(stride*.5);
      oval(x,36,r+1,3,p[0]);
      for(let j=0;j<3;j++){
        const d=16-j*14;
        oval(x+d,34,4,4,p[1]);oval(x+d-1,33,3,3,p[3]);
      }
      part(x,38-h,()=>{
        oval(0,0,r,h,p[1]);
        oval(0,-1,r-1,h-1,p[2]);oval(-1,-3,r-3,h-3,p[3]);
        oval(-3,-5,r-7,h-5,p[4]);
        oval(-3,-3,r-7,h-6,p[3]);
        oval(-4,-h+3,4,1,p[5]);box(-10,-h+6,3,2,gleam);
        const glint=boss?lava:ice;
        for(const u of [-4,8]){
          box(u,0,4,6,p[1]);box(u,0,4,5,ink);
          box(u+1,0,2,2,glint[5]);
        }
        line(-6,-2,0,0,p[0]);line(7,0,13,-2,p[0]);
        box(2,5,4,1,ink);
        if(hit){box(1,5,6,4,ink);box(3,7,3,2,red[3]);box(1,5,2,2,gleam)}
        for(const u of [-10,12])box(u,5,3,1,p[5]);
        line(-8,h-3,0,h-2,p[3]);line(0,h-2,7,h-3,p[4]);
        crown(2,-h+1);
      });
      if(cast||hit||stride){
        const dx=hit?21:stride<0?14:-14;
        oval(dx,11+bob,2,3,p[3]);box(dx-1,9+bob,1,2,p[5]);
        oval(-dx,17+bob,2,2,p[2]);
      }
    }
    function bat(){
      const dy=[0,-4,-6,0,8,0,-4,5][pose],p=boss?lava:purple;
      part(sway,21+bob,()=>{
        for(const side of [1,-1])part(3*side,-1,()=>{
          poly(p[0],0,-2,8,-9+dy,21,-14+dy,18,-8+dy,20,5+dy,13,2+dy,9,8+dy,4,6,0,13);
          poly(p[2],0,-2,8,-9+dy,21,-14+dy,17,-8+dy,19,3+dy,12,0+dy,9,7+dy,5,4,0,11);
          poly(red[2],4,-1,10,-8+dy,18,-11+dy,16,-8+dy,18,1+dy,12,-2+dy,9,5+dy,6,3);
          poly(red[3],10,-7+dy,16,-10+dy,16,-7+dy,12,-4+dy);
          line(9,-7+dy,12,1+dy,p[0]);line(11,-7+dy,16,-8+dy,p[1]);
          line(5,-5+dy,9,-9+dy,p[4]);line(9,-9+dy,18,-12+dy,p[4]);
          poly(ivory,6,-6+dy,9,-13+dy,9,-8+dy);
        },side);
        oval(0,6,6,7,p[0]);oval(1,6,4,6,p[2]);
        for(const u of [-4,3])box(u,11,3,2,ivory);
        for(const side of [-1,1])part(2,-2,()=>{
          poly(p[1],2,-1,5,-9,12,-13,11,-4,7,0);
          poly(red[3],5,-4,10,-10,9,-5,7,-2);
        },side);
        oval(2,-1,9,8,p[1]);oval(2,-2,8,6,p[2]);oval(1,-5,6,3,p[3]);
        poly(ink,-4,-4,4,-1,10,-4,10,3,4,7,-2,4);
        box(-1,-1,3,3,gold[4]);box(7,-2,2,3,gold[4]);
        box(-1,-1,2,1,gleam);box(7,-2,2,1,gleam);
        if(hit)oval(4,5,4,3,red[2]);
        for(const u of [1,6])poly(ivory,u,3,u+2,3,u,7);
        crown(2,-7);
      });
    }
    function shaman(){
      const robe=boss?red:colors('24213e 393574 45499a 4c80ba 77cedc e9fcff');
      const glove='#b57958';
      const gem=boss?red:colors('12303b 0c5c60 0aa581 2cf6c6 99ffe4 f6ffff');
      boot(6+stride,38,steel);boot(-4-stride,40,steel);
      part(sway,bob,()=>{
        const u=cast?11:hit?21:15,v=cast?4:hit?14:10;
        line(12,36,u,v,ink,4);line(13,35,u+1,v,'#9a5433',2);
        line(13,34,u+1,v,'#e5a257');
        part(u+1,v,()=>{
          poly(gold[1],-6,-3,-3,0,0,2,6,-3,5,2,1,6,-4,3);
          line(-5,-2,-3,1,gold[4]);line(2,2,5,-1,gold[4]);
          jewel(0,-3,4,gem);
          box(-2,4,5,2,gold[3]);box(-2,4,3,1,gold[5]);
          if(cast||hit){
            for(const [x,y] of [[-7,-5],[7,-8],[1,-10]])box(x,y,2,2,gem[4]);
          }
        });
        poly(robe[0],-5,17,-12,25,-14,35,-18,39,-4,36,3,39,13,35,8,21);
        poly(robe[2],-4,18,-9,23,-11,35,-4,33,4,37,11,34,6,19);
        poly(robe[3],-3,22,1,26,-3,35,7,36,5,24);
        poly(robe[1],-3,23,-1,27,-7,32,-5,28);
        poly(robe[0],3,21,1,37,9,34,6,21);
        line(3,24,2,36,gold[4]);line(2,36,9,33,gold[2]);
        poly(robe[1],4,20,12,18,15,26,7,28);
        if(hit)line(11,21,18,19,robe[2],4);
        box(hit?17:12,20,5,5,glove);box(hit?18:13,20,4,2,ivory);
        poly(robe[0],-5,18,-13,24,-13,32,-7,34,1,26);
        poly(robe[3],-6,19,-12,24,-12,30,-7,31,0,25);
        line(-11,29,-3,23,gold[3],2);box(-4,23,5,5,glove);box(-3,23,4,2,ivory);
        // Bell-shaped hood and carved bone mask.
        poly(robe[1],-11,21,-10,9,-4,4,-9,1,1,0,7,4,10,11,12,22);
        poly(robe[3],-11,17,-8,9,-1,4,-7,1,1,0,8,7,-2,8);
        poly(robe[4],-8,13,-5,8,1,5,4,6,-3,9);
        oval(3,15,10,8,robe[0]);oval(3,15,8,7,ink);
        for(const side of [-1,1])part(2,8,()=>{
          poly('#a0734a',4,3,10,-1,13,-7,14,-2,11,4,6,7);
          poly(ivory,5,4,10,-1,13,-7,13,-1,10,3,7,5);
          line(9,0,11,2,'#a16b42');
        },side);
        poly('#b98057',-4,11,3,8,11,11,10,17,7,20,7,24,2,24,0,20,-4,18);
        poly(ivory,-3,11,3,8,10,11,9,18,6,19,6,23,3,23,2,19,-3,17);
        poly(ink,-2,13,3,15,2,18,-1,17);poly(ink,6,15,10,13,9,17,6,18);
        box(0,15,2,2,gem[3]);box(7,15,2,2,gem[3]);
        box(4,18,1,3,'#824b3c');jewel(4,11,2,gem);
        jewel(-6,20,2,red);crown(1,3);
      });
    }
    function golem(){
      const rock=boss?colors('311932 52263f 7c4743 a46748 e49656 fbd17b'):steel;
      const glow=boss?lava:ice;
      function slab(x,y,w,h,p){
        part(x,y,()=>{
          poly(ink,-w,-h+3,-w+3,-h,w-3,-h,w,-h+3,w,h-2,w-3,h,-w+2,h,-w,h-3);
          poly(p[1],-w+1,-h+4,-w+3,-h+1,w-3,-h+1,w-1,-h+3,w-1,h-2,w-3,h-1,-w+3,h-1,-w+1,h-3);
          poly(p[2],-w+1,-h+4,-w+3,-h+1,w-3,-h+1,w-2,0,w-5,h-3,-w+2,h-2);
          poly(p[3],-w+1,-h+4,-w+3,-h+1,w-3,-h+1,w-5,-h+4);
          line(-w+2,-h+3,-w+4,-h+1,p[4]);box(-w+4,-h+1,w-3,1,p[4]);
          box(-w+2,-h+4,1,3,p[3]);line(0,1,3,3,p[1]);line(3,3,2,4,p[1]);
        });
      }
      slab(7+stride,33-Math.max(0,-stride),6,5,rock);
      slab(-6-stride,35-Math.max(0,stride),7,5,rock);
      part(sway,bob,()=>{
        // Floating forearm and three interlocking knuckles.
        function fist(x,y,side){
          slab(x,y,7,8,rock);
          for(let i=-1;i<2;i++){
            box(x+i*4-2,y+3,4,4,rock[0]);
            box(x+i*4-1,y+3,3,3,rock[2]);
            box(x+i*4-1,y+3,2,1,rock[4]);
          }
          line(x-5,y-3,x,y,glow[3]);line(x,y,x+4,y-3,glow[2]);
          box(x-5*side,y-4,2,2,glow[5]);
        }
        fist(hit?23:15,hit?19:cast?10:24+stride,1);
        slab(1,25,10,8,rock);
        box(-4,23,11,2,glow[2]);box(-6,27,14,2,rock[0]);
        slab(1,19,13,7,rock);
        for(const side of [1,-1]){
          slab(side*13,15,7,7,rock);
          poly(rock[3],side*18,13,side*20,5,side*12,11);
          line(9*side,12,6*side,17,glow[2],2);
        }
        jewel(2,21,5,glow);
        slab(1,8,9,8,rock);
        poly(ink,-4,6,3,8,10,6,10,12,-3,11);
        line(-2,8,3,9,glow[3]);line(4,9,8,8,glow[3]);box(2,8,4,2,glow[5]);
        box(0,12,7,2,rock[3]);
        fist(hit?11:cast?-19:-13,hit?22:cast?13:27-stride,-1);
        crown(1,2);
      });
    }
    ({orc,wolf,slime,bat,shaman,golem}[type]||slime)();
    const mask=surface(84,72),m=mask.getContext('2d');
    m.drawImage(body,0,0);m.globalCompositeOperation='source-in';
    m.fillStyle=ink;m.fillRect(0,0,84,72);
    const outlined=surface(84,72),out=outlined.getContext('2d');
    for(const [u,v] of [[-1,0],[1,0],[0,-1],[0,1]])out.drawImage(mask,u,v);
    out.drawImage(body,0,0);
    return outlined;
  }
  function monster(c,type,pose=0,time=0,boss=false){
    pose=Math.round(pose)&7;
    const key=type+'-'+pose+'-'+(boss?1:0);
    if(!sprites.has(key))sprites.set(key,sprite(type,pose,boss));
    c.save();c.imageSmoothingEnabled=false;
    if(boss)c.scale(1.35,1.35);
    const hover=type==='bat'?Math.round(1.8*Math.sin(time*.008)):0;
    c.drawImage(sprites.get(key),-40,-64+hover);
    c.restore();
  }
  return {draw,monster};
})();

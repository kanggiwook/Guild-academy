// Regional chart. Decorative noise has a separate, local seed. Viewing the map
// never advances the world's random stream.
const locations={canal:[53,91],ruins:[260,93],pass:[145,38],citadel:[164,128]};
function drawAtlas(canvas,w){
  const c=canvas.getContext('2d');
  let seed=w.seed;
  const random=n=>{seed=(Math.imul(1664525,seed)+1013904223)>>>0;return seed%n};
  const box=(x,y,a,b,col)=>{c.fillStyle=col;c.fillRect(Math.floor(x),Math.floor(y),a,b)};
  const dot=(x,y,r,col)=>box(x-r,y-r,r*2+1,r*2+1,col);
  const outline='#172a38',ink='#13222e',gold='#ffe498';
  const line=(x,y,a,b,r,col)=>{
    const n=Math.max(Math.abs(a-x),Math.abs(b-y));
    for(let i=0;i<=n;i++)dot(x+(a-x)*i/n,y+(b-y)*i/n,r,col);
  };
  box(0,0,320,178,'#154562');
  for(let i=0;i<600;i++)box(random(320),random(178),random(6)+1,1,random(2)?'#205675':'#163d56');
  const coast=(x,y)=>Math.hypot((x-160)/154,(y-91)/85)+Math.sin(x*.116+y*.088)*.06+Math.cos(y*.19-x*.04)*.045+Math.sin(x*.25+y*.09)*.023;
  for(let y=0;y<178;y+=2)for(let x=0;x<320;x+=2){
    const d=coast(x,y);
    if(d>1.04)continue;
    const land=x>225?['#86764c','#958154','#887549']:y<61?['#416963','#456c64','#426560']:['#597e4c','#628451','#65874f'];
    box(x,y,2,2,d>1.01?'#2d7692':d>.99?'#5ca9ab':d>.955?'#bbac74':land[random(3)]);
  }
  function peak(x,y,h){
    for(let j=0;j<h;j++){
      const n=Math.round(j*.85),shade=j<h*.33||j<h*.5&&j%4===0;
      box(x-n-1,y-h+j,n*2+3,2,outline);
      box(x-n,y-h+j,n+1,1,shade?'#e2e7d8':'#97a49a');
      box(x+1,y-h+j,n,1,shade?'#9db9c1':'#4d5f68');
    }
  }
  for(let i=0;i<35;i++){
    const x=62+random(173),y=31+random(29);
    if(coast(x,y)<.78)peak(x,y,10+random(21));
  }
  function pine(x,y){
    const shade=random(2)?'#336043':'#22604a';
    box(x-1,y-2,2,3,'#493f35');
    for(let j=0;j<7;j++){
      const r=[0,1,1,2,1,2,3][j];
      box(x-r,y-8+j,r*2+1,2,'#1b4038');
      box(x-r,y-8+j,r+1,1,j<3?'#89a458':shade);
    }
  }
  for(let i=0;i<360;i++){
    const x=random(320),y=49+random(115);
    if(coast(x,y)<.91&&Math.sin(x*.12+y*.04)>.02)pine(x,y);
  }
  const water=[[126,45],[117,59],[105,63],[87,76],[72,74],[60,84],[55,95],[41,104],[32,113],[17,114]];
  for(const [r,color] of [[4,'#315645'],[3,'#3b9eaa'],[1,'#247195']])
    for(let j=1;j<water.length;j++)line(...water[j-1],...water[j],r,color);
  const roads=[[53,91,101,105],[101,105,164,128],[101,105,145,38],[145,38,202,75],[202,75,260,93],[260,93,224,127],[224,127,164,128]];
  for(const [r,color] of [[1,'#725637'],[0,'#e4c484']])for(const road of roads)line(...road,r,color);
  for(let i=0;i<14;i++){
    const x=191+random(37),y=112+random(19);
    box(x,y,6,4,'#886537');box(x,y,6,1,'#dfb859');
  }
  function roof(x,y,r,col){
    for(let i=0;i<=r;i++){box(x-i-1,y-r+i,i*2+3,2,ink);box(x-i,y-r+i,i*2+1,1,col);box(x-i,y-r+i,1,1,'#ffd784')}
  }
  function tower(x,y,h,color){
    box(x-5,y-h,11,h+1,ink);box(x-4,y-h,9,h,'#9a8d83');box(x-4,y-h,5,h,'#ddceb0');
    box(x-1,y-h+3,2,4,ink);roof(x,y-h,6,color);
  }
  function banner(x,y,color){box(x,y,1,10,ink);box(x+1,y+1,8,4,color);box(x+1,y,6,1,gold)}
  // The royal keep, watchtower, river locks and the broken gate.
  tower(164,127,19,'#5163a4');banner(164,94,'#e66c47');
  for(const x of [153,175])tower(x,130,12,'#4464a2');
  box(157,118,14,12,ink);box(157,119,14,10,'#d5bf93');box(161,122,6,8,ink);
  tower(145,39,12,'#be5637');banner(145,12,'#db6748');
  for(const x of [49,62]){box(x-5,80,11,9,outline);box(x-4,80,9,8,'#caae79');roof(x,80,6,'#af553a')}
  for(let x=42;x<=66;x+=3)box(x,90,2,5,'#d9af71');
  for(const x of [250,259,269]){box(x-3,78,7,15,ink);box(x-2,78,5,15,'#c3b18a');box(x-4,77,9,3,'#e3cc98')}
  box(246,74,19,3,'#82755e');box(255,69,3,3,'#ffe48a');
  for(const [id,[x,y]] of Object.entries(locations)){
    const r=w.regions[id];
    dot(x+15,y-15,3,ink);dot(x+15,y-15,2,r.danger>=60?'#ff7655':r.danger>=40?'#f2c45a':'#79e6be');
  }
  for(let j=0;j<9;j++){box(295-j/3,23+j,1+Math.floor(j*.6),1,gold);box(295-j/3,40-j,1+Math.floor(j*.6),1,'#abcac2')}
  box(288,31,15,1,gold);
}
function worldMap(id=Year.missions[Math.min(3,Year.quarter(school.year))]){
  const c=school.career,w=c.world,r=w.regions[id],local=World.modifiers(c,id),climate=World.school(c);
  const region=Object.values(w.regions);
  const markers=region.map(t=>{
    const [x,y]=locations[t.id];
    return '<button data-region="'+t.id+'" style="left:'+x/3.2+'%;top:'+(y+4)/1.78+'%" aria-pressed="'+(t===r)+'">'+t.name+'</button>';
  }).join('');
  const meters=[['위험','danger'],['교역','trade'],['신뢰','trust']].map(([name,k])=>
    '<div class="regionMeter '+k+'">'+name+'<progress value="'+r[k]+'" max="100"></progress><b>'+r[k]+'</b></div>').join('');
  wide('세계 지도 · '+w.tick+'주 경과','<div class="chartLayout"><div><div class="atlas"><canvas id="atlas" width="320" height="178" aria-label="서부 수로와 동부 유적, 북부 산길과 왕도를 잇는 교역로"></canvas>'+markers+'</div>'+
    '<div class="worldLegend">위험도　<span>● 안정</span>　<em>● 경계</em>　<b>● 위험</b>　·　지역을 눌러 살펴보세요.</div></div>'+
    '<div class="province"><small>'+r.guild+'　·　'+r.goods+'</small><h2>'+r.name+'</h2>'+meters+
    '<p>'+r.actor+' · '+r.action+'</p><small>실습 체력 '+signNumber(local.hp)+'　공격 '+signNumber(local.power)+'　보상 '+signNumber(local.reward)+' G<br>졸업생 성공률 '+signNumber(local.alumni)+'%p'+
    (r.role==='canal'?'':'　계약금 '+signNumber(World.market(c,r.role))+' G')+'</small></div></div>'+
    '<div class="coach">이번 주 학교 영향　무기 성장 '+signNumber(climate.training)+'%　·　휴식 회복 '+signNumber(climate.rest)+'</div>'+
    '<p>수로의 보급은 회복에, 두 교역로와 왕립 길드의 신뢰는 훈련에 영향을 줍니다. 위험이 커지면 실습 체력이 낮아지고 의뢰 보상이 오릅니다.</p>'+
    '<h2>'+r.name+' 소식</h2><div class="newsList">'+(w.news.filter(n=>n.region===id).slice(0,12).map(n=>
      '<div class="newsLine"><b>'+n.cohort+'기 '+n.week+'주</b>'+n.text+'</div>').join('')||'아직 들어온 보고가 없습니다.')+'</div>');
  drawAtlas($('#atlas'),w);
  listen('[data-region]',({region})=>worldMap(region));
}
$('#worldMap').onclick=()=>worldMap();

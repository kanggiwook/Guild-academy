// Run from the repository root with node tools/export-terrain.cjs.
// @napi-rs/canvas is only used when regenerating the native PNG assets.
const { createCanvas } = require('@napi-rs/canvas');
const { mkdirSync, writeFileSync } = require('node:fs');
const { join } = require('node:path');
const assert = require('node:assert/strict');
const { build } = require('../arena-art.js');

const dest = join(__dirname, '../godot/art/terrain');
const sizes = [[80,80],[120,80],[160,80],[80,120],[120,120],[160,120]];
const cell = [224,208]; // Space left for roof peaks, cast shadows and torch light.
const variants = {blocks:4,mud:2,cover:3};
const markers = ['flames','falls','flowers','ripples'];
const landmarks = Array.from({length:12},(_,i)=>({x:300+i%4*600,y:270+Math.floor(i/4)*530}));
const rect = (x,y,w,h) => 'Rect2('+[x,y,w,h].join(', ')+')';
const vectors = points => 'PackedVector2Array('+points.flat().join(', ')+')';
const output = (name,data) => writeFileSync(join(dest,name),data);

// Imported Godot Resource metadata stores the exact trim and the local animation
// origins. Texture references stay visible to Godot's normal dependency scanner.
function anchors(result,dx,dy){
  const props = [];
  for(const key of markers){
    if(result[key].length){
      const points=result[key].map(([x,y])=>[x-dx,y-dy]);
      props.push('"'+key+'": '+vectors(points));
    }
  }
  return props.length?', '+props.join(', '):'';
}

// Wet intervals are the exact painted bank columns minus the timber decks.
// Expand each bank for a character's feet after cutting the openings. The
// margins are rounded outward to the nearest two-pixel column.
function writeWater({streams,decks}){
  // Include the complete visible ground ring in field.gd (r=19, y scale=.32).
  const foot={x:20,y:7},padding=Math.ceil(foot.x/2);
  const cols=streams[0].north.length,north=[],south=[],limits=[];
  for(const [row,stream] of streams.entries()){
    const banks=[];
    for(let i=0;i<cols;i++){
      const x=2*i;
      const deck=decks.find(d=>d.row===row&&x>=d.x&&x<d.x+d.w);
      const lo=stream.north[i],hi=stream.south[i];
      if(deck)assert.ok(deck.y<=lo-10&&deck.y+deck.h>=hi+10);
      banks.push(deck?null:[lo,hi]);
    }
    limits.push(Math.min(...stream.north)-foot.y,Math.max(...stream.south)+foot.y);
    for(let i=0;i<cols;i++){
      const nearby=banks.slice(Math.max(0,i-padding),i+padding+1).filter(Boolean);
      north.push(nearby.length?Math.min(...nearby.map(p=>p[0]))-foot.y:0);
      south.push(nearby.length?Math.max(...nearby.map(p=>p[1]))+foot.y:0);
    }
  }
  const packed=a=>'PackedInt32Array('+a.join(', ')+')';
  output('water.tres',[
    '[gd_resource type="Resource" format=3]','',
    '[resource]',
    'metadata/foot = Vector2('+foot.x+', '+foot.y+')',
    'metadata/limits = '+packed(limits),
    'metadata/decks = ['+decks.map(d=>rect(d.x,d.y,d.w,d.h)).join(', ')+']',
    'metadata/north = '+packed(north),
    'metadata/south = '+packed(south),''
  ].join('\n'));
}

function generate(mission,seed){
  const layout={width:2400,height:1600,channelDecks:true,seed,landmarks,blocks:[],mud:[],cover:[]};
  const terrain=build(layout,mission,false,createCanvas(layout.width,layout.height));
  if(terrain.rivers)writeWater(terrain.rivers);
  output(mission+'.png',terrain.bg.toBuffer('image/png'));
  const manifest=[
    '[gd_resource type="Resource" load_steps=3 format=3]', '',
    '[ext_resource type="Texture2D" path="res://art/terrain/'+mission+'.png" id="1_floor"]',
    '[ext_resource type="Texture2D" path="res://art/terrain/'+mission+'_tiles.png" id="2_tiles"]', '',
    '[resource]',
    'metadata/floor = ExtResource("1_floor")',
    'metadata/atlas = ExtResource("2_tiles")',
    'metadata/ground = {"size": Vector2(2400, 1600)'+anchors(terrain,0,0)+'}',
  ];
  const total=Object.values(variants).reduce((a,b)=>a+b);
  const atlas=createCanvas(sizes.length*cell[0],total*cell[1]);
  const ctx=atlas.getContext('2d');
  let row=0;
  for(const [kind,count] of Object.entries(variants)){
    const entries=[];
    for(let n=0;n<count;n++,row++){
      for(const [column,[w,h]] of sizes.entries()){
        const x=(cell[0]-w)/2,y=(cell[1]-h)/2;
        const patch={x,y,w,h,style:n};
        const plan={...layout,seed:seed+column*1231+row*359,[kind]:[patch]};
        const tile=build(plan,mission,true,createCanvas(...cell));
        const pixels=tile.bg.getContext('2d').getImageData(0,0,...cell).data;
        // Trim the transparent padding but preserve the precise world origin.
        let l=cell[0],r=0,t=cell[1],b=0;
        for(let v=0;v<cell[1];v++)for(let u=0;u<cell[0];u++){
          if(!pixels[(v*cell[0]+u)*4+3])continue;
          l=Math.min(l,u);t=Math.min(t,v);r=Math.max(r,u);b=Math.max(b,v);
        }
        assert.ok(r>l&&b>t&&l>0&&t>0&&r<cell[0]-1&&b<cell[1]-1,
          mission+' '+kind+' '+n+' '+column+' clipped '+[l,t,r,b]);
        const dx=cell[0]*column,dy=cell[1]*row;
        ctx.drawImage(tile.bg,dx,dy);
        const source=rect(dx+l,dy+t,r-l+1,b-t+1);
        const bounds=rect(x-l,y-t,w,h);
        entries.push('{"source": '+source+', "bounds": '+bounds+anchors(tile,x,y)+'}');
      }
    }
    manifest.push('metadata/'+kind+' = [\n'+entries.join(',\n')+'\n]');
  }
  output(mission+'_tiles.png',atlas.toBuffer('image/png'));
  output(mission+'.tres',manifest.join('\n')+'\n');
  console.log(mission,layout.width+'x'+layout.height, sizes.length*total+' distinct patches');
}

mkdirSync(dest,{recursive:true});
for(const [mission,seed] of Object.entries({canal:202801,ruins:202802,pass:202803,citadel:202804}))generate(mission,seed);

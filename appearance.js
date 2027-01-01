// Neck anchor and hand-traced edge of the hair, headwear and chin on the 96px grid.
// Segments behind the shoulders (braids, ribbons) are included with the head.
const Appearance=(()=>{
  const cuts=[
    [51,43, 33,37,47,41,58,45,65,43,78,38],
    [55,43, 31,47,40,38,49,39,58,44,72,45],
    [49,42, 30,50,38,39,45,38,54,43,59,42,75,35],
    [52,44, 30,46,44,47,48,43,54,45,67,47],
    [50,34, 40,27,44,30,54,37,63,35,70,27],
    [52,42, 18,57,29,55,40,40,47,39,54,42,67,41],
    [51,41, 31,37,44,39,51,42,60,42,70,36],
    [49,40, 22,56,39,37,44,39,56,42,63,39,75,54],
    [48,40, 35,38,44,37,53,43,60,42,71,34],
    [51,38, 17,63,24,53,41,36,47,34,56,40,64,39,74,35],
    [48,31, 35,26,43,27,55,33,61,32,70,26],
    [50,42, 19,60,37,43,45,40,55,44,62,41,74,35],
    [53,38, 29,32,43,37,56,41,68,39],
    [50,37, 26,54,35,33,43,32,57,39,61,38,70,32],
    [51,40, 31,48,45,35,50,39,59,42,71,38],
    [51,40, 20,60,34,50,44,41,51,41,61,42,70,35],
    [49,36, 24,48,35,34,42,33,52,37,61,37,68,32],
    [49,40, 27,49,42,42,50,44,57,42,70,48],
    [51,39, 35,37,47,37,56,41,65,39],
    [55,40, 18,59,31,41,43,35,47,42,56,43,66,40],
    [48,39, 28,35,44,35,51,41,62,41,69,35],
    [51,41, 21,54,36,42,47,40,58,43,65,40,76,53],
    [52,35, 36,30,47,31,56,37,62,36,72,32],
    [50,39, 24,58,39,39,47,36,57,41,70,37],
    [51,40, 38,37,47,37,57,42,67,39],
    [47,41, 27,59,41,44,45,40,54,45,63,41],
    [47,39, 31,38,41,37,48,39,56,43,62,41,72,34],
    [46,40, 26,42,36,38,43,42,46,39,53,43,62,42,71,37],
    [51,36, 22,62,34,43,43,33,51,36,59,39,68,35,75,33],
    [53,37, 24,54,34,42,43,34,50,35,57,39,69,36],
    [49,35, 32,28,42,30,49,35,60,40,66,36,70,31],
    [48,41, 25,53,38,43,45,43,48,40,55,43,64,45,76,51],
    [50,41, 31,37,44,37,54,43,65,41],
    [50,37, 29,35,40,35,46,39,57,40,68,42,76,39],
    [52,38, 23,44,30,34,43,34,54,39,62,40,68,36],
    [51,40, 23,63,39,47,46,43,51,41,59,42,73,43],
    [53,42, 39,39,49,38,57,46,63,46,74,40],
    [54,44, 25,56,38,39,50,43,59,47,66,46,75,40],
    [49,32, 35,27,44,29,56,36,63,34,70,27],
    [50,42, 19,64,30,37,42,40,48,44,51,42,59,46,71,44],
    [57,39, 32,37,44,41,53,38,62,41,68,41,76,34],
    [50,34, 22,54,39,37,46,34,54,37,66,42],
    [49,35, 37,30,46,33,55,37,64,35,70,30],
    [48,41, 29,46,40,40,47,40,55,43,65,42],
    [50,43, 27,52,42,41,48,41,56,46,64,45,77,39],
    [53,43, 24,52,41,46,47,48,53,43,61,45,73,49],
    [49,39, 26,41,43,37,52,41,59,43,69,40],
    [56,41, 25,53,39,39,54,40,60,43,71,45],
    [50,41, 33,38,46,39,55,44,67,41],
    [49,42, 25,46,44,40,52,45,59,44,70,41],
    [50,39, 32,28,40,31,50,42,63,42,72,31],
    [51,40, 18,59,35,43,44,42,48,40,57,43,65,42],
    [51,38, 22,61,28,42,45,39,49,36,59,40,69,35],
    [49,40, 23,47,42,42,47,40,56,41,68,42],
    [49,39, 35,37,45,36,54,41,64,41],
    [48,37, 29,41,44,35,52,40,62,38,74,41],
    [53,39, 36,36,48,37,58,42,68,40],
    [50,38, 23,52,40,40,48,37,55,41,68,42],
    [51,37, 31,33,47,36,57,41,65,39],
    [49,38, 28,39,42,36,54,42,65,42,77,45],
    [49,36, 27,38,40,34,48,35,57,40,64,38],
    [48,43, 32,44,45,44,53,46,61,46,69,42],
    [49,37, 21,56,38,38,44,39,50,37,58,40,65,36],
    [47,39, 28,44,45,40,51,41,60,42,70,39],
    [51,31, 40,23,46,28,56,33,65,32],
    [50,37, 28,42,43,38,49,37,56,40,71,43],
    [51,37, 19,58,28,37,44,33,52,38,60,40,70,32],
    [48,40, 26,44,41,39,48,40,54,43,66,40],
    [48,41, 30,39,43,40,50,42,58,44,64,41],
    [50,38, 20,65,41,43,46,53,49,38,58,41,66,60,73,64],
    [48,36, 24,47,40,35,47,36,58,39,67,35],
    [52,40, 27,54,42,38,49,40,55,43,63,43,70,46]
  ];
  const cache=new Map();
  function canvas(){
    const el=document.createElement('canvas');
    el.width=el.height=96;
    return el;
  }
  // Preserve shadow values and specular glints when changing dye colours.
  const darkSkin=new Set([4,15,17,27,35,41,44,51,60,62,64,67,70]);
  function dye(ctx,seed,head,id,tan){
    let pixels;
    try {pixels=ctx.getImageData(0,0,96,96)}
    catch { return } // Some browsers restrict pixel reads on local file URLs.
    const data=pixels.data;
    const variation=(head?seed%256:seed>>8);
    const angle=(variation%5===0?0:variation)*Math.PI/128;
    const cos=Math.cos(angle),sin=Math.sin(angle);
    for(let i=0;i<data.length;i+=4){
      if(!data[i+3])continue;
      const r=data[i],g=data[i+1],b=data[i+2];
      const x=i/4%96,y=Math.floor(i/384);
      const skin=r>g&&g>=b-8&&r-b>20;
      if(skin&&head&&(id===30||x>36&&y>18&&y<=48))continue;
      if(skin&&!head&&y<70){
        if(tan!==darkSkin.has(id)&&[0,4,10,15,20,27,30,38,41,60,62,64].includes(id)&&
           (x<39||x>60||(id===15||id===41||id===62))&&r>115&&g>60){
          const factor=tan ? .69 : 1.36;
          data[i]=r*factor;data[i+1]=g*factor;data[i+2]=b*factor;
        }
        continue;
      }
      if(Math.max(r,g,b)<55||Math.max(r,g,b)-Math.min(r,g,b)<22)continue;
      const mid=(r+g+b)/3;
      const spin=(a,b,c)=>.18*a+.82*(mid+(a-mid)*cos+(b-c)*sin*.57735);
      data[i]=spin(r,g,b);data[i+1]=spin(g,b,r);data[i+2]=spin(b,r,g);
    }
    ctx.putImageData(pixels,0,0);
  }
  function part(id,head,colors,tan){
    const el=canvas(),ctx=el.getContext('2d');
    const [nx,ny,...line]=cuts[id];
    const side=head?0:96;
    // Each boundary is a staircase so edges stay crisp at battle scale.
    ctx.beginPath();
    ctx.moveTo(0,side);
    for(let x=0;x<96;x++){
      let j=0;
      while(j+2<line.length&&line[j+2]<x)j+=2;
      const blend=x<line[j]||j+2>=line.length?0:(x-line[j])/(line[j+2]-line[j]);
      let y=Math.round(line[j+1]+blend*((line[j+3]??line[j+1])-line[j+1]));
      if(!head&&Math.abs(x-nx)<12)y-=2;
      ctx.lineTo(x,y);ctx.lineTo(x+1,y);
    }
    ctx.lineTo(96,side);ctx.closePath();ctx.clip();
    ctx.drawImage(sprites.students,id%12*96,Math.floor(id/12)*96,96,96,0,0,96,96);
    dye(ctx,colors,head,id,tan);
    return el;
  }
  // Trim stray islands from the previous outfit at the collar and outside the silhouette.
  function trim(ctx){
    let pixels;
    try { pixels=ctx.getImageData(0,0,96,96) } catch { return }
    const a=pixels.data, connected=new Uint8Array(96*96);
    const stack=[52*96+48];
    while(stack.length){
      const i=stack.pop();
      if(connected[i]||!a[4*i+3])continue;
      connected[i]=1;
      stack.push(i-1,i+1,i-96,i+96,i-97,i+97,i-95,i+95);
    }
    if(!connected[52*96+48])return;
    for(let i=0;i<connected.length;i++)if(!connected[i])a[4*i+3]=0;
    ctx.putImageData(pixels,0,0);
  }
  function compose({head,body,colors}){
    const key=[head,body,colors].join('/');
    if(cache.has(key))return cache.get(key);
    const el=part(body,false,colors,darkSkin.has(head)),result=canvas(),ctx=result.getContext('2d');
    const [x,y]=cuts[body],[hx,hy]=cuts[head];
    const dx=x-hx,dy=Math.max(y-hy+1,[19,26,38,50,62].includes(head)?0:-3);
    ctx.drawImage(el,0,0);
    // A short raised collar bridges different neck widths.
    ctx.fillStyle='#1b1229';ctx.fillRect(x-8,y-4,16,9);
    ctx.fillStyle=['#943146','#413775','#996534','#1f605c'][colors%4];
    ctx.fillRect(x-7,y-2,14,5);
    ctx.drawImage(part(head,true,colors),dx,dy);
    trim(ctx);
    if(cache.size>=180)cache.delete(cache.keys().next().value);
    cache.set(key,result);
    return result;
  }
  return {compose};
})();

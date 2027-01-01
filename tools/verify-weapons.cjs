'use strict';
// node tools/verify-weapons.cjs http://127.0.0.1:3000/
const { chromium } = require('playwright');
const { existsSync } = require('node:fs');
const assert = require('node:assert/strict');

async function main(url) {
  assert.ok(url, 'Usage: node tools/verify-weapons.cjs <url>');
  const executablePath = process.env.CHROMIUM_PATH ||
    (existsSync('/usr/bin/chromium') ? '/usr/bin/chromium' : undefined);
  const browser = await chromium.launch({ executablePath, headless: true });
  try {
    const page = await browser.newPage(), errors = [];
    page.on('pageerror', error => errors.push(error.message));
    await page.goto(url);
    const result = await page.evaluate(async () => {
      await rosterReady;
      applicants = Students.generate(123);
      gallery(0);
      await rosterReady;
      const atlas = sprites.armory, cells = new Map(), failures = new Map();
      const counts = { direct: 0, right: 0, left: 0, card: 0, gallery: 0, skill: 0 };
      const tile = new OffscreenCanvas(160,112).getContext('2d', {willReadFrequently:true});
      const stage = document.createElement('canvas').getContext('2d');
      stage.canvas.width=400;stage.canvas.height=250;
      stage.translate(200,180);
      if(atlas.naturalWidth!==1280||atlas.naturalHeight!==1008)throw Error('Invalid armory size');
      const cards = document.body.appendChild(document.createElement('div'));
      const nativeDraw = CanvasRenderingContext2D.prototype.drawImage;
      const fail = (key, info) => { if (!failures.has(key)) failures.set(key, info); };

      // Use opaque row endpoints, since the atlas cells contain wide transparent margins.
      function edges(sx,sy) {
        const key = sx + ':' + sy;
        if (!cells.has(key)) {
          tile.clearRect(0,0,160,112);
          tile.drawImage(atlas,sx,sy,160,112,0,0,160,112);
          const data = tile.getImageData(0,0,160,112).data, points = [];
          for (let y=0; y<112; y++) {
            const row = [];
            for (let x=0; x<160; x++) if (data[4*(160*y+x)+3]) row.push(x);
            if (row.length) points.push([row[0]+.5,y+.5], [row.at(-1)+.5,y+.5]);
          }
          cells.set(key,points);
        }
        return cells.get(key);
      }

      function inspect(c, view, weapon, pose, dir=1, pulling=pose===6) {
        const info = {view, weapon, pose, dir, gear:student.look.gear, body:student.look.body};
        let drawn = false;
        c.drawImage = function(image,...args) {
          if (image !== atlas) return nativeDraw.call(this,image,...args);
          drawn = true;
          const [sx,sy,sw,sh,x,y,w,h] = args, m = this.getTransform();
          const row = weapon === 'bow' && pulling ? 8 : Students.keys.indexOf(weapon);
          if (sx !== info.gear*160 || sy !== row*112 || sw !== 160 || sh !== 112)
            fail('incorrect weapon cell', {...info,sx,sy});
          const points = edges(sx,sy);
          if (points.length < 6 || !w || !h || !this.globalAlpha) fail('empty weapon',info);
          if (weapon !== 'bow' && !(dir*(m.a*m.d-m.b*m.c)>0)) fail('incorrect '+weapon+' facing',info);
          if (weapon === 'bow') {
            // The nocks/string lie behind the grip (atlas x=80), even with a separate string pass.
            const back = points.find(([u,v]) => v===56.5 && u<68)?.[0] ?? Math.min(...points.map(p => p[0]));
            if (!(dir*m.a*(80-back)*w/sw > 3)) fail('bow string faces outward: '+view,info);
          }
          if (view === 'card' || view === 'gallery') {
            for (const [u,v] of points) {
              const px = m.a*(x+u*w/sw) + m.c*(y+v*h/sh) + m.e;
              const py = m.b*(x+u*w/sw) + m.d*(y+v*h/sh) + m.f;
              if (px<0 || py<0 || px>=c.canvas.width || py>=c.canvas.height)
                fail('clipped '+view+' '+weapon, {...info,x:px,y:py});
            }
          }
          return nativeDraw.call(this,image,...args);
        };
        return () => {
          delete c.drawImage;
          if (!drawn) fail('missing '+view+' '+weapon,info);
          counts[view]++;
        };
      }

      const mannequin = document.querySelector('#mannequin').getContext('2d');
      for (const profile of applicants) for (let gear=0; gear<8; gear++) {
        student = profile;
        student.look.gear = gear;
        for (const weapon of Students.keys) {
          cards.innerHTML = figure(student,weapon);
          const done = inspect(cards.firstChild.getContext('2d'),'card',weapon,0);
          paintFigures(); await rosterReady; done();
          // Sample between key poses too. The blade can cross the frame during windup.
          showcase = {id:student.id,weapon,action:'attack'};
          for (let ms=250; ms<=1000; ms+=20) {
            const finish = inspect(mannequin,'gallery',weapon,ms,1,ms>=425 && ms<580);
            drawGallery(ms);
            finish();
          }
          for (let pose=0; pose<8; pose++) {
            const finish = inspect(mannequin,'gallery',weapon,pose);
            showcase = {id:student.id,weapon,action:pose<2?'idle':pose<6?'run':'attack'};
            // The gallery attack has its draw at 480 ms and release at 580 ms.
            drawGallery([0,420,0,125,250,375,480,580][pose]);
            finish();
            if (student.id!==0) continue;
            const direct = inspect(stage,'direct',weapon,pose);
            StudentArt.draw(stage,student,weapon,pose);
            direct();
            for (const dir of [1,-1]) {
              const check = inspect(stage,dir===1?'right':'left',weapon,pose,dir);
              actor(stage,{id:'leon',x:0,y:0},weapon,dir,pose,false);
              check();
            }
          }
        }
      }
      // Include turns and full draws. Mirroring the character during an axial
      // spin must also reverse the direction of the weapon in both world views.
      for(const [i,skill] of Engine.skills.entries()){
        student=applicants[i%applicants.length];
        const weapon=skill.group==='magic'?Students.keys[i%Students.keys.length]:skill.group;
        const p=Attack.profile(skill),lag=Attack.flight(skill.group,skill.fx);
        const samples=[-p.windup*.8,-p.windup*.44,-p.windup*.24,-1,0,100];
        for(const ms of samples){
          const pose=Attack.motion(weapon,skill,ms-lag);
          if(!pose)throw Error('Missing pose: '+skill.id);
          const facing=Math.cos((pose.turn||0)*Math.PI/180)<0?-1:1;
          for(const dir of [1,-1]){
            const finish=inspect(stage,'skill',weapon,skill.id+' '+ms,dir*facing,pose.drawn);
            actor(stage,{id:'leon',x:0,y:0},weapon,dir,pose,false);
            finish();
          }
        }
      }
      return {counts, failures:Object.fromEntries(failures)};
    });
    console.log(result.counts);
    assert.deepEqual(errors, []);
    assert.deepEqual(result.counts, {direct:512, right:512, left:512, card:4608, gallery:4608*(8+38), skill:230*6*2});
    assert.deepEqual(result.failures, {});
    console.log('PASS: all 64 weapons, 8 poses, 230 skills and both directions');
  } finally { await browser.close(); }
}
main(process.argv[2]).catch(error => { console.error(error); process.exitCode = 1; });

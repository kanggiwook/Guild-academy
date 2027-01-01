const {test}=require('node:test');
const assert=require('node:assert/strict');
const Students=require('./students.js');
const Engine=require('./engine.js');

test('48 distinct applicants use stable sheet indexes and valid training profiles',()=>{
  const {all,keys,grades}=Students;
  assert.equal(all.length,48);
  assert.equal(new Set(all.map(s=>s.name)).size,48);
  assert.equal(new Set(all.map(s=>JSON.stringify([s.stats,s.aptitude]))).size,48);
  all.forEach((s,id)=>{
    assert.equal(s.id,id);
    assert.equal(s.stats[s.best],Math.max(...Object.values(s.stats)));
    assert.ok(s.cost>0);
    for(const key of keys){
      assert.ok(grades.includes(s.aptitude[key]));
      const stats=Students.train(s,Array(4).fill(key));
      assert.ok(stats[key]>s.stats[key]&&stats[key]<=20);
      assert.equal(stats[key],Array(4).fill(key).reduce((v,w)=>Engine.train(v,w,s.aptitude[w]),s.stats)[key]);
    }
  });
});

test('three different students within 300 G, including a team for every applicant',()=>{
  const ok=Students.eligible;
  assert.ok(ok([0,1,2]));
  for(const ids of [[0,0,1],[0,1],[1,2,3],[0,1,48],[0,1,2,3],[0,1,'2']])assert.equal(ok(ids),false);
  for(const s of Students.all)
    assert.ok(Students.all.some(a=>Students.all.some(b=>ok([a.id,b.id,s.id]))));
});

test('old records keep the original student and separate aptitude from current proficiency',()=>{
  const leon=Students.all[0];
  assert.deepEqual(leon.stats,Engine.initial());
  const plan=['sword','bow','spear','spear'];
  assert.deepEqual(Students.train(leon,plan),plan.reduce((s,w)=>Engine.train(s,w),Engine.initial()));
  assert.equal(Students.train(leon,['spear']).spear,5.5);
  assert.equal(Students.train(Students.all[1],['sword']).sword,11.5);
});

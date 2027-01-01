const {test}=require('node:test');
const assert=require('node:assert/strict');
const Students=require('./students.js');
const Engine=require('./engine.js');

test('48 legacy applicants use stable sheet indexes and valid training profiles',()=>{
  const {all,keys,grades}=Students;
  assert.equal(all.length,48);
  assert.equal(new Set(all.map(s=>s.name)).size,all.length);
  assert.equal(all[47].origin,'남부의 궁정 악사');
  assert.equal(new Set(all.map(s=>JSON.stringify([s.stats,s.aptitude]))).size,all.length);
  all.forEach((s,id)=>{
    assert.equal(s.id,id);
    assert.equal(s.gender,id%2===0?'male':'female');
    assert.ok(s.origin);
    assert.equal(s.stats[s.best],Math.max(...Object.values(s.stats)));
    assert.ok(s.cost>0);
    assert.ok(Object.values(s.aptitude).includes('S'));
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
  assert.equal(ok([0,1,48]),false);
  for(const ids of [[0,0,1],[0,1],[1,2,3],[0,1,72],[0,1,2,3],[0,1,'2']])assert.equal(ok(ids),false);
  for(const s of Students.all)
    assert.ok(Students.all.some(a=>Students.all.some(b=>ok([a.id,b.id,s.id]))));
});

test('old records keep the original student and separate aptitude from current proficiency',()=>{
  const leon=Students.all[0];
  const lia=Students.all[1];
  assert.deepEqual([leon.name,leon.origin,leon.cost],['레온','용병단 견습생',90]);
  assert.deepEqual([lia.name,lia.origin,lia.cost],['리아','숲지기의 딸',90]);
  assert.deepEqual(leon.stats,Engine.initial());
  const plan=['sword','bow','spear','spear'];
  assert.deepEqual(Students.train(leon,plan),plan.reduce((s,w)=>Engine.train(s,w),Engine.initial()));
  assert.equal(Students.train(leon,['spear']).spear,5.5);
  assert.equal(Students.train(lia,['sword']).sword,11.5);
});

test('생성 시드는 32비트 범위에서 재현되고 명단과 저장 객체를 공유하지 않는다', () => {
  const saved = JSON.stringify(Students.all);
  for (const seed of [0, 1, 17, 0x7fffffff, 0x80000000, 0xffffffff]) {
    const first = Students.generate(seed);
    const roundtrip = JSON.parse(JSON.stringify(first));
    const other = Students.generate((seed+1) >>> 0);
    assert.notDeepEqual(other.map(s => s.name), first.map(s => s.name));
    assert.notDeepEqual(other.map(s => s.look), first.map(s => s.look));
    assert.notDeepEqual(other.map(s => s.stats), first.map(s => s.stats));
    first[0].stats.sword = 100;
    first[0].look.head = -1;
    first.pop();
    assert.deepEqual(Students.generate(seed), roundtrip);
    assert.ok(roundtrip.every(Students.valid));
  }
  assert.equal(JSON.stringify(Students.all), saved);
  for (const seed of [-1, 2**32, .5, null, '1', undefined, NaN]) {
    assert.throws(() => Students.generate(seed), RangeError);
  }
});

test('100개 기수에서 이름·출신·머리·몸·숙련 조합이 중복되지 않고 모두 영입 가능하다', () => {
  const ids = Array.from({length:72}, (_,i) => i);
  for (let seed = 0; seed < 100; seed++) {
    const cohort = Students.generate(seed);
    assert.deepEqual(cohort.map(s => s.id), ids);
    for (const field of ['head','body']) {
      assert.deepEqual(cohort.map(s => s.look[field]).sort((a,b) => a-b), ids);
    }
    assert.equal(new Set(cohort.map(s => s.name)).size, 72);
    assert.equal(new Set(cohort.map(s => s.origin)).size, 72);
    assert.equal(new Set(cohort.map(s => JSON.stringify(s.stats))).size, 72);
    assert.equal(cohort.find(s => s.origin === '숲지기의 딸').gender, 'female');
    assert.equal(cohort.filter(s => s.gender === 'female').length, 36);
    assert.ok(cohort.some(s => s.look.head !== s.look.body));
    assert.ok(cohort.some(s => s.look.head % 2 !== s.id % 2));
    const byCost = [...cohort].sort((a,b) => a.cost-b.cost);
    for (const s of cohort) {
      assert.ok(Students.valid(s));
      const { head, body, colors, gear } = s.look;
      assert.equal(head % 2, body % 2);
      assert.equal(s.gender, head % 2 ? 'female' : 'male');
      assert.ok(Number.isInteger(colors) && colors >= 1 && colors <= 65535);
      assert.ok(Number.isInteger(gear) && gear >= 0 && gear <= 7);
      assert.match(s.name, /^[가-힣]{2,4}$/u);
      assert.match(s.trait, /\+0\.[123]$/);
      assert.equal(s.stats[s.best], Math.max(...Object.values(s.stats)));
      const team = [s.id, ...byCost.filter(t => t.id !== s.id).slice(0,2).map(t => t.id)];
      assert.ok(Students.eligible(team, cohort));
    }
    const top = byCost.slice(-3);
    assert.equal(Students.eligible(top.map(s => s.id), cohort), top.reduce((n,s) => n+s.cost,0) <= 300);
  }
  assert.equal(Students.eligible([0,,2]), false);
  assert.equal(Students.eligible(null), false);
});

test('12개 기질은 조건에 해당하는 주차에만 가산점을 적용하고 저장 후 동일하게 계산된다', () => {
  const roster = Students.generate(2048);
  const rules = {
    '승부욕': (w) => w === 'sword', '침착함': w => w === 'spear', '집중력': w => w === 'bow',
    '끈기': (w,i,p) => p[i-1] === w, '호기심': (w,i,p) => i > 0 && p[i-1] !== w,
    '적응력': (w,i,p) => !p.slice(0,i).includes(w), '열정': (_,i) => i < 2,
    '대기만성': (_,i) => i >= 2, '성실함': () => true,
    '탐구심': (w,i,p,n) => n < 10, '완벽주의': (w,i,p,n) => n >= 10,
    '자신감': (w,i,p,n,s) => w === s.best
  };
  const triggered = new Set();
  for (const student of roster) {
    const kind = student.trait.split(' ')[0];
    const amount = Number(student.trait.split('+')[1]);
    for (const weapon of Students.keys) {
      const plan = [weapon, weapon, 'sword', 'spear'];
      const expected = plan.reduce((stats,w,i) => {
        const next = Engine.train(stats, w, student.aptitude[w]);
        if (rules[kind](w, i, plan, stats[w], student)) {
          next[w] = Math.round(10 * (next[w] + amount)) / 10;
          triggered.add(kind);
        }
        return next;
      }, student.stats);
      assert.deepEqual(Students.train(JSON.parse(JSON.stringify(student)), plan), expected);
    }
  }
  assert.equal(triggered.size, 12);
  assert.deepEqual(roster, Students.generate(2048));
});

test('잘못된 저장 문자열과 외형, 수치, 등급, 가격, 추가 필드를 거부한다', () => {
  const s = Students.generate(123)[0];
  assert.ok(Students.valid(s));
  for (const bad of [null, false, {}, [], 'x', Students.all[0]]) assert.equal(Students.valid(bad), false);
  for (const patch of [
    {id:72}, {id:-1}, {name:'<img>'}, {name:'하나둘셋다'}, {name:['진아']},
    {origin:'<script>'}, {gender:'x'}, {trait:'성실함 · 매주 훈련 +1.0'}, {trait:null},
    {best:'invalid'}, {cost:s.cost+1}, {stats:null}, {look:{}}, {extra:true},
    {stats:{...s.stats, sword:NaN}}, {stats:{...s.stats, bow:{toString:null}}},
    {aptitude:{...s.aptitude, spear:'SS'}}, {aptitude:{...s.aptitude, other:'B'}}
  ]) assert.equal(Students.valid({...s,...patch}), false, JSON.stringify(patch));
  for (const patch of [
    {head:72}, {body:-1}, {body:s.look.body^1}, {gear:8}, {gear:.2},
    {colors:'1'}, {colors:65536}, {colors:0}
  ]) assert.equal(Students.valid({...s,look:{...s.look,...patch}}), false);
});

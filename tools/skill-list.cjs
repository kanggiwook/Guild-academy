const {writeFileSync} = require('node:fs');
const {join} = require('node:path');
const {skills} = require('../engine.js');
const Learning = require('../learning.js');
const pupil = {attrs:{}, stats:{}};

const labels = {
  sword: '검술', spear: '창술', bow: '궁술', dagger: '단검술', axe: '도끼술',
  hammer: '망치술', shield: '방패술', staff: '지팡이술', magic: '공통 마법',
  fire: '화염', ice: '냉기', storm: '번개', earth: '대지', wind: '바람',
  light: '빛', shadow: '암흑', nature: '자연',
};

function cell(value) {
  return String(value).replace(/[\\|`*_]/g, '\\$&')
    .replaceAll('<', '&lt;').replaceAll('>', '&gt;').replace(/\r\n?|\n/g, '<br>');
}

const categories = new Map();
for (const skill of skills) {
  const category = skill.element || skill.group;
  if (!category || !skill.name || !skill.desc || !Number.isFinite(skill.cd)) {
    throw new Error(`기술 목록에 필요한 데이터 누락: ${skill.id}`);
  }
  if (!categories.has(category)) categories.set(category, []);
  categories.get(category).push(skill);
}

const lines = [
  '# 스킬 목록',
  '',
  `현재 [전투 엔진](../engine.js)에 등록된 기술은 총 ${skills.length}종이다. 계열과 속성은 엔진에 처음 등장하는 순서로 나열하고, 각 표에서도 엔진의 기술 순서를 따른다.`,
  '',
  '입학할 때는 주특기 기본기만 갖는다. 학생별 습득 목록에서 출전 무기 기술 하나와 공통 마법 하나까지 장착한다. 전투 중 발동 조건이 충족되면 자동으로 사용한다. 미습득 기술은 도감에서 집중 목표로 지정할 수 있다.',
  '',
  '수업과 분기별 첫 실전에서 학습량이 쌓인다. 요구치와 학습량을 모두 채우면 습득한다. 가속 열의 능력치 기준에 도달하거나 해당 계열에 재능이 있으면 더 빨리 배운다. [학습 규칙](training-and-combat.md)을 참고한다.',
  '',
  '재사용 시간, 피해량, 회복량, 거리, 효과 지속 시간은 현재 실습을 위한 임시 값이다. 세계관과 육성의 확정 방향은 [결정 기록](decisions.md)에 정리했다.',
  '',
];

for (const [category, entries] of categories) {
  const label = Object.hasOwn(labels, category) ? labels[category] : category;
  const {course} = Learning.status(pupil, entries[0].id);
  lines.push(`## ${cell(label)} ${entries.length}종`, '', `주요 수업은 **${course}**이다.`, '',
    '| 이름 | 습득 조건 | 학습량 | 가속 | 재사용 (초) | 효과 |', '| --- | --- | ---: | --- | ---: | --- |');
  for (const {id, group, name, cd, desc} of entries) {
    const rule = Learning.status(pupil, id);
    if (rule.course !== course) throw new Error(`수업 불일치: ${id}`);
    const condition = rule.level ? (group === 'magic' ? '마력 ' : '숙련 ') + rule.level : rule.requirement;
    const boost = rule.need === 1 ? '—' : `${rule.attr} ${rule.bonusAt} · ${rule.family}`;
    lines.push(`| ${[name, condition, rule.need, boost, cd, desc].map(cell).join(' | ')} |`);
  }
  lines.push('');
}

const markdown = lines.join('\n');
if (process.argv.includes('--stdout')) process.stdout.write(markdown);
else writeFileSync(join(__dirname, '../docs/skills.md'), markdown);

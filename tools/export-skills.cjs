// Export the same combat effects and acquisition rules used by the browser edition.
const fs = require('node:fs'), vm = require('node:vm'), path = require('node:path');
const root = path.resolve(__dirname, '..');
function load(file, marker, extra) {
  const js = fs.readFileSync(path.join(root, file), 'utf8');
  if (!js.includes(marker)) throw Error('Check data source in ' + file);
  vm.runInContext(js.replace(marker, extra + '\n' + marker), context);
}
const context = vm.createContext({});
load('engine.js', 'const byId = new Map', 'globalThis.rules = rules; globalThis.skills = skills;');
load('learning.js', 'function knows(', 'globalThis.lessons = rules;');
const rows = context.skills.map((skill, idx) => {
  const { range, aim, effects } = context.rules.get(skill.id) || {};
  const lesson = context.lessons.get(skill.id);
  if (!lesson) throw Error(skill.id);
  const desc = skill.desc.replaceAll('약초사와','위급한 아군과').replaceAll('약초사','위급한 아군')
    .replaceAll('습격병','늑대·박쥐').replaceAll('투석병','원거리 적')
    .replaceAll('베테랑','베테랑(없으면 위급한 아군)');
  return { ...skill, desc, idx, reach:range, aim, effects, ...lesson };
});
fs.writeFileSync(path.join(root, 'godot/skills.json'), '[\n' + rows.map(s=>JSON.stringify(s)).join(',\n') + '\n]\n');
console.log(rows.length, 'skills exported');
load('students.js', 'const traits = new Map', 'globalThis.pool = {maleNames,femaleNames,origins};');
fs.writeFileSync(path.join(root,'godot/names.json'), JSON.stringify(context.pool, null, 2)+'\n');
const events = { campus:require('../events.js'), realm:require('../world-events.js') };
fs.writeFileSync(path.join(root, 'godot/events.json'), JSON.stringify(events,null,2)+'\n');

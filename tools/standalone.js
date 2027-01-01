// Build a self-contained, offline copy. No external services or packages.
const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(__dirname, '..');
const read = name => fs.readFileSync(path.join(root, name), 'utf8');
function image(name) {
  const type = name.endsWith('.svg') ? 'svg+xml' : 'png';
  const raw = fs.readFileSync(path.join(root, 'assets', name));
  return 'data:image/' + type + ';base64,' + raw.toString('base64');
}
const dynamic = ['actors.png','canal.png','students.png','armory.png','sword.svg','spear.svg','bow.svg'];
const files = Object.fromEntries(dynamic.map(name=>[name,image(name)]));
const html = read('index.html')
  .replace(/<link rel="stylesheet" href="([\w-]+\.css)">/g, (_,name) => '<style>'+read(name)+'</style>')
  .replace(/<script src="([\w-]+\.js)"><\/script>/g, (_, name) => '<script>\n'+read(name)+'\n</script>')
  .replace(/assets\/([\w-]+\.(?:png|svg))/g, (_, name) => image(name))
  .replace("'use strict';", () => "'use strict';\nconst files = "+JSON.stringify(files)+";")
  .replace("assets/'+w+'.svg", "'+files[w+'.svg']+'")
  .replace("'assets/'+id+'.png'", "files[id+'.png']");
if (html.includes('assets/') || html.includes('<script src=') || html.includes('rel="stylesheet"')) throw Error('Unbundled resource');
fs.writeFileSync(process.argv[2] || 'Guild-Academy.html', html);

// Build a self-contained, offline copy. No external services or packages.
const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(__dirname, '..');
const read = name => fs.readFileSync(path.join(root, name), 'utf8');
const images = {};
for (const name of ['actors.png','canal.png','skills.png','portrait.png','sword.svg','spear.svg','bow.svg']) {
  const type = name.endsWith('.svg') ? 'svg+xml' : 'png';
  const raw = fs.readFileSync(path.join(root, 'assets', name));
  images[name] = 'data:image/' + type + ';base64,' + raw.toString('base64');
}
const html = read('index.html')
  .replace('<link rel="stylesheet" href="style.css">', () => '<style>'+read('style.css')+'</style>')
  .replace(/<script src="([\w-]+\.js)"><\/script>/g, (_, name) => '<script>\n'+read(name)+'\n</script>')
  .replace(/assets\/(skills|portrait)\.png/g, (_, id) => images[id+'.png'])
  .replace("'use strict';", () => "'use strict';\nconst files = "+JSON.stringify(images)+";")
  .replace("assets/'+w+'.svg", "'+files[w+'.svg']+'")
  .replace("'assets/'+id+'.png'", "files[id+'.png']");
if (html.includes('assets/') || html.includes('<script src=')) throw Error('Unbundled resource');
fs.writeFileSync(process.argv[2] || 'Guild-Academy.html', html);

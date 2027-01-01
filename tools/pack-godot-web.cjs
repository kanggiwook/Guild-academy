// Pack Godot's single-threaded Web release as a portable file. No HTTP server
// is required. Engine, PCK and audio worklets all come from the same export.
const fs = require('node:fs');
const zlib = require('node:zlib');
const path = require('node:path');
const [root, out] = process.argv.slice(2);
if (!root || !out) throw Error('node tools/pack-godot-web.cjs <export-directory> <output.html>');
const read = name => fs.readFileSync(path.join(root, 'index.' + name));
const data = (ext, mime) => 'data:' + mime + ';base64,' + read(ext).toString('base64');
let html = read('html').toString();
let engine = read('js').toString();
for (const name of ['audio.worklet.js','audio.position.worklet.js']) {
  const url = data(name, 'text/javascript');
  engine = engine.replace('`${loadPath}.' + name + '`', () => JSON.stringify(url));
}
const payload = {};
for(const ext of ['wasm','pck']) {
  payload['index.'+ext] = zlib.gzipSync(read(ext), {level:6}).toString('base64');
}
const loader = `
const embedded = ${JSON.stringify(payload)};
async function readGameFile(name) {
  const encoded = embedded[name];
  if (!encoded) return fetch(name);
  const bytes = Uint8Array.fromBase64 ? Uint8Array.fromBase64(encoded) :
    Uint8Array.from(atob(encoded), c => c.charCodeAt(0));
  const stream = new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'));
  return new Response(stream, {headers:{'Content-Type': name.endsWith('.wasm') ? 'application/wasm' : 'application/octet-stream'}});
}`;
if(!engine.includes('return fetch(file)')) throw Error('Check Godot web loader');
engine = engine.replace('return fetch(file)', 'return readGameFile(file)');
html = html.replace('<script src="index.js"></script>', () => '<script>'+loader+'\n'+engine+'</script>');
for (const image of ['icon.png','apple-touch-icon.png','png']) {
  html = html.replace('"index.'+image+'"', () => '"'+data(image, 'image/png')+'"');
}
fs.writeFileSync(out,html);

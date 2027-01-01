// node tools/export-actors.cjs [--sword-alt | --measure]
// Requires Playwright and Chromium. PNGs are rendered from the browser sources.
const assert = require('node:assert/strict');
const {readFile, writeFile, mkdir} = require('node:fs/promises');
const {createServer} = require('node:http');
const {join, resolve} = require('node:path');
const {chromium} = require('playwright');

const root = resolve(__dirname, '..');
const output = join(root, 'godot', 'art', 'actors');
const exportConfig = {
  rowsPerPage: 24,
  hero: {width: 96, height: 64, footX: 35, footY: 58},
  monster: {width: 104, height: 80, footX: 45, footY: 72},
  seeds: [48271, 103119],
  actions: {
    sword: 'vortex', spear: 'pierce', bow: 'snipe', dagger: 'knifeRush',
    axe: 'chop', hammer: 'slam', shield: 'bash', staff: 'staffJab',
  },
  swordAlternates: ['jab', 'overhead', 'cleave'],
  phases: [-.89, -.54, -.18, 0, .23, .69],
  monsters: ['wolf', 'orc', 'slime', 'bat', 'shaman', 'golem'],
};

const scripts = ['engine.js', 'students.js', 'attack.js', 'appearance.js', 'student-art.js', 'arena-art.js'];
const imageKeys = ['students', 'armory'];
const assets = imageKeys.map(name => 'assets/' + name + '.png');

function serve() {
  return createServer(async (request, response) => {
    if (request.url === '/') {
      response.setHeader('Content-Type', 'text/html; charset=utf-8');
      response.end('<!doctype html><meta charset="utf-8"><script>const sprites = Object.fromEntries(' +
        JSON.stringify(imageKeys) + '.map(name => [name, Object.assign(new Image(), {src: "/assets/" + name + ".png"})]));</script>' +
        scripts.map(name => '<script src="/' + name + '"></script>').join(''));
      return;
    }
    const name = request.url.slice(1);
    if (![...scripts, ...assets].includes(name)) {
      response.statusCode = 404;
      response.end();
      return;
    }
    try {
      response.setHeader('Content-Type', name.endsWith('.png') ? 'image/png' : 'text/javascript; charset=utf-8');
      response.end(await readFile(join(root, name)));
    } catch {
      response.statusCode = 500;
      response.end();
    }
  });
}

async function browserSetup(config) {
  await Promise.all(Object.values(sprites).map(image => image.decode()));
  const roster = config.seeds.flatMap(seed => Students.generate(seed));
  const looks = new Set(roster.map(({look}) => JSON.stringify(look)));
  if (roster.length !== 144 || looks.size !== roster.length) {
    throw new Error('Expected 144 distinct generated appearances');
  }

  function surface(width, height) {
    const canvas = document.createElement('canvas');
    canvas.width = width;
    canvas.height = height;
    return canvas;
  }

  const scan = {width: 160, height: 144, footX: 74, footY: 104};
  const tile = surface(scan.width, scan.height);
  const context = tile.getContext('2d', {willReadFrequently: true});
  const skills = new Map(Engine.skills.map(skill => [skill.id, skill]));
  function attackPoses(weapon, id) {
    const skill = skills.get(id);
    const {windup, hits} = Attack.profile(skill);
    if (hits.length !== 1) throw new Error('Representative attack must be a single animation');
    const recovery = weapon === 'bow' ? 365 : Math.max(295, windup * .98);
    const flight = Attack.flight(weapon, skill.fx);
    return config.phases.map(phase =>
      Attack.motion(weapon, skill, phase * (phase < 0 ? windup : recovery) - flight));
  }
  const poses = Object.fromEntries(Students.keys.map(weapon =>
    [weapon, [0, 1, 2, 3, 4, 5, ...attackPoses(weapon, config.actions[weapon])]]));
  const swordAlternates = config.swordAlternates.flatMap(id => attackPoses('sword', id));
  const bounds = {hero: [Infinity, Infinity, -Infinity, -Infinity], monster: [Infinity, Infinity, -Infinity, -Infinity]};
  function draw(kind, paint, strict = true) {
    context.clearRect(0, 0, scan.width, scan.height);
    context.save();
    context.translate(scan.footX, scan.footY);
    context.imageSmoothingEnabled = false;
    paint(context);
    context.restore();
    const pixels = context.getImageData(0, 0, scan.width, scan.height).data;
    let left = scan.width, right = -1, top = scan.height, bottom = -1;
    for (let y = 0; y < scan.height; y++) {
      for (let x = 0; x < scan.width; x++) {
        if (!pixels[(y * scan.width + x) * 4 + 3]) continue;
        left = Math.min(left, x);
        right = Math.max(right, x);
        top = Math.min(top, y);
        bottom = y;
      }
    }
    if (right < 0 || left === 0 || right === scan.width - 1 || top === 0 || bottom === scan.height - 1) {
      throw new Error(kind + ' frame missing or clipped by render surface');
    }
    const points = [left - scan.footX, top - scan.footY, right - scan.footX, bottom - scan.footY];
    const range = bounds[kind];
    for (let i = 0; i < 4; i++) range[i] = i < 2 ? Math.min(range[i], points[i]) : Math.max(range[i], points[i]);
    const {width, height, footX, footY} = config[kind];
    if (strict && (points[0] + footX < 1 || points[1] + footY < 1 ||
        points[2] + footX >= width - 1 || points[3] + footY >= height - 1)) {
      throw new Error(kind + ' frame exceeds cell: ' + points.join(','));
    }
  }

  function hero(profile, weapon, pose, strict) {
    draw('hero', c => {
      c.scale(.5, .5); // Match the scale used by the browser battlefield.
      StudentArt.draw(c, profile, weapon, pose, false);
    }, strict);
  }

  function monster(type, pose, boss, strict) {
    draw('monster', c => ArenaArt.monster(c, type, pose, boss ? 0 : pose * 125, boss), strict);
  }

  function sheet(kind, columns, rows, paint) {
    const {width, height, footX, footY} = config[kind];
    const canvas = surface(width * columns, height * rows);
    const c = canvas.getContext('2d');
    c.imageSmoothingEnabled = false;
    for (let y = 0; y < rows; y++) {
      for (let x = 0; x < columns; x++) {
        paint(x, y);
        c.drawImage(tile, scan.footX - footX, scan.footY - footY, width, height,
          x * width, y * height, width, height);
      }
    }
    return canvas.toDataURL('image/png').split(',')[1];
  }

  window.actorExport = {
    heroSheet(weapon, page) {
      const start = page * config.rowsPerPage;
      return sheet('hero', 12, config.rowsPerPage, (x, y) =>
        hero(roster[start + y], weapon, poses[weapon][x]));
    },
    swordAltSheet(page) {
      const start = page * config.rowsPerPage;
      return sheet('hero', swordAlternates.length, config.rowsPerPage, (x, y) =>
        hero(roster[start + y], 'sword', swordAlternates[x]));
    },
    monsterSheet() {
      return sheet('monster', 8, 12,
        (x, y) => monster(config.monsters[y % 6], x, y >= 6));
    },
    measure() {
      const profiles = new Set();
      for (const profile of roster) {
        for (const [weapon, frames] of Object.entries(poses)) {
          for (const [i, pose] of frames.entries()) {
            hero(profile, weapon, pose, false);
            if (weapon === 'sword' && i === 0) profiles.add(tile.toDataURL());
          }
        }
        for (const pose of swordAlternates) hero(profile, 'sword', pose, false);
      }
      if (profiles.size !== roster.length) throw new Error('Duplicate sword idle frame found');
      for (const type of config.monsters) {
        for (const boss of [false, true]) for (let pose = 0; pose < 8; pose++) monster(type, pose, boss, false);
      }
      return {bounds, unique: profiles.size};
    },
    getBounds() { return Object.fromEntries(Object.entries(bounds).filter(([, range]) => Number.isFinite(range[0]))); },
  };
  return {count: roster.length, weapons: Students.keys, pages: roster.length / config.rowsPerPage};
}

async function main() {
  const server = serve();
  let browser;
  try {
    await new Promise((resolve, reject) => {
      server.once('error', reject);
      server.listen(0, '127.0.0.1', resolve);
    });
    browser = await chromium.launch({executablePath: process.env.CHROMIUM_PATH || '/usr/bin/chromium'});
    const page = await browser.newPage();
    await page.goto('http://127.0.0.1:' + server.address().port);
    const roster = await page.evaluate(browserSetup, exportConfig);
    if (process.argv.includes('--measure')) {
      console.log(await page.evaluate(() => actorExport.measure()));
      return;
    }
    await mkdir(output, {recursive: true});
    let totalBytes = 0;
    let decodedBytes = 0;
    let maxDecoded = 0;

    async function save(name, base64, width, height) {
      assert.ok(width <= 8192 && height <= 8192, name);
      const png = Buffer.from(base64, 'base64');
      assert.equal(png.readUInt32BE(16), width, name);
      assert.equal(png.readUInt32BE(20), height, name);
      await writeFile(join(output, name), png);
      totalBytes += png.length;
      decodedBytes += width * height * 4;
      maxDecoded = Math.max(maxDecoded, width * height * 4);
    }

    const altOnly = process.argv.includes('--sword-alt');
    for (const weapon of altOnly ? [] : roster.weapons) {
      for (let i = 0; i < roster.pages; i++) {
        const data = await page.evaluate(([weapon, page]) => actorExport.heroSheet(weapon, page), [weapon, i]);
        await save('hero_' + weapon + '_' + i + '.png', data,
          exportConfig.hero.width * 12, exportConfig.hero.height * exportConfig.rowsPerPage);
      }
      console.log(weapon + ': ' + roster.pages + ' pages');
    }
    if (!altOnly) {
      const monsters = await page.evaluate(() => actorExport.monsterSheet());
      await save('monsters.png', monsters, exportConfig.monster.width * 8, exportConfig.monster.height * 12);
    }
    for (let i = 0; i < roster.pages; i++) {
      const data = await page.evaluate(page => actorExport.swordAltSheet(page), i);
      await save('hero_sword_alt_' + i + '.png', data, exportConfig.hero.width * 18,
        exportConfig.hero.height * exportConfig.rowsPerPage);
    }
    console.log(await page.evaluate(() => actorExport.getBounds()));
    console.log({
      appearances: roster.count, sheets: altOnly ? roster.pages : (roster.weapons.length + 1) * roster.pages + 1,
      pngMiB: +(totalBytes / 2**20).toFixed(2), maxSheetRgbaMiB: +(maxDecoded / 2**20).toFixed(2),
      allRgbaMiB: +(decodedBytes / 2**20).toFixed(2),
    });
  } finally {
    if (browser) await browser.close();
    await new Promise(resolve => server.close(resolve));
  }
}

main().catch(error => {
  console.error(error);
  process.exitCode = 1;
});

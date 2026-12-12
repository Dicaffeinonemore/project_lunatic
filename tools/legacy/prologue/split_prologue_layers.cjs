// Extract the playable planes of the forest prologue at their native resolution.
const assert = require('node:assert/strict');
const { fs, path, root, dependency } = require('../godot/tools/extract/common.cjs');
const sharp = dependency('sharp');

const inputRoot = path.join(root, 'output/prologue-maps-v3-forest');
const outputRoot = path.join(root, 'output/prologue-maps-v3-forest-layers');
const patchRoot = path.join(outputRoot, 'character-patches');
const patchIndex = path.join(patchRoot, 'patches.json');
const characterPatches = fs.existsSync(patchIndex) ? JSON.parse(fs.readFileSync(patchIndex, 'utf8')) : {};
const worldScale = Math.round((540 / 724) * 1e6) / 1e6;
const viewportBottom = 540;
const underlap = 24;

const scenes = [
  { id: '01-blood-moon-approach', walk: [654, 692],
    edge: [[0, 646], [350, 642], [650, 641], [900, 644], [1220, 643], [1650, 642], [1860, 646], [2171, 643]] },
  { id: '02-burning-village-gate', walk: [596, 700],
    edge: [[0, 580], [155, 586], [430, 579], [675, 574], [1030, 569], [1220, 568], [1440, 573], [1660, 583], [1920, 581], [2171, 586]] },
  { id: '03-ash-choked-lane', walk: [559, 695],
    edge: [[0, 544], [245, 538], [475, 543], [785, 549], [1080, 541], [1325, 540], [1510, 535], [1680, 541], [1870, 542], [2171, 549]] },
  { id: '04-panicked-market', walk: [584, 699],
    edge: [[0, 570], [260, 573], [515, 560], [770, 549], [945, 554], [1175, 557], [1390, 555], [1580, 545], [1800, 563], [2020, 572], [2171, 573]] },
  { id: '05-butchers-corner', walk: [564, 676],
    edge: [[0, 553], [234, 550], [440, 540], [643, 542], [810, 548], [1080, 550], [1270, 544], [1480, 544], [1700, 543], [1885, 540], [2010, 544], [2171, 553]] },
  { id: '06-burning-town-square', walk: [553, 701],
    edge: [[0, 543], [300, 532], [528, 524], [775, 518], [915, 536], [1110, 539], [1280, 517], [1445, 524], [1620, 528], [1840, 523], [2040, 534], [2171, 542]] },
  { id: '07-burning-bell-tower', walk: [592, 689],
    edge: [[0, 580], [245, 583], [496, 576], [700, 566], [925, 570], [1130, 572], [1420, 575], [1595, 576], [1840, 570], [2010, 580], [2171, 584]] },
  { id: '08-riverside-escape', walk: [594, 680],
    edge: [[0, 573], [234, 571], [470, 571], [690, 573], [920, 573], [1185, 576], [1370, 579], [1530, 581], [1740, 577], [1930, 581], [2171, 581]] },
  { id: '09-windswept-blood-moon-field', walk: [627, 672],
    edge: [[0, 618], [245, 611], [490, 608], [730, 613], [940, 618], [1150, 612], [1370, 614], [1570, 613], [1830, 615], [1980, 618], [2171, 617]] },
];

function seamPixels(points, width) {
  assert.equal(points[0][0], 0);
  assert.equal(points.at(-1)[0], width - 1);
  const seam = new Uint16Array(width);
  for (let segment = 1; segment < points.length; segment++) {
    const [x0, y0] = points[segment - 1];
    const [x1, y1] = points[segment];
    assert(x1 > x0);
    for (let x = x0; x <= x1; x++) seam[x] = Math.round(y0 + (y1 - y0) * (x - x0) / (x1 - x0));
  }
  return seam;
}

async function heroPose(name) {
  const catalog = require('../godot/phase14/movesets/frames.json')[name];
  const [page, left, top, width, height, pivotX, pivotY] = catalog.clips.idle[0];
  const ratio = catalog.pixelScale * (catalog.clipScale?.idle || 1) / worldScale;
  const image = await sharp(path.join(root, catalog.pages[page])).extract({ left, top, width, height })
    .resize(Math.round(width * ratio), Math.round(height * ratio), { fit: 'fill', kernel: 'nearest' }).png().toBuffer();
  return { image, x: Math.round(pivotX * ratio), y: Math.round(pivotY * ratio) };
}

async function splitScene(scene, hero, otherHero) {
  const source = path.join(inputRoot, scene.id + '.png');
  const { data: original, info } = await sharp(source).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
  const { width, height } = info;
  const seam = seamPixels(scene.edge, width);
  const floorY = Math.min(...seam);
  const maxSeam = Math.max(...seam);
  const backgroundHeight = Math.min(height, maxSeam + underlap);
  assert(scene.walk[0] > maxSeam && scene.walk[0] < scene.walk[1] && scene.walk[1] < height, scene.id);

  const patch = characterPatches[scene.id];
  let scenery = original;
  if (patch) {
    const input = path.join(patchRoot, patch.file);
    const [left, top] = patch.offset;
    const { data, info: bounds } = await sharp(input).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
    assert(left >= 0 && top >= 0 && left + bounds.width <= width && top + bounds.height <= height, scene.id);
    for (let y = 0; y < bounds.height; y++) {
      for (let x = 0; x < bounds.width; x++) {
        assert(data[(y * bounds.width + x) * 4 + 3] === 0 || top + y < seam[left + x],
          scene.id + ' character edit overlaps the floor');
      }
    }
    scenery = await sharp(original, { raw: { width, height, channels: 4 } })
      .composite([{ input, left, top }]).raw().toBuffer();
  }
  const background = Buffer.alloc(width * backgroundHeight * 4);
  const floor = Buffer.alloc(width * (height - floorY) * 4);
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      const offset = (y * width + x) * 4;
      if (y < seam[x] + underlap) scenery.copy(background, offset, offset, offset + 4);
      if (y >= seam[x]) original.copy(floor, offset - floorY * width * 4, offset, offset + 4);
    }
  }

  const folder = path.join(outputRoot, scene.id);
  fs.mkdirSync(folder, { recursive: true });
  const backgroundPath = path.join(folder, 'background.png');
  const floorPath = path.join(folder, 'floor.png');
  await Promise.all([
    sharp(background, { raw: { width, height: backgroundHeight, channels: 4 } }).png().toFile(backgroundPath),
    sharp(floor, { raw: { width, height: height - floorY, channels: 4 } }).png().toFile(floorPath),
  ]);

  const rebuild = await sharp({ create: { width, height, channels: 4, background: 'transparent' } }).composite([
    { input: backgroundPath, left: 0, top: 0 },
    { input: floorPath, left: 0, top: floorY },
  ]).raw().toBuffer();
  assert(rebuild.equals(scenery), scene.id + ' differs from the expected composite');

  const referenceX = [Math.round(width * .39), Math.round(width * .62)];
  const guides = Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="${height}">
    <rect x="0" y="${scene.walk[0]}" width="${width}" height="${scene.walk[1] - scene.walk[0]}" fill="#56dce0" opacity=".08"/>
    ${scene.walk.map(y => `<path d="M0 ${y}H${width}" stroke="#70ebec" stroke-width="2" stroke-dasharray="13 10" opacity=".84"/>`).join('')}
  </svg>`);
  const proof = await sharp(rebuild, { raw: { width, height, channels: 4 } }).composite([
    { input: guides, left: 0, top: 0 },
    { input: hero.image, left: referenceX[0] - hero.x, top: scene.walk[0] + 4 - hero.y },
    { input: otherHero.image, left: referenceX[1] - otherHero.x, top: scene.walk[1] - 4 - otherHero.y },
  ]).png().toBuffer();

  const originY = round(viewportBottom - height * worldScale);
  return {
    proof,
    info: {
      id: scene.id,
      source: '../prologue-maps-v3-forest/' + scene.id + '.png',
      canvas: [width, height],
      background: { file: scene.id + '/background.png', offset: [0, 0] },
      floor: { file: scene.id + '/floor.png', offset: [0, floorY] },
      seam: scene.edge,
      walkYSource: scene.walk,
      walkYWorld: scene.walk.map(y => round(originY + y * worldScale)),
      worldOrigin: [0, originY],
      ...(patch && { backdropCharacterPatch: 'character-patches/' + patch.file }),
    },
  };
}

function round(value) {
  return Math.round(value * 100) / 100;
}

async function overview(proofs) {
  const cellW = 650;
  const cellH = 245;
  const cols = 3;
  const images = [];
  for (let i = 0; i < proofs.length; i++) {
    const left = i % cols * cellW + 7;
    const top = Math.floor(i / cols) * cellH + 5;
    const input = await sharp(proofs[i].proof).resize(636, 212).png().toBuffer();
    const title = proofs[i].info.id.replaceAll('-', ' ').replace(/^\d\d /, prefix => prefix + ' / ');
    const label = Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="636" height="19"><text x="0" y="14" font-family="sans-serif" font-size="13" fill="#ded2c5">${title}</text></svg>`);
    images.push({ input: label, left, top }, { input, left, top: top + 22 });
  }
  await sharp({ create: { width: cellW * cols, height: cellH * Math.ceil(proofs.length / cols), channels: 3, background: '#191518' } })
    .composite(images).jpeg({ quality: 92 }).toFile(path.join(outputRoot, 'overview.jpg'));
}

async function main() {
  const [barel, viesa] = await Promise.all([heroPose('barel'), heroPose('viesa')]);
  const results = [];
  for (const scene of scenes) results.push(await splitScene(scene, barel, viesa));
  await overview(results);
  const catalog = {
    formatVersion: 1,
    worldPixelsPerSourcePixel: worldScale,
    referenceStandingWorldHeight: { barel: 102, viesa: 98 },
    backgroundUnderlapSourcePixels: underlap,
    cameraScrollFactors: { background: 1, floor: 1 },
    scenes: results.map(scene => scene.info),
  };
  fs.writeFileSync(path.join(outputRoot, 'layout.json'), JSON.stringify(catalog, null, 2) + '\n');
  console.log(`${results.length} scenes, ${results.length * 2} PNG layers, pixel-exact reconstruction verified.`);
}

main().catch(error => { console.error(error); process.exitCode = 1; });

// Export the visible non-floor pixels of the corrected prologue as named layers.
const assert = require('node:assert/strict');
const { fs, path, root, dependency } = require('../godot/tools/extract/common.cjs');
const sharp = dependency('sharp');
const JSZip = dependency('jszip');

const output = path.join(root, 'output/prologue-maps-v3-forest-layers');
const annotations = path.join(__dirname, 'prologue-layer-masks');
const layout = JSON.parse(fs.readFileSync(path.join(output, 'layout.json'), 'utf8'));
const fallback = { id: 'sky-and-haze', label: '하늘과 원경 안개' };
const verge = { id: 'pathside-verge', label: '길 바깥 가장자리의 잔여 배경' };
const pixel = 4;

const xml = value => String(value).replace(/[<>&"']/g, char => ({
  '<': '&lt;', '>': '&gt;', '&': '&amp;', '"': '&quot;', "'": '&apos;',
}[char]));

function rawImage(data, width, height) {
  return sharp(data, { raw: { width, height, channels: pixel } });
}

async function readLayer(file) {
  return sharp(path.join(output, file)).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
}

async function polygonMask(shapes, width, height, mode = 'solid') {
  const polygons = shapes.map(shape => {
    assert(shape.length >= 3 && shape.every(point => point.length === 2 && point.every(Number.isFinite)));
    if (mode === 'moon') {
      const xs = [...new Set(shape.map(point => point[0]))];
      const ys = [...new Set(shape.map(point => point[1]))];
      if (shape.length === 4 && xs.length === 2 && ys.length === 2) {
        const centerX = (xs[0] + xs[1]) / 2;
        const centerY = (ys[0] + ys[1]) / 2;
        return `<ellipse cx="${centerX}" cy="${centerY}" rx="${Math.abs(xs[1] - xs[0]) / 2}" ry="${Math.abs(ys[1] - ys[0]) / 2}"/>`;
      }
    }
    return '<polygon points="' + shape.map(point => point.join(',')).join(' ') + '"/>';
  }).join('');
  const image = Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="${height}">
    <g fill="white" transform="scale(2)">${polygons}</g></svg>`);
  return sharp(image).extractChannel(3).raw().toBuffer();
}

function matchesColor(mode, source, offset) {
  const r = source[offset];
  const g = source[offset + 1];
  const b = source[offset + 2];
  if (mode === 'moon') return r >= 39 && r >= g * 1.34 && r - b >= 14;
  if (mode === 'flame') return r >= 128 && g >= 28 && r - b >= 49 && r > g * 1.15 && g > b * 1.13;
  return r >= 155 && g >= 36 && r - b >= 70 && r > g * 1.2 && g > b * 1.2;
}

// Keep sparks isolated from flames and large areas of firelit scenery.
function keepSmallComponents(mask, width, height) {
  const result = new Uint8Array(mask.length);
  const queue = new Int32Array(mask.length);
  for (let start = 0; start < mask.length; start++) {
    if (!mask[start]) continue;
    let end = 1;
    let left = width;
    let right = 0;
    let top = height;
    let bottom = 0;
    queue[0] = start;
    mask[start] = 0;
    for (let cursor = 0; cursor < end; cursor++) {
      const index = queue[cursor];
      const x = index % width;
      const y = Math.floor(index / width);
      left = Math.min(left, x);
      right = Math.max(right, x);
      top = Math.min(top, y);
      bottom = Math.max(bottom, y);
      for (let yy = Math.max(0, y - 1); yy <= Math.min(height - 1, y + 1); yy++) {
        for (let xx = Math.max(0, x - 1); xx <= Math.min(width - 1, x + 1); xx++) {
          const next = yy * width + xx;
          if (!mask[next]) continue;
          queue[end++] = next;
          mask[next] = 0;
        }
      }
    }
    if (end >= 2 && end <= 54 && right - left <= 14 && bottom - top <= 14) {
      for (let cursor = 0; cursor < end; cursor++) result[queue[cursor]] = 255;
    }
  }
  return result;
}

async function claimPixels(owners, layer, index, source, width, height) {
  const mode = layer.mode ?? 'solid';
  assert(['solid', 'smoke', 'moon', 'flame', 'ember'].includes(mode), layer.id);
  let mask = await polygonMask(layer.shapes, width, height, mode);
  if (layer.holes?.length) {
    const holes = await polygonMask(layer.holes, width, height);
    for (let i = 0; i < mask.length; i++) if (holes[i] >= 128) mask[i] = 0;
  }
  if (mode !== 'solid' && mode !== 'smoke') {
    for (let i = 0; i < mask.length; i++) {
      mask[i] = mask[i] >= 128 && matchesColor(mode, source, i * pixel) ? 255 : 0;
    }
  }
  if (mode === 'ember') mask = keepSmallComponents(mask, width, height);
  for (let i = 0; i < mask.length; i++) {
    if (owners[i] >= 0 && mask[i] >= 128) owners[i] = index;
  }
}

function layerBounds(owners, count, width, height) {
  const bounds = Array.from({ length: count }, () => ({ left: width, top: height, right: -1, bottom: -1, pixels: 0 }));
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      const index = owners[y * width + x];
      if (index < 0) continue;
      const layer = bounds[index];
      layer.left = Math.min(layer.left, x);
      layer.top = Math.min(layer.top, y);
      layer.right = Math.max(layer.right, x);
      layer.bottom = Math.max(layer.bottom, y);
      layer.pixels++;
    }
  }
  return bounds;
}

async function encodeLayer(definition, bounds, index, owners, source, width) {
  const { left, top, right, bottom, pixels } = bounds;
  const w = right - left + 1;
  const h = bottom - top + 1;
  const layer = Buffer.alloc(w * h * pixel);
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const sourcePixel = (top + y) * width + left + x;
      if (owners[sourcePixel] !== index) continue;
      source.copy(layer, (y * w + x) * pixel, sourcePixel * pixel, (sourcePixel + 1) * pixel);
    }
  }
  return {
    id: definition.id, label: definition.label, left, top, width: w, height: h, pixels,
    image: await rawImage(layer, w, h).png().toBuffer(),
  };
}

function composite(width, height, layers) {
  return sharp({ create: { width, height, channels: pixel, background: 'transparent' } })
    .composite(layers.map(({ image: input, left, top }) => ({ input, left, top })));
}

async function openRaster(scene, layers, merged) {
  const [width, height] = scene.canvas;
  const zip = new JSZip();
  zip.file('mimetype', 'image/openraster', { compression: 'STORE' });
  const entries = layers.map(layer => `    <layer name="${xml(layer.label)}" src="data/${layer.id}.png" x="${layer.left}" y="${layer.top}" opacity="1.0" visibility="visible" composite-op="svg:src-over"/>`);
  zip.file('stack.xml', `<?xml version="1.0" encoding="UTF-8"?>
<image version="0.0.3" name="${xml(scene.id)}" w="${width}" h="${height}">
  <stack>
${entries.reverse().join('\n')}
  </stack>
</image>
`);
  for (const layer of layers) zip.file(`data/${layer.id}.png`, layer.image);
  zip.file('mergedimage.png', merged);
  zip.file('Thumbnails/thumbnail.png', await sharp(merged).resize(256, 256, { fit: 'inside' }).png().toBuffer());
  return zip.generateAsync({ type: 'nodebuffer', compression: 'STORE' });
}

async function exportScene(scene, write) {
  const group = scene.id.slice(0, 2);
  const definition = JSON.parse(fs.readFileSync(path.join(annotations, group + '.json'), 'utf8'));
  assert.equal(definition.scene, scene.id);
  const layers = [fallback, verge, ...definition.layers];
  const ids = layers.map(layer => layer.id);
  assert(ids.every(id => /^[a-z][a-z0-9-]*$/.test(id) && id !== 'floor'));
  assert.equal(new Set(ids).size, ids.length, scene.id + ' repeats a layer name');
  const [background, floor] = await Promise.all([readLayer(scene.background.file), readLayer(scene.floor.file)]);
  const { width, height } = background.info;
  const canvasHeight = scene.canvas[1];
  const [floorX, floorY] = scene.floor.offset;
  assert.deepEqual(scene.background.offset, [0, 0]);
  assert.equal(width, scene.canvas[0]);
  assert.equal(floorX, 0);
  assert.equal(floor.info.width, width);
  const seam = new Uint16Array(width);
  for (let x = 0; x < width; x++) {
    let localY = 0;
    while (localY < floor.info.height && !floor.data[(localY * width + x) * pixel + 3]) localY++;
    assert(localY < floor.info.height, scene.id + ' is missing a floor column');
    seam[x] = floorY + localY;
  }
  const owners = new Int16Array(width * height).fill(-1);
  let visible = 0;
  for (let i = 0; i < owners.length; i++) {
    const backgroundAlpha = background.data[i * pixel + 3];
    const floorAlpha = (floor.data[(i - floorY * width) * pixel + 3] ?? 0);
    assert((backgroundAlpha === 0 || backgroundAlpha === 255) && (floorAlpha === 0 || floorAlpha === 255));
    if (backgroundAlpha && !floorAlpha) {
      owners[i] = Math.floor(i / width) >= seam[i % width] - 24 ? 1 : 0;
      visible++;
    }
  }
  for (let i = 2; i < layers.length; i++) {
    await claimPixels(owners, layers[i], i, background.data, width, height);
  }
  const bounds = layerBounds(owners, layers.length, width, height);
  assert.equal(bounds.reduce((sum, bound) => sum + bound.pixels, 0), visible);
  const images = [];
  for (let i = 0; i < layers.length; i++) {
    if (!bounds[i].pixels) {
      console.log(`${scene.id}: ${layers[i].id} has no visible pixels`);
      continue;
    }
    images.push(await encodeLayer(layers[i], bounds[i], i, owners, background.data, width));
  }

  const floorLayer = {
    id: 'floor', label: '바닥', left: floorX, top: floorY,
    image: fs.readFileSync(path.join(output, scene.floor.file)),
  };
  const expected = await composite(width, canvasHeight, [
    { image: fs.readFileSync(path.join(output, scene.background.file)), left: 0, top: 0 }, floorLayer,
  ]).raw().toBuffer();
  const merged = await composite(width, canvasHeight, [...images, floorLayer]).raw().toBuffer();
  assert(merged.equals(expected), scene.id + ' does not match the original composite');

  const folder = path.join(output, scene.id, 'elements');
  if (write) fs.mkdirSync(folder, { recursive: true });
  const files = [];
  for (const layer of images) {
    const name = layer.id + '.png';
    if (write) fs.writeFileSync(path.join(folder, name), layer.image);
    files.push({
      id: layer.id, label: layer.label, file: `${scene.id}/elements/${name}`,
      offset: [layer.left, layer.top], size: [layer.width, layer.height], visiblePixels: layer.pixels,
    });
  }
  const full = await rawImage(merged, width, canvasHeight).png().toBuffer();
  const document = `${scene.id}/layers.ora`;
  if (write) fs.writeFileSync(path.join(output, document), await openRaster(scene, [...images, floorLayer], full));

  const colors = Buffer.alloc(width * canvasHeight * pixel);
  for (let i = 0; i < colors.length / pixel; i++) {
    const owner = i < owners.length ? owners[i] : -1;
    const offset = i * pixel;
    const color = owner < 0 ? [68, 68, 73] : owner === 0 ? [122, 135, 162]
      : [82 + (owner * 137) % 165, 85 + (owner * 71) % 155, 77 + (owner * 107) % 170];
    for (let channel = 0; channel < 3; channel++) {
      colors[offset + channel] = Math.round(merged[offset + channel] * 0.32 + color[channel] * 0.68);
    }
    colors[offset + 3] = 255;
  }
  return {
    entry: { id: scene.id, canvas: scene.canvas, worldOrigin: scene.worldOrigin, document, layers: files, floor: scene.floor },
    originalPreview: await sharp(full).resize(650).png().toBuffer(),
    maskPreview: await rawImage(colors, width, canvasHeight).resize(650).png().toBuffer(),
  };
}

async function overview(results) {
  const cols = 2;
  const rowHeight = 243;
  const images = [];
  for (const [i, result] of results.entries()) {
    const top = i * rowHeight;
    const title = Buffer.from(`<svg width="1300" height="19" xmlns="http://www.w3.org/2000/svg">
      <text x="5" y="14" font-family="sans-serif" font-size="13" fill="#ded2c5">${xml(result.entry.id)} — ${result.entry.layers.length} layers</text>
      <text x="665" y="14" font-family="sans-serif" font-size="13" fill="#ded2c5">Layer mask preview</text>
    </svg>`);
    images.push({ input: title, left: 0, top: top + 2 });
    images.push({ input: result.originalPreview, left: 0, top: top + 21 });
    images.push({ input: result.maskPreview, left: 660, top: top + 21 });
  }
  await sharp({ create: { width: cols * 650 + 10, height: results.length * rowHeight, channels: 3, background: '#191518' } })
    .composite(images).jpeg({ quality: 91 }).toFile(path.join(output, 'element-overview.jpg'));
}

async function main() {
  const filter = process.argv.slice(2);
  const selected = new Set(filter.length
    ? layout.scenes.filter(scene => filter.includes(scene.id.slice(0, 2))).map(scene => scene.id)
    : layout.scenes.map(scene => scene.id));
  assert(selected.size > 0, 'No matching scene numbers');
  const results = [];
  for (const scene of layout.scenes) {
    const write = selected.has(scene.id);
    const result = await exportScene(scene, write);
    results.push(result);
    if (write) console.log(`${scene.id}: ${result.entry.layers.length} element layers; pixel-exact composite`);
  }
  const layerLayout = { formatVersion: 1, worldPixelsPerSourcePixel: layout.worldPixelsPerSourcePixel, scenes: results.map(result => result.entry) };
  fs.writeFileSync(path.join(output, 'element-layout.json'), JSON.stringify(layerLayout, null, 2) + '\n');
  await overview(results);
}

main().catch(error => { console.error(error); process.exitCode = 1; });

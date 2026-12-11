// 바렐 Rika 2차 시트(회전 베기·견제 찌르기·대시 찌르기·흑월참 시동/3연 베기/마무리)를 Godot 로 옮긴다.
// 웹과 같은 출처: src/animation/barel-rika-data.js(아틀라스·장) + src/animation/barel-rika.js(타임라인).
// tools/build-barel-rika.py · tools/feather-cut-edges.py 로 아틀라스를 다시 만든 뒤 실행한다.
//
//   node tools/export-godot-rika.cjs
//
// 결과: godot/phase14/movesets/rika/<clip>.png (아틀라스 그대로 복사) + frames.json
//   frames.json = { clips: { id: { page, scale, frames: [[x, y, w, h, ax, ay], ...] } }, timelines: { id: [[장, 끝 ms], ...] } }
//   tickTimelines: { dashThrust: [[장, 끝 틱], ...] }  (Godot 은 이쪽을 p.t 와 비교)
//   scale = 아틀라스 1px 당 월드 px = renderScale × 0.72 (웹 paintBarel 의 BAREL_PLAYER_SCALE)
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const root = path.resolve(__dirname, '..');
const out = path.join(root, 'godot/phase14/movesets/rika');
const CLIPS = ['whirl', 'thrust', 'dashThrust', 'special1', 'special2', 'special3'];
const BAREL_PLAYER_SCALE = 0.72;

const context = vm.createContext({ Image: class { constructor() { this.complete = true; this.naturalWidth = 1; } } });
for (const file of ['src/animation/barel-rika-data.js', 'src/animation/barel-rika.js'])
  vm.runInContext(fs.readFileSync(path.join(root, file), 'utf8'), context, { filename: file });
const data = context.BAREL_RIKA_DATA, T = context.BarelRika.TIMELINES;

fs.mkdirSync(out, { recursive: true });
const clips = {}, timelines = {};
for (const id of CLIPS) {
  const clip = data[id];
  const page = path.join(out, id + '.png');
  fs.copyFileSync(path.join(root, clip.path), page);
  clips[id] = {
    page: 'res://phase14/movesets/rika/' + id + '.png',
    scale: clip.renderScale * BAREL_PLAYER_SCALE,
    frames: clip.frames.map(f => [...f.atlas, ...f.anchor]),
  };
  timelines[id] = T.skill[id] || T[id];
  if (!timelines[id]) throw Error('No timeline for ' + id);
}
// 대시 찌르기 타임라인은 틱으로 적힌 것을 ms 로 바꾼 값(틱*1000/60)이라, 경계 비교가 부동소수 한 비트에 달려 있다.
// Godot 에는 정수 틱으로 넘겨 p.t 와 바로 비교하게 한다 (웹 actor.t*1000/60 < 틱*1000/60 ⇔ actor.t < 틱).
const tickTimelines = { dashThrust: timelines.dashThrust.map(([i, end]) => {
  const tick = Math.round(end * 60 / 1000);
  if (tick * 1000 / 60 !== end) throw Error('dashThrust timeline is not on tick boundaries');
  return [i, tick];
}) };
fs.writeFileSync(path.join(out, 'frames.json'), JSON.stringify({ clips, timelines, tickTimelines }) + '\n');
console.log('Godot Rika clips: ' + CLIPS.map(id => `${id} ${clips[id].frames.length}f`).join(', '));

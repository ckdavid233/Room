import * as THREE from 'three';

// Coordinates are cells. A slash reflects (dx,dy) to (-dy,-dx).
// Each room is a hand-authored optical circuit with an acyclic solution.
const circuits = [
  {
    title: '折返', start: [0, 3, 1, 0], receiver: [6, 1],
    mirrors: [[2, 3, 1], [2, 1, 1]], blocks: [[5, 3], [4, 2], [2, 0]],
  },
  {
    title: '回廊', start: [1, 0, 0, 1], receiver: [2, 4],
    mirrors: [[1, 1, 0], [4, 1, 0], [4, 3, 1], [2, 3, 1]],
    blocks: [[5, 1], [4, 4], [1, 3], [3, 2]],
  },
  {
    title: '交汇', start: [6, 3, -1, 0], receiver: [0, 2],
    mirrors: [[4, 3, 0], [4, 1, 0], [1, 1, 1], [1, 3, 0], [3, 3, 1], [3, 2, 0]],
    blocks: [[4, 0], [0, 1], [2, 4]],
  },
];

const COLS = 7, ROWS = 5;
const ORIGIN_X = 57, ORIGIN_Y = 145, CELL = 75;
const STORAGE_KEY = 'room.lumen.save.v1';
const mint = '#a9eed7', cream = '#e5eee2', muted = '#96b0b6';
const fontSans = '"Segoe UI","Microsoft YaHei",sans-serif';
const fontMono = 'Consolas,"SFMono-Regular",monospace';
const canvasWidth = 1024, canvasHeight = 576;

function traceCircuit(level, orientations) {
  let [x, y, dx, dy] = level.start;
  const points = [[x - dx * .37, y - dy * .37], [x, y]];
  const visited = new Set();
  while (true) {
    const key = [x, y, dx, dy].join(',');
    if (visited.has(key)) break;
    visited.add(key);
    if (x === level.receiver[0] && y === level.receiver[1]) return { points, solved: true };
    const mirror = level.mirrors.findIndex(([mx, my]) => mx === x && my === y);
    if (mirror >= 0) [dx, dy] = orientations[mirror] ? [dy, dx] : [-dy, -dx];
    const nx = x + dx, ny = y + dy;
    if (nx < 0 || nx >= COLS || ny < 0 || ny >= ROWS ||
        level.blocks.some(([bx, by]) => bx === nx && by === ny)) {
      points.push([x + dx * .43, y + dy * .43]);
      break;
    }
    x = nx;
    y = ny;
    points.push([x, y]);
  }
  return { points, solved: false };
}

function readProgress() {
  try {
    const data = JSON.parse(localStorage.getItem(STORAGE_KEY) || 'null');
    if (data && Number.isInteger(data.level) && circuits[data.level] &&
        Array.isArray(data.orientations) && data.orientations.length === circuits[data.level].mirrors.length &&
        data.orientations.every(v => v === 0 || v === 1) &&
        Number.isInteger(data.moves) && data.moves >= 0 &&
        Array.isArray(data.best) && data.best.length === circuits.length &&
        data.best.every(v => v === null || (Number.isInteger(v) && v > 0))) return data;
  } catch { /* Storage can be disabled. The terminal still works for this session. */ }
  return { level: 0, orientations: circuits[0].mirrors.map(m => m[2]), moves: 0, best: [null, null, null] };
}

function label(ctx, value, x, y, size, color = cream, family = fontSans, weight = 400) {
  ctx.fillStyle = color;
  ctx.font = weight + ' ' + size + 'px ' + family;
  ctx.fillText(String(value), x, y);
}

function round(ctx, x, y, w, h, r, color) {
  ctx.beginPath();
  ctx.roundRect(x, y, w, h, r);
  ctx.fillStyle = color;
  ctx.fill();
}

function line(ctx, ax, ay, bx, by, width, color) {
  ctx.beginPath(); ctx.moveTo(ax, ay); ctx.lineTo(bx, by);
  ctx.lineWidth = width; ctx.strokeStyle = color; ctx.stroke();
}

function circle(ctx, x, y, r, color) {
  ctx.beginPath(); ctx.arc(x, y, r, 0, Math.PI * 2);
  ctx.fillStyle = color; ctx.fill();
}

// An offline, high-contrast lithographic landscape for the workstation.
function makeWallpaper() {
  const image = document.createElement('canvas');
  image.width = canvasWidth; image.height = canvasHeight;
  const c = image.getContext('2d');
  const sky = c.createLinearGradient(0, 0, 0, canvasHeight);
  sky.addColorStop(0, '#101f35'); sky.addColorStop(.56, '#204654'); sky.addColorStop(1, '#1b4548');
  c.fillStyle = sky; c.fillRect(0, 0, canvasWidth, canvasHeight);
  const sun = c.createLinearGradient(0, 74, 0, 344);
  sun.addColorStop(0, '#eee5bd'); sun.addColorStop(.65, '#b4d7c1'); sun.addColorStop(1, '#72b7af');
  circle(c, 728, 217, 129, sun);
  for (let i = 0; i < 80; i++) {
    const x = ((i * 359 + 9) % 1009) + 8;
    const y = (i * 137 + 17) % 310;
    if (Math.hypot(x - 728, y - 217) > 136) circle(c, x, y, i % 4 === 0 ? .95 : .53, '#a4b9be');
  }
  for (let layer = 0; layer < 5; layer++) {
    const altitude = x => 232 + layer * 58 +
      Math.sin(x * .0054 + layer * .91) * 54 +
      Math.cos(x * .0108 - layer * .62) * 24 +
      Math.sin(x * .021 + layer * 2.4) * 6;
    c.beginPath(); c.moveTo(-3, canvasHeight);
    for (let x = -3; x <= 1028; x += 3) c.lineTo(x, altitude(x));
    c.lineTo(1028, canvasHeight); c.closePath();
    c.fillStyle = ['#568881', '#35716e', '#285a5b', '#1b454b', '#162e3d'][layer]; c.fill();
    for (let i = 0; i < 11; i++) {
      c.beginPath();
      for (let x = -2; x <= 1028; x += 4) {
        const y = altitude(x + i * 2.5) + 3 + i * 5 + i * Math.sin(x * .003 + layer) * .85;
        if (x === -2) c.moveTo(x, y); else c.lineTo(x, y);
      }
      c.strokeStyle = 'rgba(202,234,206,' + (.28 - .013 * i) + ')';
      c.lineWidth = .9; c.stroke();
    }
  }
  return image;
}

export function createTerminal() {
  const canvas = document.createElement('canvas');
  canvas.width = canvasWidth; canvas.height = canvasHeight;
  const ctx = canvas.getContext('2d', { alpha: false });
  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  texture.anisotropy = 4;
  const wallpaper = makeWallpaper();
  const save = readProgress();
  let active = false, page = 'desktop', dirty = true, phase = 0, accumulator = 0;
  let minute = '', focus = [0, 0];
  let beam = traceCircuit(circuits[save.level], save.orientations);

  function persist() {
    try { localStorage.setItem(STORAGE_KEY, JSON.stringify(save)); } catch { /* Session-only mode. */ }
  }

  function focusFirstMirror() { focus = circuits[save.level].mirrors[0].slice(0, 2); }
  function mark() { dirty = true; }
  function start(level) {
    save.level = level;
    save.orientations = circuits[level].mirrors.map(m => m[2]);
    save.moves = 0;
    focusFirstMirror();
    beam = traceCircuit(circuits[level], save.orientations);
    page = 'puzzle';
    persist(); mark();
  }

  function desktop() { page = 'desktop'; mark(); }
  function launch() { page = 'puzzle'; focusFirstMirror(); mark(); }
  function advance() {
    if (save.level === circuits.length - 1) { page = 'album'; mark(); }
    else start(save.level + 1);
  }
  function flip(x, y) {
    if (beam.solved) return;
    focus = [x, y];
    const idx = circuits[save.level].mirrors.findIndex(([mx, my]) => mx === x && my === y);
    if (idx >= 0) {
      save.orientations[idx] ^= 1;
      save.moves++;
      beam = traceCircuit(circuits[save.level], save.orientations);
      if (beam.solved) save.best[save.level] = Math.min(save.best[save.level] ?? Infinity, save.moves);
      persist();
    }
    mark();
  }

  function drawBar() {
    ctx.fillStyle = 'rgba(11,25,39,.91)'; ctx.fillRect(0, 0, canvasWidth, 41);
    circle(ctx, 27, 21, 5, mint);
    label(ctx, '栖间  /  DESK', 45, 27, 17, cream, fontSans, 600);
    label(ctx, page === 'desktop' ? '工作台' : '余光', 194, 27, 16, muted);
    label(ctx, minute, 941, 27, 18, cream, fontMono);
  }

  function drawDesktop() {
    ctx.drawImage(wallpaper, 0, 0);
    const shade = ctx.createLinearGradient(0, 0, 560, 0);
    shade.addColorStop(0, 'rgba(5,22,35,.64)'); shade.addColorStop(1, 'rgba(5,22,35,0)');
    ctx.fillStyle = shade; ctx.fillRect(0, 41, 600, 535);
    label(ctx, '余 光', 59, 223, 79, cream, '"STSong","SimSun",serif', 500);
    label(ctx, 'L U M E N', 65, 258, 24, mint, fontMono);
    label(ctx, '旋转镜面，让一束光穿过房间。', 64, 305, 21);
    round(ctx, 64, 335, 207, 49, 5, '#c9e5d2');
    label(ctx, save.moves || save.level ? '继续光路' : '打开光路', 86, 367, 20, '#163c40', fontSans, 650);
    label(ctx, 'ENTER', 204, 365, 14, '#38615e', fontMono);
    label(ctx, '反射镜手记', 64, 535, 17, cream);
    label(ctx, save.best.filter(Boolean).length + ' / 3', 177, 535, 17, mint, fontMono);
    drawBar();
  }

  function cellCenter(x, y) { return [ORIGIN_X + (x + .5) * CELL, ORIGIN_Y + (y + .5) * CELL]; }
  function drawPuzzle() {
    const level = circuits[save.level];
    ctx.fillStyle = '#112532'; ctx.fillRect(0, 0, canvasWidth, canvasHeight);
    drawBar();
    label(ctx, '余光', 54, 104, 43, cream, '"STSong","SimSun",serif', 600);
    label(ctx, 'L U M E N', 162, 100, 18, mint, fontMono);
    label(ctx, '光路 ' + String(save.level + 1).padStart(2, '0') + '   /   ' + level.title, 355, 101, 22);
    const boardW = COLS * CELL, boardH = ROWS * CELL;
    round(ctx, ORIGIN_X, ORIGIN_Y, boardW, boardH, 7, '#17313e');
    for (let y = 0; y < ROWS; y++) for (let x = 0; x < COLS; x++) {
      const [sx, sy] = cellCenter(x, y);
      circle(ctx, sx, sy, 1.7, '#65858a');
      if (x && y) {
        const gx = sx - CELL / 2, gy = sy - CELL / 2;
        line(ctx, gx - 2, gy, gx + 2, gy, 1, '#3c5962');
        line(ctx, gx, gy - 2, gx, gy + 2, 1, '#3c5962');
      }
    }
    for (const [x, y] of level.blocks) {
      const [sx, sy] = cellCenter(x, y);
      round(ctx, sx - 22, sy - 22, 44, 44, 4, '#304652');
      for (let i = -12; i <= 15; i += 8) line(ctx, sx + i - 3, sy + 11, sx + i + 3, sy - 11, 1, '#50616a');
    }
    const pixels = beam.points.map(([x, y]) => cellCenter(x, y));
    ctx.save(); ctx.beginPath(); pixels.forEach(([x, y], i) => i ? ctx.lineTo(x, y) : ctx.moveTo(x, y));
    ctx.strokeStyle = '#63ebc3'; ctx.lineWidth = 3.3; ctx.shadowColor = '#53e7bc'; ctx.shadowBlur = 12; ctx.stroke();
    ctx.restore();
    const segment = Math.floor(phase * 1.8) % (pixels.length - 1), mix = phase * 1.8 % 1;
    const a = pixels[segment], b = pixels[segment + 1];
    circle(ctx, a[0] + (b[0] - a[0]) * mix, a[1] + (b[1] - a[1]) * mix, 4, '#effbd3');
    for (const [index, [x, y]] of level.mirrors.entries()) {
      const [sx, sy] = cellCenter(x, y), inclination = save.orientations[index] ? 1 : -1;
      circle(ctx, sx, sy, 14, '#314e59');
      ctx.lineCap = 'round';
      line(ctx, sx - 17, sy - inclination * 17, sx + 17, sy + inclination * 17, 6, '#d4e5cf');
      ctx.lineCap = 'butt';
    }
    const [sourceX, sourceY] = cellCenter(level.start[0], level.start[1]);
    circle(ctx, sourceX, sourceY, 10, '#112f36'); circle(ctx, sourceX, sourceY, 6, '#9ef2cd');
    const [targetX, targetY] = cellCenter(...level.receiver);
    ctx.strokeStyle = beam.solved ? mint : '#e5ad70'; ctx.lineWidth = 3;
    ctx.beginPath(); ctx.arc(targetX, targetY, 14, 0, Math.PI * 2); ctx.stroke();
    circle(ctx, targetX, targetY, 4, beam.solved ? mint : '#e5ad70');
    const [fx, fy] = cellCenter(...focus);
    ctx.strokeStyle = '#88b8b6'; ctx.lineWidth = 1.7;
    ctx.strokeRect(fx - 29, fy - 29, 58, 58);
    line(ctx, 621, 146, 621, 520, 1, '#40616b');
    label(ctx, beam.solved ? '光路接通' : '引光入环', 663, 197, 32, beam.solved ? mint : cream);
    label(ctx, '旋转白色镜面，将光束', 664, 249, 20, muted);
    label(ctx, '引入圆环形接收器。', 664, 279, 20, muted);
    label(ctx, '已旋转', 664, 338, 18, muted);
    label(ctx, String(save.moves).padStart(2, '0'), 749, 340, 29, cream, fontMono);
    if (beam.solved) {
      round(ctx, 665, 379, 260, 53, 5, '#c9e5d2');
      label(ctx, save.level === 2 ? '查看手记' : '进入下一道光路', 687, 413, 20, '#163c40', fontSans, 600);
    } else {
      label(ctx, '方向键  /  WASD   选格', 664, 398, 18, cream);
      label(ctx, '空格  /  点按镜面   旋转', 664, 430, 18, cream);
      label(ctx, 'R   重新布置', 664, 463, 18, muted);
    }
    label(ctx, '返回桌面  ⌫', 665, 514, 18, mint);
  }

  function drawAlbum() {
    ctx.drawImage(wallpaper, 0, 0);
    round(ctx, 58, 88, 517, 428, 9, 'rgba(12,32,44,.94)');
    label(ctx, '反射镜手记', 96, 159, 43, cream, '"STSong","SimSun",serif');
    label(ctx, '三道光路已经接通。', 99, 201, 21, mint);
    circuits.forEach((c, i) => {
      const y = 264 + i * 50;
      label(ctx, '0' + (i + 1) + '   ' + c.title, 100, y, 22);
      label(ctx, '最少  ' + save.best[i] + '  次旋转', 320, y, 19, muted);
    });
    round(ctx, 98, 415, 180, 49, 5, '#c9e5d2');
    label(ctx, '重游光路', 144, 447, 20, '#163c40', fontSans, 600);
    label(ctx, '返回桌面  ⌫', 332, 448, 18, mint);
    drawBar();
  }

  function redraw() {
    if (page === 'desktop') drawDesktop();
    else if (page === 'puzzle') drawPuzzle();
    else drawAlbum();
    dirty = false;
    texture.needsUpdate = true;
  }

  function tick(dt) {
    phase = (phase + dt) % 600;
    accumulator += dt;
    if (dirty || accumulator >= (page === 'puzzle' && active ? .085 : 1)) {
      const current = new Date();
      const time = String(current.getHours()).padStart(2, '0') + ':' + String(current.getMinutes()).padStart(2, '0');
      if (time !== minute) { minute = time; mark(); }
      if (dirty || (active && page === 'puzzle')) redraw();
      accumulator = 0;
    }
  }

  const movement = { ArrowUp:[0,-1], KeyW:[0,-1], ArrowDown:[0,1], KeyS:[0,1],
    ArrowLeft:[-1,0], KeyA:[-1,0], ArrowRight:[1,0], KeyD:[1,0] };
  function key(code, down = true) {
    if (!active || !down) return false;
    const confirm = code === 'Space' || code === 'Enter' || code === 'NumpadEnter';
    if (code === 'Backspace') { desktop(); return true; }
    if (page === 'desktop' && confirm) launch();
    else if (page === 'album' && confirm) start(0);
    else if (page === 'puzzle') {
      if (confirm && beam.solved) advance();
      else if (confirm) flip(...focus);
      else if (code === 'KeyR') start(save.level);
      else if (movement[code]) {
        const [dx, dy] = movement[code];
        focus = [THREE.MathUtils.clamp(focus[0] + dx, 0, COLS - 1), THREE.MathUtils.clamp(focus[1] + dy, 0, ROWS - 1)];
        mark();
      } else return false;
    } else return false;
    return true;
  }

  function pointer(u, v) {
    if (!active || !Number.isFinite(u) || !Number.isFinite(v)) return;
    const x = u * canvasWidth, y = (1 - v) * canvasHeight;
    const hit = (left, top, w, h) => x >= left && y >= top && x <= left + w && y <= top + h;
    if (page === 'desktop') { if (hit(51, 317, 250, 87)) launch(); }
    else if (page === 'album') {
      if (hit(90, 403, 204, 74)) start(0);
      else if (hit(307, 402, 184, 72)) desktop();
    } else if (hit(647, 475, 250, 60)) desktop();
    else if (beam.solved && hit(647, 365, 307, 94)) advance();
    else if (hit(ORIGIN_X, ORIGIN_Y, CELL * COLS - 1, CELL * ROWS - 1)) {
      flip(Math.floor((x - ORIGIN_X) / CELL), Math.floor((y - ORIGIN_Y) / CELL));
    }
  }
  tick(0);
  return { texture, key, pointer, tick,
    enter() { active = true; desktop(); },
    exit() { active = false; desktop(); },
    get playing() { return active && page === 'puzzle'; },
  };
}

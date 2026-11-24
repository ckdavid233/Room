import * as THREE from 'three';
import { HDRLoader } from 'three/addons/loaders/HDRLoader.js';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

const asset = (name) => `${import.meta.env.BASE_URL}textures/${name}`;
const TAU = Math.PI * 2;
const mat = (color, options = {}) => new THREE.MeshStandardMaterial({ color, roughness: .78, ...options });
const vec = (x, y, z) => new THREE.Vector3(x, y, z);

function seeded(seed) {
  return () => {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
    return seed / 4294967296;
  };
}

function printedTexture(width, height, draw) {
  const canvas = document.createElement('canvas');
  canvas.width = width;
  canvas.height = height;
  const context = canvas.getContext('2d');
  draw(context, width, height);
  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  texture.anisotropy = 8;
  return texture;
}

function paperGrain(ctx, width, height, count) {
  const random = seeded(652);
  for (let i = 0; i < count; i++) {
    ctx.fillStyle = i % 2 ? 'rgba(29,22,15,.09)' : 'rgba(255,250,235,.2)';
    ctx.fillRect(random() * width, random() * height, .4 + random() * 1.8, 1 + random());
  }
}

// An original screen print. Keeping the lettering on the print itself makes
// its scale and placement respond to the same lighting as the surrounding room.
function coastPrint() {
  return printedTexture(1280, 1024, (c, w, h) => {
    c.fillStyle = '#eee7d8'; c.fillRect(0, 0, w, h);
    c.fillStyle = '#203739'; c.font = '24px Georgia';
    c.fillText('Études de la côte', 84, 92);
    c.textAlign = 'right'; c.font = '18px Arial';
    c.fillText('ATELIER DE L’ESTUAIRE', w - 83, 90); c.textAlign = 'left';
    c.fillRect(84, 114, w - 168, 2);
    c.save();
    c.beginPath(); c.rect(84, 150, w - 168, 632); c.clip();
    c.fillStyle = '#d8d9c7'; c.fillRect(84, 150, w - 168, 632);
    c.fillStyle = '#bc5239';
    c.beginPath(); c.arc(835, 358, 140, 0, TAU); c.fill();
    c.fillStyle = '#203c48';
    c.beginPath(); c.moveTo(60, 465);
    c.bezierCurveTo(290, 305, 460, 390, 600, 496);
    c.bezierCurveTo(782, 651, 923, 677, 1240, 500);
    c.lineTo(1240, 840); c.lineTo(60, 840); c.closePath(); c.fill();
    c.lineWidth = 8; c.strokeStyle = '#d4d5bf';
    for (let i = 0; i < 8; i++) {
      const y = 521 + i * 37;
      c.beginPath(); c.moveTo(55, y);
      c.bezierCurveTo(375, y - 239, 492, y - 36, 662, y + 64);
      c.bezierCurveTo(840, y + 183, 980, y + 125, 1240, y - 11); c.stroke();
    }
    c.restore();
    c.fillStyle = '#23383a'; c.font = '100px Georgia';
    c.fillText('Les marées', 77, 900);
    c.font = '19px Arial'; c.fillText('SÉRIGRAPHIE SUR PAPIER  /  LUMIÈRE ET MOUVEMENT', 86, 953);
    c.textAlign = 'right'; c.font = 'italic 29px Georgia'; c.fillText('R. Marin', w - 86, 939);
    paperGrain(c, w, h, 80000);
  });
}

function weaveTexture() {
  return printedTexture(768, 1024, (c, w, h) => {
    c.fillStyle = '#bca487'; c.fillRect(0, 0, w, h);
    c.fillStyle = '#b49a7b'; c.fillRect(19, 20, w - 38, h - 40);
    c.fillStyle = '#c7b294'; c.fillRect(24, 26, w - 48, h - 52);
    c.fillStyle = '#6f5f4e';
    for (const x of [38, 44, w - 41, w - 47]) c.fillRect(x, 39, 2, h - 78);
    for (const y of [40, 47, 60, h - 43, h - 49, h - 62]) c.fillRect(40, y, w - 80, 2);
    for (let i = 0; i < 4; i++) {
      c.strokeStyle = i % 2 ? '#b7a182' : '#d0ba9b'; c.lineWidth = 1.4;
      for (let x = 0; x <= w; x += 6) {
        c.beginPath(); c.moveTo(x + i, 0); c.lineTo(x + i, h); c.stroke();
      }
    }
    for (let y = 0; y < h; y += 4) {
      c.fillStyle = y % 8 ? 'rgba(67,45,27,.18)' : 'rgba(240,221,188,.35)';
      c.fillRect(0, y, w, 1);
    }
    paperGrain(c, w, h, 60000);
  });
}

// Merge static surfaces by material after placement. The window actuator
// and the turntable have separate batches so they remain independently movable.
function batch(group) {
  const buckets = new Map();
  for (const mesh of [...group.children]) {
    if (!mesh.isMesh || Array.isArray(mesh.material)) continue;
    mesh.updateMatrix();
    const geometry = mesh.geometry.index ? mesh.geometry.toNonIndexed() : mesh.geometry.clone();
    geometry.applyMatrix4(mesh.matrix);
    geometry.clearGroups();
    const key = mesh.material;
    if (!buckets.has(key)) buckets.set(key, []);
    buckets.get(key).push(geometry);
    group.remove(mesh);
    mesh.geometry.dispose();
  }
  for (const [material, parts] of buckets) {
    const combined = mergeGeometries(parts, false);
    if (!combined) throw new Error('Incompatible room mesh attributes.');
    const mesh = new THREE.Mesh(combined, material);
    mesh.name = material.name || 'Architectural surface';
    mesh.castShadow = true; mesh.receiveShadow = true;
    group.add(mesh);
    parts.forEach(geometry => geometry.dispose());
  }
}

function mesh(group, geometry, material, x, y, z) {
  const object = new THREE.Mesh(geometry, material);
  object.position.set(x, y, z);
  object.castShadow = object.receiveShadow = true;
  group.add(object);
  return object;
}
function box(group, m, x, y, z, w, h, d) {
  return mesh(group, new THREE.BoxGeometry(w, h, d), m, x, y, z);
}
function cylinder(group, m, x, y, z, top, bottom, h, segments = 40) {
  return mesh(group, new THREE.CylinderGeometry(top, bottom, h, segments), m, x, y, z);
}
function rod(group, m, a, b, radius, radiusEnd = radius, sides = 8) {
  const delta = b.clone().sub(a);
  const center = a.clone().add(b).multiplyScalar(.5);
  const tube = cylinder(group, m, center.x, center.y, center.z, radiusEnd, radius, delta.length(), sides);
  tube.quaternion.setFromUnitVectors(vec(0, 1, 0), delta.normalize());
  return tube;
}

function walls(group, materials, floorMaterial) {
  const { plaster, trim, ceiling, brass, black, wood } = materials;
  // Wall interiors precisely coincide with the player bounds. A genuine
  // opening allows both shadow-map rays and BVH paths to reach the interior.
  box(group, plaster, 0, 1.5, -2.86, 6.52, 3.12, .12);
  box(group, plaster, 0, 1.5, 2.86, 6.52, 3.12, .12);
  // The pocket-door reveal connects the bedroom to the kitchen and living room.
  for (const [lo, hi] of [[-2.8, -1.74], [-.55, 2.8]]) {
    box(group, plaster, 3.26, 1.5, (lo + hi) / 2, .12, 3.12, hi - lo);
  }
  box(group, plaster, 3.26, 2.66, -1.145, .12, .80, 1.19);
  box(group, plaster, -3.26, .39, 0, .12, .78, 5.6);
  box(group, plaster, -3.26, 2.81, 0, .12, .38, 5.6);
  box(group, plaster, -3.26, 1.7, -2.225, .12, 1.84, 1.15);
  box(group, plaster, -3.26, 1.7, 2.15, .12, 1.84, 1.30);
  box(group, ceiling, 0, 3.06, 0, 6.52, .12, 5.72);
  const ground = mesh(group, new THREE.PlaneGeometry(6.4, 5.6), floorMaterial, 0, .001, 0);
  ground.rotation.x = -Math.PI / 2;
  box(group, trim, 0, .065, -2.778, 6.4, .13, .044);
  box(group, trim, 0, .065, 2.778, 6.4, .13, .044);
  box(group, trim, -3.178, .065, 0, .044, .13, 5.6);
  for (const [lo, hi] of [[-2.8, -1.74], [-.55, 2.8]]) {
    box(group, trim, 3.178, .065, (lo + hi) / 2, .044, .13, hi - lo);
  }
  // Entry door, deep reveals, stepped jambs and machined handle.
  const doorX = -1.72;
  box(group, black, doorX, 1.084, 2.77, 1.01, 2.168, .036);
  box(group, wood, doorX, 1.08, 2.738, .98, 2.147, .05);
  for (const x of [doorX - .545, doorX + .545]) box(group, trim, x, 1.11, 2.736, .078, 2.22, .075);
  box(group, trim, doorX, 2.182, 2.736, 1.165, .078, .075);
  const handle = cylinder(group, brass, doorX + .38, 1.04, 2.692, .033, .033, .038);
  handle.rotation.x = Math.PI / 2;
  rod(group, brass, vec(doorX + .38, 1.04, 2.667), vec(doorX + .38, 1.04, 2.62), .012);
  rod(group, brass, vec(doorX + .38, 1.04, 2.62), vec(doorX + .245, 1.04, 2.62), .012);
  for (const z of [-1.96, 1.16]) {
    box(group, trim, 3.184, .32, z, .025, .091, .141);
    for (const offset of [-.037, .037]) {
      for (const hole of [-.010, .010]) box(group, black, 3.169, .323, z + offset + hole, .002, .019, .004);
    }
  }
}

function makeCurtain(group, m, center, width) {
  const geometry = new THREE.PlaneGeometry(1, 1, 64, 18);
  const pos = geometry.attributes.position;
  for (let i = 0; i < pos.count; i++) {
    const u = geometry.attributes.uv.getX(i), v = geometry.attributes.uv.getY(i);
    const folds = TAU * (u * 5.35 + .04 * Math.sin(v * 3 + u * 8));
    pos.setXYZ(i,
      -2.949 + (.032 + .028 * (1 - v)) * Math.cos(folds) + .015 * Math.sin(5 * v),
      .12 + 2.61 * v + (1 - v) ** 3 * .023 * Math.sin(folds),
      center + (u - .5) * width * (1.24 - .24 * v) + .018 * Math.sin(Math.PI * v));
  }
  geometry.computeVertexNormals();
  mesh(group, geometry, m, 0, 0, 0);
}

function windowAssembly(group, scene, m) {
  const bars = new THREE.Group();
  bars.name = 'Oak window · latch and frame';
  scene.add(bars);
  const centerZ = -.075, minZ = -1.65, maxZ = 1.50;
  box(bars, m.wood, -3.12, .78, centerZ, .29, .075, 3.32);
  box(bars, m.wood, -3.18, 2.615, centerZ, .12, .065, 3.23);
  for (const z of [minZ, maxZ]) box(bars, m.wood, -3.18, 1.70, z, .12, 1.84, .067);
  for (const z of [minZ + .047, centerZ, maxZ - .047]) box(bars, m.windowMetal, -3.22, 1.70, z, .070, 1.78, .043);
  for (const y of [.838, 2.58]) box(bars, m.windowMetal, -3.22, y, centerZ, .070, .039, 3.12);
  // Narrow transoms; no opaque or refractive pane to block incoming daylight.
  box(bars, m.windowMetal, -3.22, 2.17, centerZ, .046, .025, 3.10);
  rod(bars, m.brass, vec(-3.175, 1.61, -.038), vec(-3.12, 1.61, -.038), .009);
  rod(bars, m.brass, vec(-3.12, 1.61, -.038), vec(-3.12, 1.68, -.038), .009);
  box(bars, m.wood, -3.054, 2.635, centerZ, .096, .073, 3.19);
  const blades = [];
  const count = 23;
  for (let i = 0; i < count; i++) blades.push(box(bars, m.blind, -3.060, 2.58, centerZ, .079, .006, 3.08));
  const bottomRail = box(bars, m.wood, -3.060, 2.34, centerZ, .07, .021, 3.09);
  const cords = [];
  for (const z of [-1.28, .02, 1.18]) cords.push(cylinder(bars, m.string, -3.042, 2.44, z, .002, .002, 1, 5));
  const drawcord = cylinder(bars, m.string, -2.994, 1.99, 1.44, .0022, .0022, 1.20, 6);
  cylinder(bars, m.wood, drawcord.position.x, 1.39, drawcord.position.z, .009, .013, .045, 12);
  // Side panels frame the aperture, making space for the daylight at noon.
  rod(group, m.brass, vec(-2.955, 2.76, -2.0), vec(-2.955, 2.76, 1.87), .013);
  for (const center of [-1.72, 1.55]) {
    makeCurtain(group, m.linen, center, .38);
    for (let i = 0; i < 6; i++) {
      const ring = mesh(group, new THREE.TorusGeometry(.024, .003, 6, 16), m.brass, -2.955, 2.752, center - .17 + i * .068);
      ring.rotation.set(0, 0, 0);
    }
  }
  // A room-facing pick plane fills gaps between slats without entering the
  // scene graph, shadow map, or path-tracer BVH. Raycaster sees it separately.
  const pick = new THREE.Mesh(new THREE.PlaneGeometry(3.13, 1.85), new THREE.MeshBasicMaterial({ side: THREE.DoubleSide }));
  pick.rotation.y = Math.PI / 2; pick.position.set(-3.06, 1.71, centerZ); pick.updateMatrixWorld(true);
  function setBlinds(progress) {
    const f = THREE.MathUtils.clamp(progress, 0, 1);
    const drop = .34 + 1.42 * f;
    const angle = -.09 + 1.37 * f;
    for (let i = 0; i < count; i++) {
      const slat = blades[i];
      slat.position.y = 2.585 - (i + .5) * drop / count;
      slat.rotation.z = angle;
    }
    bottomRail.position.y = 2.585 - drop;
    for (const cord of cords) { cord.scale.y = drop; cord.position.y = 2.585 - drop * .5; }
  }
  setBlinds(0);
  return { blindTargets: [bars, pick], setBlinds };
}

function artwork(group, m) {
  const cx = -1.08, cy = 1.93, w = 1.49, h = 1.15;
  const frame = .034;
  box(group, m.walnut, cx, cy, -2.755, w + .06, h + .06, .072);
  const art = mat('#ffffff', { map: coastPrint(), roughness: .96 });
  art.name = 'Les marées · screen print';
  mesh(group, new THREE.PlaneGeometry(w - .008, h - .008), art, cx, cy, -2.713);
  for (const side of [-1, 1]) {
    box(group, m.walnut, cx + side * w * .5, cy, -2.711, frame, h + frame, .031);
    box(group, m.walnut, cx, cy + side * h * .5, -2.711, w, frame, .031);
  }
}

function addRug(group, m) {
  const rugMaterial = mat('#fff9ed', { map: weaveTexture(), roughness: 1 });
  rugMaterial.name = 'Flatwoven wool';
  const x = -.49, z = -.64, width = 3.02, depth = 3.19;
  box(group, m.rugEdge, x, .009, z, width, .015, depth);
  const top = mesh(group, new THREE.PlaneGeometry(width, depth), rugMaterial, x, .017, z);
  top.rotation.x = -Math.PI / 2;
  // Fine warp ends are merged into one draw call along with the rug binding.
  const random = seeded(8072);
  for (let i = 0; i < 155; i++) {
    for (const side of [-1, 1]) {
      const px = x - width * .5 + .012 + i * (width - .024) / 154;
      const pz = z + side * depth * .5;
      rod(group, m.rugEdge, vec(px, .011, pz), vec(px + (random() - .5) * .013, .006, pz + side * (.018 + random() * .019)), .0019, .0013, 3);
    }
  }
}

function recordCabinet(scene, m) {
  const cabinet = new THREE.Group();
  cabinet.name = 'Walnut record console';
  cabinet.position.set(2.945, 0, .44); cabinet.rotation.y = -Math.PI / 2;
  scene.add(cabinet);
  const body = new THREE.Group(); cabinet.add(body);
  const w = 1.31, d = .45, top = .715;
  for (const x of [-.50, .50]) for (const z of [-.145, .145]) {
    rod(body, m.walnut, vec(x * 1.07, .015, z * 1.10), vec(x, .18, z), .017, .029, 12);
  }
  for (const y of [.175, top]) box(body, m.walnut, 0, y, 0, w, .034, d);
  for (const x of [-.635, -.12, .635]) box(body, m.walnut, x, .445, 0, .033, .518, d);
  box(body, m.walnut, 0, .447, -.214, w, .529, .021);
  // LP spines in the open bay. Their desaturated jackets echo the print above the bed.
  const jackets = ['#253c40', '#827056', '#c2b49b', '#44423d', '#b47755', '#e0cba1', '#6d7770'].map(color => mat(color));
  const random = seeded(955);
  for (let i = 0; i < 22; i++) {
    const x = -.596 + i * .019;
    const h = .302 + random() * .018;
    const cover = box(body, jackets[i % jackets.length], x, .195 + h / 2, .040 + random() * .018, .012 + random() * .004, h, .307);
    cover.rotation.z = -.015 - .032 * random();
  }
  // Shallow reeded sliding door and a recessed brass pull.
  box(body, m.walnut, .248, .445, .196, .704, .493, .025);
  for (let i = 0; i < 32; i++) box(body, m.wood, -.090 + i * .0217, .445, .212, .010, .483, .007);
  box(body, m.windowMetal, -.041, .45, .225, .023, .088, .009);
  const deck = new THREE.Group(); deck.name = 'Turntable'; cabinet.add(deck);
  const deckX = -.253, deckY = top + .023;
  for (const x of [-.193, .193]) for (const z of [-.136, .136]) cylinder(deck, m.black, deckX + x, deckY + .007, z, .019, .017, .015, 16);
  box(deck, m.wood, deckX, deckY + .038, .005, .458, .046, .344);
  box(deck, m.windowMetal, deckX, deckY + .062, .005, .450, .006, .338);
  const discX = deckX - .051, discZ = .015, discY = deckY + .089;
  cylinder(deck, m.brass, discX, deckY + .072, discZ, .151, .149, .019, 80);
  cylinder(deck, m.black, discX, deckY + .082, discZ, .151, .150, .006, 80);
  const disc = new THREE.Group(); disc.position.set(discX, discY, discZ); cabinet.add(disc);
  cylinder(disc, m.vinyl, 0, 0, 0, .150, .149, .004, 80);
  const discPrint = printedTexture(384, 384, (c, w, h) => {
    c.fillStyle = '#1d2023'; c.fillRect(0, 0, w, h);
    for (let k = 66; k < 190; k += 2.2) {
      const alpha = k % 9 < 3 ? '.58' : '.19';
      c.strokeStyle = 'rgba(80,82,86,' + alpha + ')'; c.lineWidth = .7;
      c.beginPath(); c.arc(192, 192, k, 0, TAU); c.stroke();
    }
    c.fillStyle = '#ba6749'; c.beginPath(); c.arc(192, 192, 62, 0, TAU); c.fill();
    c.fillStyle = '#e0c496'; c.beginPath(); c.arc(192, 192, 62, .17, Math.PI + .17); c.fill();
    c.fillStyle = '#2b3734'; c.textAlign = 'center'; c.font = 'bold 13px Georgia';
    c.fillText('AFTERLIGHT', 192, 178); c.font = '7px Arial'; c.fillText('STEREO  •  33 RPM', 192, 216);
  });
  const label = mesh(disc, new THREE.CircleGeometry(.1497, 88), mat('#ffffff', { map: discPrint, roughness: .31, metalness: .22 }), 0, .0025, 0);
  label.rotation.x = -Math.PI / 2;
  cylinder(deck, m.brass, discX, discY + .006, discZ, .0022, .0022, .014, 12);
  const pivot = vec(deckX + .148, deckY + .106, -.112);
  cylinder(deck, m.black, pivot.x, pivot.y - .015, pivot.z, .027, .028, .049);
  const elbow = vec(pivot.x + .005, pivot.y, -.017);
  const head = vec(deckX + .087, deckY + .099, .065);
  rod(deck, m.brass, pivot, elbow, .0046); rod(deck, m.brass, elbow, head, .0046);
  const cartridge = box(deck, m.black, head.x - .006, head.y - .003, head.z + .009, .015, .009, .028);
  cartridge.rotation.y = -.53;
  cylinder(deck, m.brass, deckX + .175, deckY + .069, .115, .014, .015, .014, 28);
  // Acoustic cloth covering the small bookshelf speaker.
  box(body, m.walnut, .295, .885, -.022, .22, .304, .191);
  box(body, m.speakerCloth, .295, .885, .078, .200, .280, .014);
  box(body, m.brass, .350, .758, .087, .032, .007, .003);
  batch(body); batch(deck); batch(disc);
  return {
    recordTargets: [cabinet],
    setRecord(angleRadians) { disc.rotation.y = angleRadians; },
    collider: { x: 2.945, z: .44, w: .45, d: 1.31, bottom: 0, top: 1.04 },
  };
}

function shelf(group, m) {
  const x = 1.82, y = 1.96, z = -2.688;
  box(group, m.wood, x, y, z, 1.18, .040, .22);
  for (const offset of [-.41, .41]) {
    box(group, m.brass, x + offset, y - .076, z - .087, .020, .154, .016);
    rod(group, m.brass, vec(x + offset, y - .14, z - .083), vec(x + offset, y - .021, z + .074), .006);
  }
  const bookColors = [m.clay, m.windowMetal, m.string, m.stem, m.walnut, m.trim];
  const random = seeded(178);
  let edge = x - .52;
  for (let i = 0; i < 8; i++) {
    const width = .014 + random() * .032;
    const height = .142 + random() * .070;
    const front = -.009 + random() * .017;
    const cover = bookColors[i % bookColors.length];
    const bx = edge + width / 2;
    box(group, cover, bx, y + .020 + height / 2, z + front, width, height, .145);
    box(group, m.pages, bx, y + height + .018, z + front - .003, width - .005, .003, .128);
    for (let j = 0; j < 2; j++) box(group, m.pages, bx, y + .056 + j * .018, z + front + .073, width * .55, .002, .002);
    edge += width + .002;
  }
  // Turned vase with a soft shoulder and an open, darkened mouth.
  const vaseX = x + .37;
  const profile = [[.061, 0], [.078, .013], [.092, .058], [.091, .108],
    [.081, .143], [.056, .163], [.033, .188], [.030, .216], [.034, .220], [.033, .226], [.025, .226], [.024, .213]];
  const vase = mesh(group, new THREE.LatheGeometry(profile.map(([r, h]) => new THREE.Vector2(r, h)), 40),
    m.clay, vaseX, y + .02, z + .008);
  cylinder(group, m.soil, vaseX, vase.position.y + .211, z + .008, .023, .023, .001);
  // Dried stems, each ending in a compact seed head.
  for (let i = 0; i < 4; i++) {
    const a = vec(vaseX + .002 * i, vase.position.y + .19, z + .007);
    const b = vec(vaseX + (i - 1.5) * .033, vase.position.y + .32 + .015 * i, z + .039 * Math.sin(i * 3.4));
    rod(group, m.straw, a, b, .0018, .0011, 5);
    const spike = mesh(group, new THREE.SphereGeometry(1, 8, 6), m.straw, b.x, b.y, b.z);
    spike.scale.set(.009, .034, .007);
    spike.quaternion.setFromUnitVectors(vec(0, 1, 0), b.clone().sub(a).normalize());
  }
}

export async function createArchitecture(scene) {
  const loader = new THREE.TextureLoader();
  const files = ['oak.jpg', 'walnut.jpg', 'oak-floor.jpg', 'oak-floor-normal.jpg', 'oak-floor-rough.jpg'];
  const [[oak, walnut, floorMap, floorNormal, floorRough], envTexture] = await Promise.all([
    Promise.all(files.map(name => loader.loadAsync(asset(name)))),
    new HDRLoader().loadAsync(asset('autumn-park.hdr')),
  ]);
  envTexture.mapping = THREE.EquirectangularReflectionMapping;
  for (const texture of [oak, walnut, floorMap]) texture.colorSpace = THREE.SRGBColorSpace;
  for (const texture of [oak, walnut, floorMap, floorNormal, floorRough]) {
    texture.wrapS = texture.wrapT = THREE.RepeatWrapping;
    texture.anisotropy = 8;
  }
  for (const texture of [floorMap, floorNormal, floorRough]) texture.repeat.set(2.48, 2.17);
  // Turn the cabinet grain lengthwise, along the longest axis of its fronts.
  walnut.center.set(.5, .5); walnut.rotation = Math.PI / 2;
  const plasterMap = printedTexture(256, 256, (c, w, h) => {
    c.fillStyle = '#f8f6f1'; c.fillRect(0, 0, w, h);
    paperGrain(c, w, h, 13000);
  });
  plasterMap.wrapS = plasterMap.wrapT = THREE.RepeatWrapping; plasterMap.repeat.set(11, 6);
  const cloth = printedTexture(256, 256, (c, w, h) => {
    c.fillStyle = '#e4d8c1'; c.fillRect(0, 0, w, h);
    for (let i = 0; i < 256; i += 3) {
      c.fillStyle = i % 9 ? '#d4c6ac' : '#ebdfc9'; c.fillRect(i, 0, 1, h);
      c.fillStyle = 'rgba(255,252,236,.26)'; c.fillRect(0, i, w, 1);
    }
  });
  cloth.wrapS = cloth.wrapT = THREE.RepeatWrapping; cloth.repeat.set(3, 12);
  const materials = {
    wood: mat('#fff9ef', { map: oak, roughness: .49 }),
    walnut: mat('#fff4e4', { map: walnut, roughness: .46 }),
    brass: mat('#ba9860', { roughness: .34, metalness: .73 }),
    black: mat('#242a29', { roughness: .42, metalness: .11 }),
    ceiling: mat('#f5efdf'),
    plaster: mat('#e4ddcd', { map: plasterMap, roughness: .98 }),
    trim: mat('#eae3d2', { roughness: .54 }),
    windowMetal: mat('#3e4641', { roughness: .44, metalness: .36 }),
    blind: mat('#c2ab83', { roughness: .66 }),
    string: mat('#d3c6ab'),
    linen: mat('#f8efda', { map: cloth, side: THREE.DoubleSide, roughness: .95 }),
    rugEdge: mat('#ac967b', { roughness: 1 }),
    ceramic: mat('#bba998', { roughness: .78 }),
    soil: mat('#33281f'), stem: mat('#53503b'), straw: mat('#b29b72'),
    vinyl: mat('#292829', { metalness: .14, roughness: .31 }),
    speakerCloth: mat('#574d41', { map: cloth, roughness: .98 }),
    pages: mat('#e2d9bc'), clay: mat('#a76d4e'),
  };
  Object.entries(materials).forEach(([key, value]) => { value.name = key; });
  const flooring = mat('#fffcf4', {
    map: floorMap, normalMap: floorNormal, normalScale: new THREE.Vector2(.36, .36),
    roughnessMap: floorRough, roughness: .87,
  });
  flooring.name = 'European oak floorboards';
  const shell = new THREE.Group(); shell.name = 'Room architecture'; scene.add(shell);
  walls(shell, materials, flooring);
  const window = windowAssembly(shell, scene, materials);
  artwork(shell, materials); addRug(shell, materials);
  shelf(shell, materials);
  batch(shell);
  const records = recordCabinet(scene, materials);
  return {
    materials, envTexture,
    ...window, recordTargets: records.recordTargets, setRecord: records.setRecord,
    colliders: [
      records.collider,
    ],
  };
}

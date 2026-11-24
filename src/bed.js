import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';

import { createBedding } from './bedding.js';
const CENTER = -1.07;
const BASE = 0.627;
const clamp = THREE.MathUtils.clamp;
const material = (color, options = {}) =>
  new THREE.MeshStandardMaterial({ color, roughness: 0.8, ...options });

function mesh(parent, geometry, mat, x, y, z, name) {
  const part = new THREE.Mesh(geometry, mat);
  part.name = name;
  part.position.set(x, y, z);
  part.castShadow = part.receiveShadow = true;
  parent.add(part);
  return part;
}

function block(parent, size, position, mat, radius, name) {
  const geometry = radius > 0
    ? new RoundedBoxGeometry(...size, 2, radius)
    : new THREE.BoxGeometry(...size);
  return mesh(parent, geometry, mat, ...position, name);
}

function turned(parent, profile, position, mat, name) {
  const points = profile.map(([r, y]) => new THREE.Vector2(r, y));
  return mesh(parent, new THREE.LatheGeometry(points, 40), mat, ...position, name);
}

function tube(parent, points, radius, mat, name, closed = false) {
  const curve = new THREE.CatmullRomCurve3(points, closed);
  return mesh(parent, new THREE.TubeGeometry(curve, points.length * 2, radius, 5, closed),
    mat, 0, 0, 0, name);
}

function nightstand(scene, materials) {
  const stand = new THREE.Group();
  stand.name = '床头柜';
  stand.position.set(-2.58, 0, -2.40);
  scene.add(stand);
  const wood = materials.walnut;
  for (const x of [-0.23, 0.23]) for (const z of [-0.15, 0.15]) {
    const leg = mesh(stand, new THREE.CylinderGeometry(0.032, 0.018, 0.28, 12),
      wood, x, 0.14, z, '锥形柜脚');
    leg.rotation.z = -Math.sign(x) * 0.08;
    leg.rotation.x = Math.sign(z) * 0.08;
  }
  block(stand, [0.634, 0.21, 0.448], [0, 0.32, 0], wood, 0.011, '柜体');
  block(stand, [0.602, 0.165, 0.021], [0, 0.322, 0.225], materials.wood, 0.005, '抽屉面板');
  block(stand, [0.104, 0.009, 0.02], [0, 0.348, 0.243], materials.brass, 0.003, '抽屉拉手');
  block(stand, [0.66, 0.032, 0.48], [0, 0.439, 0], wood, 0.009, '柜面');
  const pages = material(0xe8debe);
  const books = [material(0x42534d), material(0xba7b51)];
  for (let i = 0; i < 2; i++) {
    const book = new THREE.Group();
    book.position.set(0.148, 0.455 + i * 0.032, 0.089);
    book.rotation.y = i ? -0.15 : 0.04;
    stand.add(book);
    block(book, [0.203, 0.023, 0.137], [0.001, 0.016, 0], pages, 0.001, '书页');
    for (const y of [0.002, 0.03]) block(book, [0.211, 0.004, 0.144], [0, y, 0], books[i], 0.001, '布面封皮');
    block(book, [0.005, 0.031, 0.143], [-0.103, 0.016, 0], books[i], 0.002, '书脊');
  }
  const lamp = new THREE.Group();
  lamp.name = '百褶床头灯';
  lamp.position.set(-0.094, 0.455, -0.038);
  stand.add(lamp);
  turned(lamp, [[0, 0], [0.094, 0], [0.099, 0.01], [0.092, 0.03], [0.065, 0.036],
    [0.032, 0.052], [0.022, 0.071], [0.017, 0.09], [0.016, 0.24]], [0, 0, 0], wood, '车制灯座');
  turned(lamp, [[0.019, 0.084], [0.020, 0.095], [0.012, 0.098], [0.012, 0.293]],
    [0, 0, 0], materials.brass, '黄铜灯杆');
  const glass = material(0xffe8c6, { emissive: 0xffbc76, emissiveIntensity: 0 });
  const bulb = mesh(lamp, new THREE.SphereGeometry(0.029, 18, 12), glass, 0, 0.276, 0, '磨砂灯泡');
  bulb.scale.y = 1.28;
  tube(lamp, [[0, 0.01, -0.03], [-0.025, 0.006, -0.12], [-0.082, 0.006, -0.193],
    [-0.09, -0.025, -0.212], [-0.10, -0.27, -0.215], [-0.13, -0.449, -0.225],
    [-0.29, -0.45, -0.256]].map(p => new THREE.Vector3(...p)), 0.003, materials.black, '电源线');
  const fabric = material(0xf5dfb9, {
    roughness: 0.91, side: THREE.DoubleSide, emissive: 0xffc477, emissiveIntensity: 0,
  });
  const folds = 112;
  const geometry = new THREE.CylinderGeometry(0.095, 0.168, 0.184, folds, 1, true);
  const p = geometry.attributes.position;
  for (let i = 0; i < p.count; i++) {
    const scale = (i % (folds + 1)) % 2 ? 0.944 : 1;
    p.setXYZ(i, p.getX(i) * scale, p.getY(i), p.getZ(i) * scale);
  }
  geometry.computeVertexNormals();
  const shade = mesh(lamp, geometry, fabric, 0, 0.307, 0, '百褶亚麻灯罩');
  const binding = material(0xd1b68f);
  for (const [r, y] of [[0.164, 0.215], [0.093, 0.399]]) {
    const rim = mesh(lamp, new THREE.TorusGeometry(r, 0.0023, 8, 88), binding, 0, y, 0, '灯罩包边');
    rim.rotation.x = Math.PI / 2;
  }
  const light = new THREE.PointLight(0xffc488, 0, 5, 2);
  light.position.set(0, 0.225, 0);
  lamp.add(light);
  return { lamp, setLamp(on) {
    light.intensity = on ? 6.5 : 0;
    shade.material.emissiveIntensity = on ? 0.78 : 0;
    glass.emissiveIntensity = on ? 2.2 : 0;
  } };
}

export async function createBed(scene, materials) {
  const bed = new THREE.Group();
  bed.name = '胡桃木双人床';
  scene.add(bed);
  const wood = materials.walnut;
  for (const x of [-0.85, 0.85]) for (const z of [-2.48, -0.55]) {
    const leg = mesh(bed, new THREE.CylinderGeometry(0.054, 0.032, 0.28, 14),
      wood, CENTER + x, 0.14, z, '床脚');
    leg.rotation.z = -Math.sign(x) * 0.075;
  }
  block(bed, [2.025, 0.196, 2.32], [CENTER, 0.296, -1.56], wood, 0.027, '胡桃木床架');
  block(bed, [1.966, 0.032, 2.27], [CENTER, 0.405, -1.55], materials.wood, 0.011, '床架饰边');
  const { updates: deform, mattress } = await createBedding(bed);
  block(bed, [1.91, 0.231, 2.223], [CENTER, BASE - 0.116, -1.545], mattress, 0.061, '包裹床单的床垫');
  block(bed, [2.055, 0.793, 0.073], [CENTER, 0.706, -2.698], wood, 0.031, '胡桃木床头框');
  const upholstery = mattress.clone();
  upholstery.color.setHex(0x9f9482);
  block(bed, [1.989, 0.609, 0.061], [CENTER, 0.774, -2.646], upholstery, 0.030, '亚麻软包床头板');
  const { lamp, setLamp } = nightstand(scene, materials);
  let lastPhase = 0;
  return {
    setMade(value) {
      const phase = clamp(value, 0, 1);
      if (lastPhase === phase) return;
      for (const update of deform) update(phase);
      lastPhase = phase;
    },
    setLamp,
    bedTargets: [bed], lampTargets: [lamp],
    colliders: [
      { x: CENTER, z: -1.56, w: 2.025, d: 2.32, bottom: 0, top: 0.72 },
      { x: CENTER, z: -2.681, w: 2.055, d: 0.076, bottom: 0.30, top: 1.00 },
      { x: -2.58, z: -2.40, w: 0.66, d: 0.48, bottom: 0, top: 0.455 },
    ],
  };
}

// Build-time only. Chromium supplies Canvas2D, font rasterization and image decoding.
import * as THREE from 'three';
import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js';
import { createArchitecture } from '../src/architecture.js';
import { createBed } from '../src/bed.js';
import { createDesk } from '../src/desk.js';

function sceneNodes(scene) {
  const nodes = [];
  scene.traverse(node => nodes.push(node));
  return nodes;
}

function descendants(roots, keep) {
  const result = [];
  for (const root of roots) {
    root.traverse(node => {
      if (node.isMesh && keep.has(node)) result.push(node.name);
    });
  }
  return result;
}

function different(a, b) {
  return a.some((component, i) => Math.abs(component - b[i]) > 1e-6);
}

// Core glTF carries tangent-space normals. Convert the procedural height weave
// before export so Godot receives fabric relief without a vendor extension.
function bakeWeaveNormal(mat) {
  const bump = mat.bumpMap;
  if (!bump?.isDataTexture || mat.normalMap) return;
  const { data, width, height } = bump.image;
  const canvas = document.createElement('canvas');
  canvas.width = width;
  canvas.height = height;
  const context = canvas.getContext('2d');
  const pixels = context.createImageData(width, height);
  const level = (x, y) => data[4 * (((y + height) % height) * width + ((x + width) % width))];
  for (let y = 0; y < height; y++) for (let x = 0; x < width; x++) {
    const nx = (level(x - 1, y) - level(x + 1, y)) * .012;
    const ny = (level(x, y - 1) - level(x, y + 1)) * .012;
    const inverse = 1 / Math.hypot(nx, ny, 1);
    const i = (x + y * width) * 4;
    pixels.data.set([127.5 * (1 + nx * inverse), 127.5 * (1 + ny * inverse),
      127.5 * (1 + inverse), 255], i);
  }
  context.putImageData(pixels, 0, 0);
  const normal = new THREE.CanvasTexture(canvas);
  normal.flipY = bump.flipY;
  normal.wrapS = bump.wrapS;
  normal.wrapT = bump.wrapT;
  normal.repeat.copy(bump.repeat);
  mat.normalMap = normal;
  mat.bumpMap = null;
  mat.bumpScale = 1;
}

// These two actuators use linear translations and a single rotation axis.
// Quaternion interpolation follows the original hinge trajectory exactly.
function transformClip(clipName, nodes, setProgress) {
  setProgress(0);
  const paths = ['position', 'quaternion', 'scale'];
  const base = nodes.map(node => paths.map(key => node[key].toArray()));
  setProgress(1);
  const tracks = [];
  nodes.forEach((node, index) => {
    paths.forEach((key, pathIndex) => {
      const a = base[index][pathIndex], b = node[key].toArray();
      if (!different(a, b)) return;
      const Track = key === 'quaternion' ? THREE.QuaternionKeyframeTrack : THREE.VectorKeyframeTrack;
      tracks.push(new Track(node.name + '.' + key, [0, 1], [...a, ...b]));
    });
  });
  setProgress(0);
  if (!tracks.length) throw new Error('Empty actuator ' + clipName);
  return new THREE.AnimationClip(clipName, 1, tracks);
}

function beddingClip(bed) {
  const meshes = [];
  for (const root of bed.bedTargets) root.traverse(mesh => {
    if (mesh.isMesh && mesh.geometry.attributes.position.usage === THREE.DynamicDrawUsage) meshes.push(mesh);
  });
  bed.setMade(1);
  const targets = meshes.map(mesh => {
    const attributes = mesh.geometry.attributes;
    return { position: attributes.position.clone(), normal: attributes.normal.clone() };
  });
  bed.setMade(0);
  const tracks = meshes.map((mesh, i) => {
    targets[i].position.name = 'Made';
    targets[i].normal.name = 'Made';
    mesh.geometry.morphAttributes.position = [targets[i].position];
    mesh.geometry.morphAttributes.normal = [targets[i].normal];
    mesh.updateMorphTargets();
    return new THREE.NumberKeyframeTrack(mesh.name + '.morphTargetInfluences', [0, 1], [0, 1]);
  });
  if (!tracks.length) throw new Error('No animatable fabric was found.');
  return new THREE.AnimationClip('bed', 1, tracks);
}

export async function buildAsset() {
  const scene = new THREE.Scene();
  const architecture = await createArchitecture(scene);
  const bed = await createBed(scene, architecture.materials);
  const desk = createDesk(scene, architecture.materials);
  const nodes = sceneNodes(scene);
  const available = new Set(nodes);
  // All names must survive native import without sanitization or duplicate suffixes.
  const materials = new Set();
  const originals = new Map();
  nodes.forEach((node, i) => {
    originals.set(node, node.name);
    node.name = (node.isMesh ? 'Mesh' : 'Part') + String(i).padStart(3, '0');
    if (node.isMesh) {
      for (const m of [].concat(node.material)) materials.add(m);
    }
  });
  let count = 0;
  for (const mat of materials) {
    mat.name = 'Surface' + String(++count).padStart(3, '0');
    bakeWeaveNormal(mat);
    for (const tex of [mat.map, mat.normalMap]) {
      if (tex?.image?.src?.match(/\.jpe?g$/i)) tex.userData.mimeType = 'image/jpeg';
    }
  }
  const target = roots => descendants(roots, available);
  const colliders = [
    ...architecture.colliders.map((box,index)=>({...box, action:index===0?'record':''})),
    ...bed.colliders.map((box,index)=>({...box, action:index===2?'lamp':'bed'})),
    ...desk.colliders.map((box,index)=>({...box, action:index===0?'computer':'chair'})),
  ];
  const meta = {
    version: 1, targets: {
      bed: target(bed.bedTargets), lamp: target(bed.lampTargets),
      blinds: target(architecture.blindTargets), computer: target(desk.screenTargets),
      chair: target(desk.chairTargets), record: target(architecture.recordTargets),
    }, colliders, chairColliderIndex: colliders.length - 1, screen: desk.screen.name,
    screenView: desk.screenView,
    blindPickBox: { x: -3.06, z: -.075, w: .035, d: 3.13, bottom: .785, top: 2.635 },
  };
  desk.setChair(1);
  meta.chairColliderOpen = {...desk.colliders.at(-1)};
  desk.setChair(0);
  const clips = [
    beddingClip(bed), transformClip('blinds', nodes, architecture.setBlinds),
    transformClip('chair', nodes, desk.setChair),
  ];
  const recordNodes = sceneNodes(architecture.recordTargets[0]);
  const start = recordNodes.map(node => node.rotation.y);
  architecture.setRecord(.3);
  const disc = recordNodes.find((node, i) => Math.abs(node.rotation.y - start[i]) > .1);
  if (!disc) throw new Error('Missing turntable spindle.');
  meta.recordPivot = disc.name;
  meta.recordMeshes = target([disc]);
  architecture.setRecord(0);
  scene.updateMatrixWorld(true);
  const lights = nodes.filter(n => n.isLight);
  const point = lights.find(lamp => lamp.isPointLight);
  if (!point) throw new Error('Missing bedside light.');
  meta.lampPosition = point.getWorldPosition(new THREE.Vector3()).toArray();
  bed.setLamp(true);
  meta.lampEmissive = [];
  for (const root of bed.lampTargets) root.traverse(mesh => {
    if (mesh.isMesh && mesh.material.emissive?.getHex() && mesh.material.emissiveIntensity) {
      meta.lampEmissive.push({
        mesh: mesh.name, material: mesh.material.name,
        color: mesh.material.emissive.toArray(), energy: mesh.material.emissiveIntensity,
      });
    }
  });
  bed.setLamp(false);
  // The running game controls the bedside light. An imported duplicate would double its intensity.
  for (const light of lights) light.removeFromParent();
  // Keep capture furniture names for students without relying on importer-specific node naming rules.
  meta.labels = Object.fromEntries(nodes.filter(n => originals.get(n)).map(n => [n.name, originals.get(n)]));
  const buffer = await new GLTFExporter().parseAsync(scene, { binary: true, animations: clips, maxTextureSize: 2048 });
  return { buffer, meta };
}

import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { createTerminal } from './terminal.js';

const v3 = (x, y, z) => new THREE.Vector3(x, y, z);
const finish = (color, roughness, metalness = 0) =>
  new THREE.MeshStandardMaterial({ color, roughness, metalness });

function group(parent, name, x = 0, y = 0, z = 0) {
  const node = new THREE.Group();
  node.name = name; node.position.set(x, y, z); parent.add(node);
  return node;
}

function add(parent, name, geo, material, x, y, z) {
  const mesh = new THREE.Mesh(geo, material);
  mesh.name = name; mesh.position.set(x, y, z);
  mesh.castShadow = mesh.receiveShadow = true;
  parent.add(mesh);
  return mesh;
}

function box(parent, name, x, y, z, w, h, d, material, corner = 0) {
  const geo = corner
    ? new RoundedBoxGeometry(w, h, d, 2, Math.min(w / 2, h / 2, d / 2, corner))
    : new THREE.BoxGeometry(w, h, d);
  return add(parent, name, geo, material, x, y, z);
}

function cylinder(parent, name, x, y, z, top, base, height, material, segments = 24) {
  return add(parent, name, new THREE.CylinderGeometry(top, base, height, segments), material, x, y, z);
}

function strut(parent, name, from, to, r1, r2, mat, segments = 16) {
  const delta = to.clone().sub(from);
  const mesh = new THREE.Mesh(new THREE.CylinderGeometry(r2, r1, delta.length(), segments), mat);
  mesh.name = name; mesh.position.copy(from).lerp(to, .5);
  mesh.quaternion.setFromUnitVectors(v3(0, 1, 0), delta.normalize());
  mesh.castShadow = mesh.receiveShadow = true; parent.add(mesh);
  return mesh;
}

function wire(parent, name, points, radius, material) {
  const path = new THREE.CatmullRomCurve3(points.map(p => v3(...p)));
  return add(parent, name, new THREE.TubeGeometry(path, 22, radius, 6, false), material, 0, 0, 0);
}

function stamp(width, height, paint) {
  const c = document.createElement('canvas'); c.width = width; c.height = height;
  paint(c.getContext('2d'));
  const texture = new THREE.CanvasTexture(c);
  texture.colorSpace = THREE.SRGBColorSpace;
  texture.anisotropy = 4;
  return texture;
}

function makeBook(parent, x, y, z, w, thickness, depth, cover, paper, title, rotation) {
  const book = group(parent, title, x, y, z); book.rotation.y = rotation;
  const board = .0025;
  box(book, '下封', 0, board / 2, 0, w, board, depth, cover, .001);
  box(book, '书页', .001, thickness / 2, -.001, w - .008, thickness - 2 * board, depth - .008, paper, .001);
  box(book, '上封', 0, thickness - board / 2, 0, w, board, depth, cover, .001);
  box(book, '布面书脊', -w / 2 + .003, thickness / 2, 0, .006, thickness, depth, cover, .002);
  const lettering = stamp(384, 192, c => {
    c.fillStyle = '#' + cover.color.getHexString(); c.fillRect(0, 0, 384, 192);
    c.strokeStyle = '#e8dbaf'; c.lineWidth = 2; c.strokeRect(12, 12, 360, 168);
    c.fillStyle = '#efe9d3'; c.font = '31px Georgia,serif'; c.fillText(title, 24, 79);
    c.font = '14px Consolas,monospace'; c.fillText('S T U D I O   E D I T I O N', 24, 146);
  });
  const face = add(book, '封面印刷', new THREE.PlaneGeometry(w * .88, depth * .45),
    new THREE.MeshStandardMaterial({ map: lettering, roughness: .85 }), .003, thickness + .0003, -.018);
  face.rotation.x = -Math.PI / 2;
}

function makeKeyboard(desk, mats) {
  const keybed = group(desk, '机械键盘', -.01, .775, .22);
  keybed.rotation.y = .026;
  box(keybed, '铝合金底壳', 0, .012, 0, .466, .026, .161, mats.shell, .009);
  box(keybed, '定位板', 0, .026, 0, .452, .006, .148, mats.dark, .003);
  const rows = [
    ['esc','1','2','3','4','5','6','7','8','9','0','−','=','del','home'],
    ['tab','Q','W','E','R','T','Y','U','I','O','P','[',']','enter','pgup'],
    ['caps','A','S','D','F','G','H','J','K','L',';',"'","return",'pgdn'],
    ['shift','Z','X','C','V','B','N','M',',','.','/','shift','↑','end'],
    ['ctrl','opt','cmd',' ','cmd','opt','fn','←','↓','→'],
  ];
  const widths = { tab:1.5, caps:1.75, shift:1.86, ' ':5.8, return:2.05, del:1.4, ctrl:1.25, opt:1.2, cmd:1.25 };
  const keyList = [];
  for (const [rowIndex, row] of rows.entries()) {
    const total = row.reduce((sum, text) => sum + (widths[text] || 1), 0);
    const unit = .439 / total;
    let start = -.2195;
    row.forEach(text => {
      const width = (widths[text] || 1) * unit;
      keyList.push({ text, rowIndex, x: start + width / 2, z: -.057 + rowIndex * .0283, w: width - .002 });
      start += width;
    });
  }
  const palette = key => key.text === 'esc' ? '#b26045' :
    (key.text.length > 1 || /[←↓→↑]/.test(key.text) ? '#a9ad9c' : '#ded8c5');
  const atlas = stamp(1024, 512, c => {
    keyList.forEach((key, i) => {
      const x = (i % 16) * 64, y = Math.floor(i / 16) * 96;
      c.fillStyle = palette(key); c.fillRect(x, y, 64, 96);
      c.fillStyle = '#303c3c'; c.font = key.text.length > 2 ? '13px Arial' : '23px Arial';
      c.fillText(key.text, x + 7, y + 31, 53);
    });
  });
  const caps = [], legends = [];
  keyList.forEach((key, index) => {
    const height = .012, d = .0255;
    const geo = new THREE.BoxGeometry(key.w, height, d);
    const attr = geo.attributes.position;
    for (let i = 0; i < attr.count; i++) {
      if (attr.getY(i) > 0) {
        attr.setX(i, attr.getX(i) * .86);
        attr.setZ(i, attr.getZ(i) * .82);
      }
    }
    geo.computeVertexNormals(); geo.translate(key.x, .034, key.z);
    const color = new THREE.Color(palette(key)).multiplyScalar(.78);
    geo.setAttribute('color', new THREE.Float32BufferAttribute(Array.from({ length: attr.count }, () => color.toArray()).flat(), 3));
    caps.push(geo);
    const label = new THREE.PlaneGeometry(key.w * .86, d * .82);
    const uv = label.attributes.uv, col = index % 16, row = Math.floor(index / 16);
    for (let i = 0; i < uv.count; i++) uv.setXY(i, (col * 64 + 1 + uv.getX(i) * 62) / 1024, 1 - (row * 96 + 1 + (1 - uv.getY(i)) * 94) / 512);
    label.rotateX(-Math.PI / 2); label.translate(key.x, .04015, key.z); legends.push(label);
  });
  const capBatch = mergeGeometries(caps), labelBatch = mergeGeometries(legends);
  [...caps, ...legends].forEach(geo => geo.dispose());
  add(keybed, '双色键帽', capBatch, new THREE.MeshStandardMaterial({ vertexColors: true, roughness: .7 }), 0, 0, 0);
  add(keybed, '键帽字符', labelBatch, new THREE.MeshStandardMaterial({ map: atlas, roughness: .76 }), 0, 0, 0);
  return keybed;
}

// Joined front, back and perimeter faces keep the plywood shells solid in a path-traced view.
function shellGeometry(surface, nx = 24, ny = 18) {
  const pos = [], uv = [], index = [];
  const span = (nx + 1) * (ny + 1);
  for (let side = 0; side < 2; side++) {
    for (let j = 0; j <= ny; j++) for (let i = 0; i <= nx; i++) {
      pos.push(...surface(i / nx * 2 - 1, j / ny * 2 - 1, side));
      uv.push(i / nx, j / ny);
      if (i < nx && j < ny) {
        const a = side * span + j * (nx + 1) + i, b = a + 1, c = a + nx + 1, d = c + 1;
        index.push(...(side ? [a,b,c, b,d,c] : [a,c,b, b,c,d]));
      }
    }
  }
  const rim = [];
  for (let i = 0; i < nx; i++) rim.push(i);
  for (let j = 0; j < ny; j++) rim.push(j * (nx + 1) + nx);
  for (let i = nx; i > 0; i--) rim.push(ny * (nx + 1) + i);
  for (let j = ny; j > 0; j--) rim.push(j * (nx + 1));
  rim.forEach((a, i) => {
    const b = rim[(i + 1) % rim.length];
    index.push(a, b, a + span, b, b + span, a + span);
  });
  const geo = new THREE.BufferGeometry();
  geo.setIndex(index); geo.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  geo.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2)); geo.computeVertexNormals();
  return geo;
}

function makeChair(desk, materials, mats) {
  const chair = group(desk, '层压木工作椅');
  const seat = (u, v, side) => [
    .231 * u * (1 - .13 * v ** 6),
    .434 + .03 * u * u - .017 * v + .012 * v * v - side * .018,
    .213 * v * (1 - .12 * u ** 6),
  ];
  const back = (u, v, side) => [
    .225 * u * (1 - .12 * v ** 6),
    .729 + v * .128 * (1 - .17 * u ** 6),
    .207 - .066 * u * u + .026 * v + side * .015,
  ];
  add(chair, '弯曲胶合板座面', shellGeometry(seat), materials.wood, 0, 0, 0);
  add(chair, '弧形椅背', shellGeometry(back), materials.walnut, 0, 0, 0);
  const cushion = (u, v, side) => {
    const [x, y, z] = seat(u * .96, v * .94, 0);
    return [x, y + .004 + (side ? 0 : .012 + .027 * (1 - u ** 4) * (1 - v ** 4)), z];
  };
  add(chair, '橄榄色软垫', shellGeometry(cushion), mats.upholstery, 0, 0, 0);
  for (const sx of [-1, 1]) for (const sz of [-1, 1]) {
    const foot = v3(sx * .199, .012, sz * .183), socket = v3(sx * .150, .427, sz * .126);
    strut(chair, '锥形椅腿', foot, socket, .013, .022, materials.walnut);
    cylinder(chair, '防滑脚', foot.x, .008, foot.z, .014, .0125, .016, mats.dark);
  }
  for (const side of [-1, 1]) {
    strut(chair, '椅背立柱', v3(side * .142, .39, .13), v3(side * .142, .785, .207), .011, .010, mats.shell);
    for (const y of [.686, .777]) {
      const screw = cylinder(chair, '黄铜固定件', side * .142, y, .198 + (y - .729) * .2, .0065, .0065, .005, materials.brass, 12);
      screw.rotation.x = Math.PI / 2;
    }
  }
  return chair;
}

function deskLamp(desk, mats, brass) {
  const lamp = group(desk, '珐琅阅读灯', .70, .775, -.15);
  cylinder(lamp, '底盘', 0, .012, 0, .097, .110, .024, mats.enamel, 40);
  cylinder(lamp, '底盘压圈', 0, .026, 0, .049, .06, .007, brass, 32);
  strut(lamp, '上支臂', v3(0, .026, 0), v3(.018, .324, 0), .009, .008, brass);
  strut(lamp, '前支臂', v3(.018, .324, 0), v3(-.091, .421, .022), .009, .009, brass);
  const pivot = cylinder(lamp, '灯轴', .018, .324, 0, .017, .017, .024, mats.enamel);
  pivot.rotation.x = Math.PI / 2;
  const shade = group(lamp, '灯罩', -.091, .418, .022);
  shade.rotation.z = -.39;
  const profile = [[.014, .009], [.036, .007], [.064, -.017], [.099, -.071], [.112, -.103], [.112, -.110], [.106, -.110], [.102, -.098], [.059, -.022], [.027, -.002]];
  const shadeGeo = new THREE.LatheGeometry(profile.map(([r, y]) => new THREE.Vector2(r, y)), 48);
  const coat = mats.enamel.clone(); coat.side = THREE.DoubleSide;
  add(shade, '旋压灯罩', shadeGeo, coat, 0, 0, 0);
  const bulb = add(shade, '乳白灯泡', new THREE.SphereGeometry(.026, 20, 14), mats.bulb, 0, -.052, 0);
  bulb.scale.y = 1.14;
  cylinder(lamp, '黄铜开关', .058, .026, .039, .011, .011, .015, brass);
}

export function createDesk(scene, materials) {
  const originX = 1.81, originZ = -2.32, desk = group(scene, '工作区', originX, 0, originZ);
  const mats = {
    shell: finish('#394243', .36, .58), dark: finish('#1d2526', .65, .04),
    enamel: finish('#526154', .32, .23), mouse: finish('#bac0ae', .54),
    hide: finish('#696459', .92), paper: finish('#e5d9bb', .94),
    upholstery: finish('#53604c', .98), terracotta: finish('#985841', .92),
    linen: finish('#697b73', .95), ceramic: finish('#c9c5af', .35),
    bulb: new THREE.MeshStandardMaterial({ color:'#fcf0d2', emissive:'#fbd3a0', emissiveIntensity:.36, roughness:.45 }),
  };
  const { wood, walnut, brass } = materials;
  box(desk, '实木桌面', 0, .746, 0, 1.90, .058, .80, wood, .016);
  box(desk, '桌面下缘', 0, .714, .005, 1.85, .013, .75, walnut, .005);
  for (const sx of [-1,1]) for (const sz of [-1,1]) {
    const foot = v3(sx * .855, .028, sz * .322), top = v3(sx * .796, .717, sz * .268);
    strut(desk, '锥形实木桌腿', foot, top, .028, .042, walnut, 12);
    cylinder(desk, '黄铜脚套', foot.x, .021, foot.z, .028, .0255, .042, brass, 16);
  }
  box(desk, '后围板', 0, .660, -.292, 1.65, .097, .047, walnut, .005);
  for (const x of [-.79, .79]) box(desk, '侧围板', x, .66, 0, .048, .099, .57, walnut, .005);
  box(desk, '悬挂抽屉', -.556, .628, -.006, .493, .157, .600, walnut, .011);
  box(desk, '屉面', -.556, .628, .306, .482, .139, .032, wood, .008);
  for (const x of [-.61,-.50]) strut(desk, '拉手柱', v3(x,.636,.32), v3(x,.636,.341), .005, .005, brass, 12);
  strut(desk, '抽屉把手', v3(-.613,.636,.341), v3(-.497,.636,.341), .006, .006, brass);
  box(desk, '皮革桌垫', .115, .7765, .179, .88, .003, .389, mats.hide, .0014);

  const terminal = createTerminal();
  const monitor = group(desk, '工作站显示器', -.048, 0, -.183);
  box(monitor, '压铸底座', 0, .786, .012, .276, .021, .172, mats.shell, .009);
  box(monitor, '立柱', 0, .888, -.034, .043, .207, .043, mats.shell, .009);
  box(monitor, '后置接口面板', 0, 1.168, -.025, .49, .26, .051, mats.dark, .022);
  box(monitor, '黑铝边框', 0, 1.193, .006, .872, .504, .031, mats.shell, .011);
  box(monitor, '显示面板', 0, 1.193, .023, .86, .491, .006, mats.dark, .0026);
  const screenMat = new THREE.MeshStandardMaterial({ color:'#070c0d', emissive:0xffffff,
    emissiveMap:terminal.texture, emissiveIntensity:.91, metalness:0, roughness:.68, toneMapped:false });
  const screen = add(monitor, 'LUMEN 工作桌面', new THREE.PlaneGeometry(.841, .841 * 9 / 16), screenMat, 0, 1.196, .0267);
  screen.castShadow = screen.receiveShadow = false;
  const led = new THREE.MeshStandardMaterial({ color:'#6bc7a3', emissive:'#69e8b4', emissiveIntensity:.8 });
  box(monitor, '电源指示灯', .387, .949, .0269, .009, .0018, .001, led);
  wire(desk, '显示器电源线', [[.009,1.063,-.216],[.017,.940,-.243],[.027,.812,-.252],[.253,.778,-.315],[.448,.778,-.329]], .0035, mats.dark);
  cylinder(desk, '桌面走线口', .45, .776, -.329, .020, .020, .003, mats.dark, 24);
  wire(desk, '电缆束', [[.45,.70,-.329],[.48,.64,-.35],[.71,.50,-.32],[.77,.096,-.354],[.80,.025,-.44]], .004, mats.dark);
  const keyboard = makeKeyboard(desk, mats);
  const mouse = group(desk, '无线鼠标', .381, .787, .205);
  mouse.rotation.y = -.13;
  const mouseBody = add(mouse, '鼠标外壳', new THREE.SphereGeometry(1, 22, 16), mats.mouse, 0, .01, 0);
  mouseBody.scale.set(.034, .023, .059);
  const wheel = cylinder(mouse, '滚轮', 0, .031, -.016, .0075, .0075, .006, mats.dark, 18);
  wheel.rotation.z = Math.PI / 2;
  wire(mouse, '按键缝', [[0,.031,-.006],[0,.031,-.016],[0,.026,-.036],[0,.018,-.05]], .0008, mats.dark);

  makeBook(desk, -.676, .776, -.020, .260, .040, .310, mats.linen, mats.paper, 'THE FIELD', -.057);
  makeBook(desk, -.674, .816, -.018, .224, .032, .286, mats.terracotta, mats.paper, 'Light Studies', .047);
  const cup = group(desk, '陶制笔筒', -.730, .775, -.275);
  const cupProfile = [[.01,0],[.049,0],[.051,.014],[.046,.119],[.041,.121],[.041,.110],[.042,.011],[.01,.011]];
  const cupMat = mats.ceramic.clone(); cupMat.side = THREE.DoubleSide;
  add(cup, '釉面陶瓷', new THREE.LatheGeometry(cupProfile.map(([x,y])=>new THREE.Vector2(x,y)),32),cupMat,0,0,0);
  [[-.019,.015,-.036,.196,.018],[.009,-.016,.032,.176,-.030],[.015,.012,.027,.21,.033]].forEach(([x,z,ex,ey,ez],i) => {
    strut(cup,'木铅笔',v3(x,.014,z),v3(ex,ey,ez),.0038,.0038,i ? mats.enamel : mats.terracotta,6);
    strut(cup,'削尖笔头',v3(ex,ey,ez),v3(ex+.0008,ey+.009,ez+.001),.0038,.0005,wood,6);
  });
  deskLamp(desk, mats, brass);
  const chair = makeChair(desk, materials, mats);
  const chairCollider = { x: originX, z: originZ + .74, w:.53, d:.53, bottom:0, top:.87 };
  function setChair(progress) {
    const amount = THREE.MathUtils.clamp(progress, 0, 1);
    chair.position.set(-.035 + .12 * amount, 0, .59 + .28 * amount);
    chair.rotation.y = -.075 - .46 * amount;
    chairCollider.x = originX + chair.position.x;
    chairCollider.z = originZ + chair.position.z;
    chairCollider.w = chairCollider.d = .51 + .065 * amount;
  }
  setChair(0);
  return {
    screenTargets: [monitor, keyboard, mouse], chairTargets: [chair], setChair, terminal, screen,
    colliders: [{ x:originX, z:originZ, w:1.90, d:.80, bottom:0, top:.776 }, chairCollider],
    screenView: { position: [originX - .048, 1.201, originZ + .515], lookAt: [originX - .048, 1.196, originZ - .1563] },
  };
}

import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';

const root = '/bedding/';
const center = -1.07;
const clamp = THREE.MathUtils.clamp;

function scanMaterial(texture, normal, roughness, tint, repeat, contrast = .68) {
  // Preserve actual thread-scale luminance and recolour the scanned cloth.
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = 1024;
  const context = canvas.getContext('2d');
  context.drawImage(texture.image, 0, 0, 1024, 1024);
  const image = context.getImageData(0, 0, 1024, 1024);
  const d = image.data;
  let sum = 0;
  for (let i=0; i<d.length; i+=4) sum += .24*d[i]+.62*d[i+1]+.14*d[i+2];
  const avg = sum / (d.length / 4);
  for (let i=0; i<d.length; i+=4) {
    const c = 1 + contrast * ((.24*d[i]+.62*d[i+1]+.14*d[i+2])/avg - 1);
    for (let k=0;k<3;k++) d[i+k]=tint[k]*c;
  }
  context.putImageData(image, 0, 0);
  const map = new THREE.CanvasTexture(canvas);
  map.colorSpace=THREE.SRGBColorSpace;
  map.userData.mimeType='image/jpeg';
  const mat = new THREE.MeshStandardMaterial({
    map, normalMap:normal.clone(), roughnessMap:roughness.clone(),
    roughness:.99, normalScale:new THREE.Vector2(.55,.55), side:THREE.DoubleSide,
  });
  for (const tex of [mat.map,mat.normalMap,mat.roughnessMap]) {
    tex.wrapS=tex.wrapT=THREE.RepeatWrapping;
    tex.repeat.set(...repeat);
    tex.anisotropy=8;
    tex.needsUpdate=true;
  }
  return mat;
}

function sampler(data, spec) {
  const {rows,cols,offset}=spec;
  return (u,v,state) => {
    const x=clamp(u,0,1)*(cols-1), z=clamp(v,0,1)*(rows-1);
    const i=Math.min(Math.floor(x),cols-2), j=Math.min(Math.floor(z),rows-2);
    const a=x-i, b=z-j;
    const p=offset+3*(state*rows*cols+j*cols+i);
    const output=[];
    for(let c=0;c<3;c++) {
      const left=data[p+c]*(1-b)+data[p+3*cols+c]*b;
      const right=data[p+3+c]*(1-b)+data[p+3*cols+3+c]*b;
      output.push(left*(1-a)+right*a+(c===0?center:0));
    }
    return output;
  };
}

// Baking the two surfaces together keeps the interpolation topology identical.
function panel(parent, name, cols, rows, fn, mat, updates, fringe = false) {
  const indices=[],uv=[],states=[[],[]];
  for(let j=0;j<=rows;j++) for(let i=0;i<=cols;i++) {
    const u=i/cols,v=j/rows;
    uv.push(u,v);
    for(let state=0;state<2;state++) states[state].push(...fn(u,v,state));
    if(j===rows||i===cols||(fringe&&i%2)) continue;
    const p=j*(cols+1)+i;
    indices.push(p,p+cols+1,p+1,p+1,p+cols+1,p+cols+2);
  }
  const geo=new THREE.BufferGeometry();
  geo.setIndex(indices);
  geo.setAttribute('uv',new THREE.Float32BufferAttribute(uv,2));
  const pos=states.map(s=>new Float32Array(s));
  const normal=pos.map(s=>{
    geo.setAttribute('position',new THREE.BufferAttribute(s,3));
    geo.computeVertexNormals();
    return geo.attributes.normal.array.slice();
  });
  const blend=(attr,src,t)=>{
    for(let i=0;i<attr.array.length;i++) attr.array[i]=src[0][i]+t*(src[1][i]-src[0][i]);
    attr.needsUpdate=true;
  };
  geo.setAttribute('position',new THREE.BufferAttribute(pos[0].slice(),3).setUsage(THREE.DynamicDrawUsage));
  geo.setAttribute('normal',new THREE.BufferAttribute(normal[0].slice(),3).setUsage(THREE.DynamicDrawUsage));
  const m=new THREE.Mesh(geo,mat);
  m.name=name;m.castShadow=m.receiveShadow=true;parent.add(m);
  updates.push(t=>{blend(geo.attributes.position,pos,t);blend(geo.attributes.normal,normal,t);});
}

function hem(parent,name,cloth,mat,thickness,updates) {
  // One continuous perimeter binding with a rounded cross section, including the head edge.
  panel(parent,name,384,6,(u,v,state)=>{
    const side=Math.min(3,Math.floor(u*4));
    const t=u*4-side;
    const edges=[[t,0],[1,t],[1-t,1],[0,1-t]];
    const [x,z]=edges[side];
    const p=cloth(x,z,state);
    const before=cloth(.5+(x-.5)*.985,.5+(z-.5)*.985,state);
    const direction=new THREE.Vector3(p[0]-before[0],p[1]-before[1],p[2]-before[2]).normalize();
    const arc=Math.PI*v;
    p[0]+=direction.x*thickness*Math.sin(arc);
    p[1]+=direction.y*thickness*Math.sin(arc)-thickness*(1-Math.cos(arc));
    p[2]+=direction.z*thickness*Math.sin(arc);
    return p;
  },mat,updates);
}

function scannedPillow(parent, template, dimensions, position, rotation, surface, name) {
  const geometry=template.geometry.clone();
  geometry.computeBoundingBox();
  const size=geometry.boundingBox.getSize(new THREE.Vector3());
  geometry.center();
  const mat=surface.clone();
  // The scanned tangent map contains the genuine compressive creases around
  // the seams. Keep its original UV atlas while changing the dyed face fabric.
  mat.normalMap=template.material.normalMap;
  mat.normalScale.set(.83,.83);
  mat.roughnessMap=template.material.roughnessMap;
  // Native standard materials share a single UV transform across their maps.
  // Bake the linen's weave repetitions into its colour atlas so the scanned
  // normal map keeps its unique untiled mapping around small seam wrinkles.
  const canvas=document.createElement('canvas');
  canvas.width=canvas.height=768;
  const ctx=canvas.getContext('2d');
  const rx=mat.map.repeat.x, ry=mat.map.repeat.y;
  for(let j=0;j<Math.ceil(ry);j++) for(let i=0;i<Math.ceil(rx);i++) {
    ctx.drawImage(mat.map.image,i*768/rx,j*768/ry,768/rx,768/ry);
  }
  mat.map=new THREE.CanvasTexture(canvas);
  mat.map.colorSpace=THREE.SRGBColorSpace;
  mat.map.userData.mimeType='image/jpeg';
  const attr=geometry.attributes.position, normals=geometry.attributes.normal;
  const colours=[];
  for(let i=0;i<attr.count;i++) {
    const bottom=clamp(-attr.getY(i)/size.y+.33,0,1);
    const shade=1-.105*bottom-.055*clamp(-normals.getY(i),0,1);
    colours.push(shade,shade,shade);
  }
  geometry.setAttribute('color',new THREE.Float32BufferAttribute(colours,3));
  mat.vertexColors=true;
  const mesh=new THREE.Mesh(geometry,mat);
  mesh.scale.set(...dimensions.map((value,i)=>value/size.getComponent(i)));
  mesh.position.set(center+position[0],position[1],position[2]);
  mesh.rotation.set(...rotation);
  mesh.name=name;mesh.castShadow=mesh.receiveShadow=true;
  parent.add(mesh);
}

function fittedSheet(bed, fabric) {
  const geometry=new THREE.PlaneGeometry(1,1,96,75);
  const pos=geometry.attributes.position;
  const uv=geometry.attributes.uv;
  function drape(coordinate, limit) {
    const excess=Math.max(0,coordinate-limit+.044);
    const a=Math.min(Math.PI/2,excess/.044);
    return [Math.min(coordinate,limit-.044)+.044*Math.sin(a),
      .044*(1-Math.cos(a))+Math.max(0,excess-.044*Math.PI/2)];
  }
  for(let i=0;i<pos.count;i++) {
    const u=uv.getX(i)*2-1,v=1-uv.getY(i);
    const [x, dx]=drape(Math.abs(u)*1.087,.966);
    const [z, dz]=drape(-2.653+v*2.385,-.425);
    const crease=.011*Math.exp(-((z+2.02-.14*u)**2)/.008)*Math.exp(-((u-.56)**2)/.16);
    const edge=Math.max(dx,dz);
    const wobble=Math.sin(27*z+Math.sin(13*z))*Math.min(.005,edge*.045);
    pos.setXYZ(i,center+Math.sign(u)*(x+wobble),.637-Math.hypot(dx,dz)+crease,z);
  }
  geometry.computeVertexNormals();
  const sheet=new THREE.Mesh(geometry,fabric);
  sheet.name='独立褶边床单';
  sheet.castShadow=sheet.receiveShadow=true;
  bed.add(sheet);
}

export async function createBedding(bed) {
  const loader=new THREE.TextureLoader();
  const loadFamily=kind=>Promise.all(['color','normal','roughness'].map(k=>loader.loadAsync(root+kind+'-'+k+'.jpg')));
  const [scan,linen,wool,spec,buffer]=await Promise.all([
    new GLTFLoader().loadAsync(root+'pillow.gltf'),loadFamily('rough_linen'),loadFamily('wool_boucle'),
    fetch(root+'drape.json').then(r=>r.json()),fetch(root+'drape.f32').then(r=>r.arrayBuffer()),
  ]);
  const duvetMat=scanMaterial(...linen,[76,90,95],[7.0,6.2],1.75);
  const reverse=scanMaterial(...linen,[113,125,123],[7,1.5],1.5);
  const blanketMat=scanMaterial(...wool,[162,151,131],[3.6,2.0],.38);
  const caseMat=scanMaterial(...linen,[213,209,196],[4,3],1.25);
  const caseSand=scanMaterial(...linen,[174,162,140],[3,2.5],1.40);
  const accentMat=scanMaterial(...wool,[125,114,88],[1.5,1.4],.68);
  const pillows=scan.scene.children.filter(o=>o.isMesh);
  fittedSheet(bed,caseMat);
  scannedPillow(bed,pillows[0],[.89,.27,.55],[-.46,.807,-2.423],[.82,-.038,.018],caseMat,'亚麻大枕 · 左');
  scannedPillow(bed,pillows[1],[.87,.255,.58],[.424,.810,-2.434],[.79,-.092,-.015],caseMat,'亚麻大枕 · 右');
  scannedPillow(bed,pillows[1],[.67,.228,.43],[-.446,.780,-2.180],[.36,.119,.045],caseSand,'砂岩色羽绒枕');
  scannedPillow(bed,pillows[0],[.46,.172,.405],[.32,.800,-2.12],[.88,-.16,-.038],accentMat,'羊毛提花靠垫');
  const data=new Float32Array(buffer);
  const cloth=sampler(data,spec.duvet), throwCloth=sampler(data,spec.throw);
  const updates=[];
  panel(bed,'水洗亚麻羽绒被',spec.duvet.cols-1,spec.duvet.rows-1,cloth,duvetMat,updates);
  hem(bed,'被套法式包缝',cloth,duvetMat,.013,updates);
  // Fold the head edge back over the cover. The varying depth forms a lifted,
  // doubled corner, and the darker underside separates the two fabric layers.
  const cuff=(u,v,state)=>{
    const depth=.093+.065*(1-u)+.038*(1-state)*Math.exp(-((u-.67)**2)/.028);
    const p=cloth(u,depth*v,state);
    p[1]+=.012+.018*Math.sin(v*Math.PI)**.8+.014*(1-state)*Math.exp(-((u-.08)**2)/.009)*v;
    p[2]-=.009*(1-v);
    return p;
  };
  panel(bed,'翻折的被口',110,16,cuff,reverse,updates);
  hem(bed,'翻边细嵌条',cuff,reverse,.003,updates);
  panel(bed,'斜搭圈绒羊毛毯',spec.throw.cols-1,spec.throw.rows-1,throwCloth,blanketMat,updates);
  hem(bed,'羊毛毯锁边',throwCloth,blanketMat,.004,updates);
  const fringeMat=new THREE.MeshStandardMaterial({color:0xa69a83,roughness:1,side:THREE.DoubleSide});
  for(const edge of [0,1]) {
    panel(bed,'羊毛短流苏',319,3,(u,v,state)=>{
      const i=Math.round(319*u), bundle=Math.floor(i/2);
      const a=(bundle+.17+.36*(i%2)*(1-.53*v))/160;
      const p=throwCloth(a,edge,state), prev=throwCloth(a,edge? .975:.025,state);
      const dir=new THREE.Vector3(p[0]-prev[0],p[1]-prev[1],p[2]-prev[2]).normalize();
      const len=(.021+.005*Math.sin(bundle*8.36))*v;
      return [p[0]+dir.x*len,p[1]+dir.y*len-.003*v*v,p[2]+dir.z*len];
    },fringeMat,updates,true);
  }
  return { updates, mattress: caseMat };
}

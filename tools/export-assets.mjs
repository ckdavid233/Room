// Run after npm ci. Chromium is used only as an offline asset compiler. The
// shipped game loads the resulting GLB directly and has no browser dependency.
import { createServer } from 'vite';
import { spawn, spawnSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { existsSync } from 'node:fs';
import { copyFile, mkdir, mkdtemp, readFile, rename, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const output = path.join(root, 'native/assets');
const stage = await mkdtemp(path.join(tmpdir(), 'room-asset-'));
const token = randomUUID();
const endpoint = '/build/' + token;
let child;
let server;
let timer;

function findBrowser() {
  const paths = [
    process.env.ROOM_BROWSER,
    path.join(process.env.ProgramFiles || '', 'Google/Chrome/Application/chrome.exe'),
    path.join(process.env['ProgramFiles(x86)'] || '', 'Microsoft/Edge/Application/msedge.exe'),
    '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
    '/usr/bin/chromium', '/usr/bin/google-chrome', '/usr/bin/chromium-browser',
  ];
  const binary = paths.find(p => p && existsSync(p));
  if (!binary) throw new Error('Set ROOM_BROWSER to a local Chromium executable to compile the assets.');
  return binary;
}

function validate(glb, meta) {
  if (glb.toString('ascii', 0, 4) !== 'glTF' || glb.readUInt32LE(4) !== 2 ||
      glb.readUInt32LE(8) !== glb.length) throw new Error('Incomplete GLB.');
  const doc = JSON.parse(glb.toString('utf8', 20, 20 + glb.readUInt32LE(12)));
  const meshes = new Map(doc.nodes.filter(n => n.mesh !== undefined).map(n => [n.name, n]));
  for (const [type, targets] of Object.entries(meta.targets)) {
    if (!targets.length || targets.some(n => !meshes.has(n))) throw new Error('Missing mesh for ' + type);
  }
  if (!meshes.has(meta.screen) || !doc.nodes.some(n => n.name === meta.recordPivot) ||
      meta.lampEmissive.length !== 2) throw new Error('Missing interactive components.');
  for (const name of ['bed', 'blinds', 'chair']) {
    const anim = doc.animations?.find(a => a.name === name);
    if (!anim || !anim.channels.length) throw new Error('Missing animation ' + name);
    if (name === 'bed' && !anim.channels.every(ch => ch.target.path === 'weights')) {
      throw new Error('Bedding animation must contain blend shapes.');
    }
  }
  if (!doc.images?.length || doc.images.some(image => image.bufferView === undefined)) {
    throw new Error('Room textures were not embedded.');
  }
  return {
    meshes: meshes.size, textures: doc.images.length, sizeMiB: (glb.length / 1048576).toFixed(1),
    clips: doc.animations.map(anim => [anim.name, anim.channels.length]),
  };
}

try {
  const binary = findBrowser();
  let finish, fail;
  const result = new Promise((resolve, reject) => {finish = resolve; fail = reject;});
  result.catch(() => {}); // The timer or child can reject before Vite has started listening.
  const plugin = {
    name: 'room-native-asset-compiler',
    configureServer(vite) {
      vite.middlewares.use(async (req, res, next) => {
        if (!req.url?.startsWith(endpoint)) return next();
        try {
          if (req.method === 'GET' && req.url === endpoint) {
            res.setHeader('Content-Type', 'text/html; charset=utf-8');
            res.end(`<!doctype html><meta charset="utf-8"><script type="module">
              const back = async (kind, body) => {
                const response = await fetch(location.pathname + '/' + kind, {method:'POST', body});
                if (!response.ok) throw Error('Compiler transport ' + response.status);
              };
              try {
                const {buildAsset} = await import('/tools/asset-scene.js');
                const {buffer, meta} = await buildAsset();
                await back('meta', JSON.stringify(meta));
                await back('glb', buffer);
              } catch (error) { await back('error', error.stack || String(error)); }
            </script>`);
            return;
          }
          if (req.method !== 'POST') return next();
          const chunks = [];
          for await (const data of req) chunks.push(data);
          const body = Buffer.concat(chunks);
          const kind = req.url.slice(endpoint.length + 1);
          if (kind === 'meta') await writeFile(path.join(stage, 'meta.json'), body);
          if (kind === 'glb') await writeFile(path.join(stage, 'room.glb'), body);
          res.end('OK');
          if (kind === 'glb') finish();
          if (kind === 'error') fail(new Error(body.toString()));
        } catch (error) {
          res.statusCode = 500;
          res.end('Compiler error');
          fail(error);
        }
      });
    },
  };
  server = await createServer({ root, configFile: false, logLevel: 'error', plugins: [plugin],
    server: { host: '127.0.0.1', port: 0, hmr: false }, optimizeDeps: { include: ['three'] } });
  await server.listen();
  const port = server.httpServer.address().port;
  child = spawn(binary, [
    '--headless=new', '--disable-gpu', '--disable-extensions', '--no-first-run',
    '--disable-background-networking', '--disable-default-apps', '--no-default-browser-check',
    '--user-data-dir=' + path.join(stage, 'profile'), 'http://127.0.0.1:' + port + endpoint,
  ], { windowsHide: true, stdio: 'ignore' });
  child.on('error', fail);
  child.on('exit', code => fail(new Error('Asset compiler exited ' + code)));
  timer = setTimeout(() => fail(new Error('Asset compilation exceeded 180 seconds.')), 180000);
  await result;
  const glb = await readFile(path.join(stage, 'room.glb'));
  const meta = JSON.parse(await readFile(path.join(stage, 'meta.json'), 'utf8'));
  const stats = validate(glb, meta);
  await mkdir(output, {recursive: true});
  const glbTemp = path.join(output, 'room.glb-' + token);
  const metaTemp = path.join(output, 'room_meta.json-' + token);
  await writeFile(glbTemp, glb);
  await writeFile(metaTemp, JSON.stringify(meta, null, 2) + '\n');
  await rename(glbTemp, path.join(output, 'room.glb'));
  await rename(metaTemp, path.join(output, 'room_meta.json'));
  const rig = spawnSync('python', [path.join(root, 'tools', 'rig_duvet.py'), path.join(output, 'room.glb')], { stdio: 'inherit' });
  if (rig.error || rig.status !== 0) throw rig.error || new Error('Duvet rig export failed.');
  await copyFile(path.join(root, 'public/textures/autumn-park.hdr'), path.join(output, 'autumn-park.hdr'));
  console.log('Native room', JSON.stringify(stats));
} finally {
  clearTimeout(timer);
  if (child && child.exitCode === null) {
    const stopped = new Promise(resolve => child.once('exit', resolve));
    child.kill();
    await stopped;
  }
  if (server) await server.close();
  if (path.dirname(path.resolve(stage)) === path.resolve(tmpdir()) && path.basename(stage).startsWith('room-asset-')) {
    await rm(stage, {recursive: true, force: true, maxRetries: 4, retryDelay: 120}).catch(() => {});
  }
}

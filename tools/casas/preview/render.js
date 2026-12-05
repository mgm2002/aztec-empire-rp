// Vistas previas de la casa con three.js en Chromium (Playwright).
// Uso: node tools/casas/preview/render.js <carpeta con node_modules/three> <carpeta de salida>
// Lee casa.json (lo escribe generate.py). Solo para mirar: no es parte del juego.
const path = require('path');
const fs = require('fs');
const { chromium } = require('playwright');

const threeDir = process.argv[2];
const outDir = process.argv[3] || __dirname;
const data = fs.readFileSync(path.join(__dirname, 'casa.json'), 'utf8');
const three = fs.readFileSync(path.join(threeDir, 'node_modules/three/build/three.module.min.js'), 'utf8');

const VIEWS = [
  // nombre, posición de cámara, objetivo, campo de visión
  ['vista_frente', [62, 46, -78], [-2, 3, -2], 40],
  ['vista_patio', [-26, 36, -46], [1, 3, -2], 42],
  ['vista_arriba', [0, 120, -0.01], [-3, 0, 0], 40],
  ['vista_granero', [-70, 30, -30], [-20, 4, -8], 36],
  ['vista_cerca', [4, 9, -36], [0, 3, -4], 52],
];
const DETALLE = process.env.DETALLE || 'Alto';

const page = `<!doctype html><html><body style="margin:0;background:#9cc6e6">
<script type="module">
import * as THREE from './three.js';
Object.assign(globalThis, THREE);
const data = ${data};
const DETALLE = ${JSON.stringify(DETALLE)};
const W = 1400, H = 900;
const renderer = new WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
renderer.setSize(W, H);
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = PCFSoftShadowMap;
renderer.outputColorSpace = SRGBColorSpace;
document.body.appendChild(renderer.domElement);
const scene = new Scene();
scene.background = new Color(0x9cc6e6);
scene.fog = new Fog(0x9cc6e6, 180, 400);
scene.add(new HemisphereLight(0xdfeeff, 0x6b5a40, 1.3));
const sun = new DirectionalLight(0xfff1dc, 2.6);
sun.position.set(-60, 90, -45);
sun.castShadow = true;
sun.shadow.mapSize.set(4096, 4096);
const sc = sun.shadow.camera; sc.left = -70; sc.right = 70; sc.top = 70; sc.bottom = -70; sc.far = 300;
sun.shadow.bias = -0.0004;
scene.add(sun);
// suelo de chinampa
const ground = new Mesh(new PlaneGeometry(600, 600), new MeshStandardMaterial({ color: 0x5e8a3e, roughness: 1 }));
ground.rotation.x = -Math.PI / 2; ground.receiveShadow = true; scene.add(ground);

function wedgeGeom(sx, sy, sz) {
  const x = sx / 2, y = sy / 2, z = sz / 2;
  const v = [
    [-x,-y,-z],[x,-y,-z],[x,-y,z],[-x,-y,z], // base 0..3
    [-x,y,z],[x,y,z],                          // arista alta 4,5
  ];
  const tris = [[0,2,1],[0,3,2], [3,5,2],[3,4,5], [0,1,5],[0,5,4], [0,4,3], [1,2,5]];
  const pos = [];
  for (const t of tris) for (const i of [t[0], t[2], t[1]]) pos.push(...v[i]);
  const g = new BufferGeometry();
  g.setAttribute('position', new Float32BufferAttribute(pos, 3));
  g.computeVertexNormals();
  return g;
}
const mats = {};
function material(color, matName, flags) {
  const key = color + matName;
  if (!mats[key]) {
    const c = data.colors[color];
    const rough = { Smooth: 0.45, Fabric: 0.95, Grass: 1 }[matName] ?? 0.88;
    mats[key] = new MeshStandardMaterial({ color: new Color(\`rgb(\${c[0]},\${c[1]},\${c[2]})\`), roughness: rough });
  }
  return mats[key];
}
let n = 0;
for (const p of data.parts) {
  if (p.flags.includes('i')) continue;
  if (DETALLE === 'Bajo' && p.flags.includes('d')) continue;
  const [sx, sy, sz] = p.size;
  let geom;
  if (p.cls === 'WedgePart') geom = wedgeGeom(sx, sy, sz);
  else if (p.shape === 'Cylinder') { geom = new CylinderGeometry(sy / 2, sy / 2, sx, 20); geom.rotateZ(Math.PI / 2); }
  else if (p.shape === 'Ball') geom = new SphereGeometry(Math.min(sx, sy, sz) / 2, 20, 14);
  else geom = new BoxGeometry(sx, sy, sz);
  const m = new Mesh(geom, material(p.color, p.mat, p.flags));
  m.position.set(...p.pos);
  m.rotation.set(p.rot[0], p.rot[1], p.rot[2], 'XYZ');
  m.castShadow = !p.flags.includes('s');
  m.receiveShadow = true;
  scene.add(m);
  n++;
}
if (p_fire()) {}
function p_fire() {
  const f = data.parts.find(p => p.flags.includes('f'));
  if (!f) return false;
  const glow = new Mesh(new ConeGeometry(0.7, 1.8, 10), new MeshBasicMaterial({ color: 0xff8a2a }));
  glow.position.set(f.pos[0], f.pos[1] + 1.0, f.pos[2]); scene.add(glow);
  return true;
}
// personaje de referencia (~5 studs) solo para la escala
function dummy(x, z, y0) {
  const body = new MeshStandardMaterial({ color: 0xf2f0ea, roughness: 0.9 });
  const skin = new MeshStandardMaterial({ color: 0xb07850, roughness: 0.8 });
  const parts = [[2, 2, 1, 0, 3.0, 0, body], [1.2, 1.2, 1.2, 0, 4.6, 0, skin], [0.9, 2, 0.9, -0.5, 1.0, 0, body], [0.9, 2, 0.9, 0.5, 1.0, 0, body], [0.8, 2, 0.8, -1.4, 3.0, 0, skin], [0.8, 2, 0.8, 1.4, 3.0, 0, skin]];
  for (const [a, b, c, dx, dy, dz, mm] of parts) {
    const m = new Mesh(new BoxGeometry(a, b, c), mm); m.position.set(x + dx, y0 + dy, z + dz); m.castShadow = true; scene.add(m);
  }
}
dummy(-4, -12, 2.15);
dummy(12, -26.5, 0);
window.render = (cam, target, fov) => {
  const camera = new PerspectiveCamera(fov, W / H, 0.5, 1000);
  camera.position.set(...cam); camera.lookAt(...target);
  renderer.render(scene, camera);
  return n;
};
window.ready = true;
</script></body></html>`;

(async () => {
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const pg = await browser.newPage({ viewport: { width: 1400, height: 900 }, deviceScaleFactor: Number(process.env.ESCALA || 1) });
  pg.on('console', m => console.log('page:', m.text()));
  pg.on('pageerror', e => console.log('error:', e.message));
  await pg.route('http://casa.local/**', route => {
    const u = route.request().url();
    if (u.endsWith('/three.js')) return route.fulfill({ body: three, contentType: 'text/javascript' });
    return route.fulfill({ body: page, contentType: 'text/html' });
  });
  await pg.goto('http://casa.local/index.html');
  await pg.waitForFunction('window.ready === true', null, { timeout: 60000 });
  for (const [name, cam, target, fov] of VIEWS) {
    const n = await pg.evaluate(([c, t, f]) => window.render(c, t, f), [cam, target, fov]);
    const file = path.join(outDir, `${name}${DETALLE === 'Bajo' ? '_bajo' : ''}.png`);
    await pg.locator('canvas').screenshot({ path: file });
    console.log(file, n, 'piezas');
  }
  await browser.close();
})();

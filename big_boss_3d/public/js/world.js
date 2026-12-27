import * as THREE from '../vendor/three.module.min.js';
import { createPbrTextures } from './textures.js';

export const MAP_HALF = 64;

export function buildWorld(scene) {
  const tex = createPbrTextures();
  const colliders = [];
  const ramps = [];
  const minimapRects = [];
  const pickupMeshes = new Map();
  let waterMesh = null;
  let grassInst = null;
  let grassDummy = new THREE.Object3D();
  let grassSeeds = [];
  let flagMesh = null;
  let smokePuffs = [];
  let dustPoints = null;

  // --- Custom GLSL Sky Dome with Drifting Clouds & Golden Sun Corona ---
  const skyUniforms = {
    uTime: { value: 0 },
    topColor: { value: new THREE.Color(0x2d6cb5) },
    midColor: { value: new THREE.Color(0x9fc2de) },
    horizonColor: { value: new THREE.Color(0xf6d8ac) },
    sunDir: { value: new THREE.Vector3(0.54, 0.44, -0.71).normalize() },
  };
  const skyMat = new THREE.ShaderMaterial({
    side: THREE.BackSide,
    depthWrite: false,
    uniforms: skyUniforms,
    vertexShader: `
      varying vec3 vWorldDir;
      void main() {
        vec4 wp = modelMatrix * vec4(position, 1.0);
        vWorldDir = normalize(wp.xyz);
        gl_Position = projectionMatrix * viewMatrix * wp;
      }
    `,
    fragmentShader: `
      uniform float uTime;
      uniform vec3 topColor;
      uniform vec3 midColor;
      uniform vec3 horizonColor;
      uniform vec3 sunDir;
      varying vec3 vWorldDir;

      float hash(vec2 p) {
        return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
      }
      float noise(vec2 p) {
        vec2 i = floor(p);
        vec2 f = fract(p);
        f = f * f * (3.0 - 2.0 * f);
        float a = hash(i);
        float b = hash(i + vec2(1.0, 0.0));
        float c = hash(i + vec2(0.0, 1.0));
        float d = hash(i + vec2(1.0, 1.0));
        return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
      }
      float fbm(vec2 p) {
        float v = 0.0;
        float a = 0.5;
        for (int i = 0; i < 4; i++) {
          v += a * noise(p);
          p *= 2.03;
          a *= 0.5;
        }
        return v;
      }

      void main() {
        vec3 d = normalize(vWorldDir);
        float h = clamp(d.y, 0.0, 1.0);
        vec3 col = mix(horizonColor, midColor, smoothstep(0.0, 0.24, h));
        col = mix(col, topColor, smoothstep(0.22, 0.78, h));

        // Drifting golden-hour cumulus clouds
        if (d.y > 0.04) {
          vec2 uv = d.xz / (d.y + 0.22) * 1.45 + vec2(uTime * 0.012, uTime * 0.005);
          float cl = fbm(uv);
          float mask = smoothstep(0.46, 0.76, cl) * smoothstep(0.04, 0.22, d.y);
          vec3 cloudCol = mix(vec3(0.96, 0.90, 0.80), vec3(1.0, 0.98, 0.95), smoothstep(0.55, 0.8, cl));
          col = mix(col, cloudCol, mask * 0.68);
        }

        // Sun glow & crisp disc
        float sDot = max(0.0, dot(d, sunDir));
        col += vec3(1.0, 0.78, 0.42) * pow(sDot, 12.0) * 0.35;
        col += vec3(1.0, 0.93, 0.75) * pow(sDot, 180.0) * 0.9;
        col += vec3(1.0, 0.99, 0.92) * smoothstep(0.9986, 0.9994, sDot) * 2.2;

        gl_FragColor = vec4(col, 1.0);
      }
    `,
  });
  scene.add(new THREE.Mesh(new THREE.SphereGeometry(280, 32, 20), skyMat));

  // Warm atmospheric fog
  scene.fog = new THREE.FogExp2(0xe6d4b8, 0.0034);

  // --- Rich Multi-Light Rig (Sun + Hemisphere + Cool Fill + Warm Bounce) ---
  const hemi = new THREE.HemisphereLight(0xeef6ff, 0x7c7052, 1.25);
  hemi.position.set(0, 80, 0);
  scene.add(hemi);

  const sun = new THREE.DirectionalLight(0xffebd0, 2.25);
  sun.position.set(66, 72, -52);
  sun.castShadow = true;
  sun.shadow.mapSize.set(2048, 2048);
  sun.shadow.camera.near = 10;
  sun.shadow.camera.far = 230;
  const sc = 80;
  sun.shadow.camera.left = -sc;
  sun.shadow.camera.right = sc;
  sun.shadow.camera.top = sc;
  sun.shadow.camera.bottom = -sc;
  sun.shadow.bias = -0.00045;
  sun.shadow.normalBias = 0.03;
  scene.add(sun);

  const fill = new THREE.DirectionalLight(0xc2ddff, 0.72);
  fill.position.set(-60, 38, 62);
  scene.add(fill);

  // --- PBR Terrain & Distant Hills ---
  const ground = new THREE.Mesh(
    new THREE.PlaneGeometry(360, 360),
    new THREE.MeshStandardMaterial({
      map: tex.grass.map,
      bumpMap: tex.grass.bumpMap,
      bumpScale: 0.14,
      roughness: 0.94,
      metalness: 0.0,
    })
  );
  ground.rotation.x = -Math.PI / 2;
  ground.receiveShadow = true;
  scene.add(ground);

  const hillMat = new THREE.MeshStandardMaterial({ color: 0x4f6138, roughness: 0.98 });
  const hills = [
    [-112, -108, 62, 24], [0, -128, 76, 29], [118, -104, 58, 22],
    [-132, -4, 54, 21], [134, 8, 58, 24],
    [-110, 114, 62, 22], [10, 132, 72, 26], [120, 110, 58, 22],
  ];
  for (const [hx, hz, hr, hh] of hills) {
    const hill = new THREE.Mesh(new THREE.SphereGeometry(hr, 20, 14), hillMat);
    hill.scale.set(1.25, hh / hr, 1.0);
    hill.position.set(hx, -hh * 0.14, hz);
    scene.add(hill);
  }

  // Asphalt compound roads with yellow lane stripes
  const roadMat = new THREE.MeshStandardMaterial({
    map: tex.asphalt.map,
    bumpMap: tex.asphalt.bumpMap,
    bumpScale: 0.08,
    roughness: 0.88,
  });
  const roadNS = new THREE.Mesh(new THREE.PlaneGeometry(8.8, 114), roadMat);
  roadNS.rotation.x = -Math.PI / 2;
  roadNS.position.set(0, 0.025, 6);
  roadNS.receiveShadow = true;
  scene.add(roadNS);

  const roadEW = new THREE.Mesh(new THREE.PlaneGeometry(118, 8.0), roadMat);
  roadEW.rotation.x = -Math.PI / 2;
  roadEW.rotation.z = Math.PI / 2;
  roadEW.position.set(0, 0.03, 8);
  roadEW.receiveShadow = true;
  scene.add(roadEW);

  // Shared PBR Materials
  const concreteMat = new THREE.MeshStandardMaterial({
    map: tex.concrete.map,
    bumpMap: tex.concrete.bumpMap,
    bumpScale: 0.09,
    roughness: 0.86,
  });
  const wallMat = new THREE.MeshStandardMaterial({ color: 0xe2d8c5, roughness: 0.78 });
  const brickMat = new THREE.MeshStandardMaterial({
    map: tex.brick.map,
    bumpMap: tex.brick.bumpMap,
    bumpScale: 0.1,
    roughness: 0.88,
  });
  const darkTrimMat = new THREE.MeshStandardMaterial({ color: 0x22252a, roughness: 0.55, metalness: 0.4 });
  const crateMat = new THREE.MeshStandardMaterial({
    map: tex.crate.map,
    bumpMap: tex.crate.bumpMap,
    bumpScale: 0.12,
    roughness: 0.76,
  });
  const sandbagMat = new THREE.MeshStandardMaterial({
    map: tex.sandbag.map,
    bumpMap: tex.sandbag.bumpMap,
    bumpScale: 0.15,
    roughness: 0.96,
  });
  const tileMat = new THREE.MeshStandardMaterial({
    map: tex.tile.map,
    bumpMap: tex.tile.bumpMap,
    bumpScale: 0.04,
    roughness: 0.36,
    metalness: 0.08,
  });
  const deckMat = new THREE.MeshStandardMaterial({
    map: tex.woodDeck.map,
    bumpMap: tex.woodDeck.bumpMap,
    bumpScale: 0.08,
    roughness: 0.65,
  });
  const metalMat = new THREE.MeshStandardMaterial({ color: 0x3b424c, roughness: 0.34, metalness: 0.82 });
  const goldMat = new THREE.MeshStandardMaterial({
    color: 0xf59e0b,
    roughness: 0.22,
    metalness: 0.88,
    emissive: 0x3b1d04,
    emissiveIntensity: 0.4,
  });
  const glassMat = new THREE.MeshPhysicalMaterial({
    color: 0x7dd3fc,
    roughness: 0.08,
    metalness: 0.65,
    transmission: 0.15,
    transparent: true,
    opacity: 0.86,
  });
  const warmGlowMat = new THREE.MeshBasicMaterial({ color: 0xffd993 });

  const addBox = (x, y, z, w, h, d, mat, opts = {}) => {
    const mesh = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), mat);
    mesh.position.set(x, y, z);
    mesh.castShadow = opts.castShadow !== false;
    mesh.receiveShadow = opts.receiveShadow !== false;
    scene.add(mesh);
    if (opts.collide !== false) {
      colliders.push({ x, z, hw: w / 2, hd: d / 2, minY: y - h / 2, maxY: y + h / 2, kind: opts.kind || 'solid' });
    }
    if (opts.map) {
      minimapRects.push({ x, z, w, d, color: opts.mapColor || '#9ca3af' });
    }
    return mesh;
  };

  // --- 1. HERO TWO-STORY BIG BOSS VILLA (North Landmark) ---
  const houseZ = -48;
  // Grand raised marble terrace + front steps
  const porch = new THREE.Mesh(new THREE.BoxGeometry(46, 0.36, 22), tileMat);
  porch.position.set(0, 0.18, houseZ + 8);
  porch.receiveShadow = true;
  scene.add(porch);
  minimapRects.push({ x: 0, z: houseZ + 1, w: 44, d: 18, color: '#e2e8f0' });

  // First & second floor villa volumes
  addBox(0, 3.6, houseZ - 3.5, 42, 7.2, 13, wallMat);
  addBox(0, 8.8, houseZ - 4.0, 36, 4.2, 11.5, brickMat, { collide: false });
  // Mid slab overhang & balcony parapet
  addBox(0, 7.0, houseZ + 1.4, 45, 0.55, 22, darkTrimMat, { collide: false });
  addBox(0, 7.9, houseZ + 10.6, 36, 1.15, 0.25, glassMat, { collide: false });
  // Gold balcony rail trim
  addBox(0, 8.5, houseZ + 10.6, 36.2, 0.14, 0.32, goldMat, { collide: false });
  // Top roof fascia
  addBox(0, 11.1, houseZ - 3.0, 39, 0.75, 14.5, darkTrimMat, { collide: false });

  // Glowing BIG BOSS HOUSE Marquee (1024x512 crisp art)
  const eyeBoard = new THREE.Mesh(
    new THREE.BoxGeometry(16, 8.0, 0.7),
    new THREE.MeshStandardMaterial({
      map: tex.eyeSign,
      roughness: 0.2,
      metalness: 0.3,
      emissive: 0x5c360c,
      emissiveIntensity: 0.55,
    })
  );
  eyeBoard.position.set(0, 15.2, houseZ + 3.4);
  eyeBoard.castShadow = true;
  scene.add(eyeBoard);
  addBox(-6.4, 11.6, houseZ + 3.2, 0.45, 2.2, 0.45, goldMat, { collide: false });
  addBox(6.4, 11.6, houseZ + 3.2, 0.45, 2.2, 0.45, goldMat, { collide: false });

  // Confession Room glowing red-velvet double doors + gold arch frame
  addBox(0, 2.8, houseZ + 3.18, 6.2, 5.2, 0.55, goldMat, { collide: false });
  const doorGlow = new THREE.Mesh(
    new THREE.BoxGeometry(4.6, 4.4, 0.65),
    new THREE.MeshStandardMaterial({ color: 0xb91c1c, emissive: 0x991b1b, emissiveIntensity: 0.9, roughness: 0.28 })
  );
  doorGlow.position.set(0, 2.45, houseZ + 3.24);
  scene.add(doorGlow);
  // Warm interior spill light in front of Confession Room
  const doorLight = new THREE.PointLight(0xff6b57, 2.2, 16);
  doorLight.position.set(0, 3.0, houseZ + 5.2);
  scene.add(doorLight);

  // Lower & upper reflective glass windows + warm interior sconces
  for (const wx of [-15, -9, 9, 15]) {
    const win = new THREE.Mesh(new THREE.BoxGeometry(4.0, 3.3, 0.35), glassMat);
    win.position.set(wx, 3.8, houseZ + 3.12);
    scene.add(win);
    const frame = new THREE.Mesh(new THREE.BoxGeometry(4.25, 3.55, 0.18), darkTrimMat);
    frame.position.set(wx, 3.8, houseZ + 3.05);
    scene.add(frame);
  }
  for (const wx of [-12, -5.5, 5.5, 12]) {
    const uWin = new THREE.Mesh(new THREE.BoxGeometry(4.2, 2.4, 0.32), glassMat);
    uWin.position.set(wx, 9.0, houseZ + 1.85);
    scene.add(uWin);
  }

  // Porch pillars (tactical cover!) with warm gold sconce globes
  for (const px of [-18.5, -9.2, 9.2, 18.5]) {
    addBox(px, 3.6, houseZ + 10.6, 1.3, 7.2, 1.3, concreteMat, { map: true, mapColor: '#94a3b8' });
    const sconce = new THREE.Mesh(new THREE.SphereGeometry(0.24, 10, 10), warmGlowMat);
    sconce.position.set(px, 4.9, houseZ + 11.4);
    scene.add(sconce);
  }
  // Rooftop satellite dish & AC units for realistic compound silhouette
  const dishPole = new THREE.Mesh(new THREE.CylinderGeometry(0.12, 0.12, 2.2, 8), metalMat);
  dishPole.position.set(-14, 12.2, houseZ - 2);
  scene.add(dishPole);
  const dish = new THREE.Mesh(
    new THREE.SphereGeometry(1.3, 14, 10, 0, Math.PI * 2, 0, Math.PI * 0.42),
    new THREE.MeshStandardMaterial({ color: 0xe2e8f0, side: THREE.DoubleSide, roughness: 0.4, metalness: 0.5 })
  );
  dish.position.set(-14, 13.4, houseZ - 1.8);
  dish.rotation.x = 1.1;
  scene.add(dish);
  addBox(12, 11.8, houseZ - 2, 2.6, 1.1, 1.8, metalMat, { collide: false });
  addBox(15.2, 11.8, houseZ - 2, 2.2, 1.1, 1.6, metalMat, { collide: false });

  // Low planters beside porch steps with shrubs
  for (const px of [-12, 12]) {
    addBox(px, 0.72, houseZ + 15.2, 6.4, 1.44, 1.8, brickMat, { map: true, mapColor: '#9ca3af' });
    for (const ox of [-2, 0, 2]) {
      const sh = new THREE.Mesh(new THREE.DodecahedronGeometry(0.85, 1), new THREE.MeshStandardMaterial({ color: 0x3b602f, roughness: 0.92 }));
      sh.scale.set(1.1, 0.75, 0.9);
      sh.position.set(px + ox, 1.7, houseZ + 15.2);
      sh.castShadow = true;
      scene.add(sh);
    }
  }

  // --- 2. CENTRAL GARDEN TASK ARENA + FESTOON STRING LIGHTS ---
  const ringDeck = new THREE.Mesh(new THREE.CylinderGeometry(13.8, 14.6, 0.34, 48), tileMat);
  ringDeck.position.set(0, 0.17, 8);
  ringDeck.receiveShadow = true;
  scene.add(ringDeck);

  const goldTrim = new THREE.Mesh(
    new THREE.RingGeometry(4.2, 5.1, 48),
    new THREE.MeshBasicMaterial({ color: 0xf59e0b, side: THREE.DoubleSide })
  );
  goldTrim.rotation.x = -Math.PI / 2;
  goldTrim.position.set(0, 0.36, 8);
  scene.add(goldTrim);

  // Subtle brass outer ring
  const outerTrim = new THREE.Mesh(
    new THREE.RingGeometry(13.2, 13.7, 48),
    new THREE.MeshBasicMaterial({ color: 0xd97706, side: THREE.DoubleSide })
  );
  outerTrim.rotation.x = -Math.PI / 2;
  outerTrim.position.set(0, 0.355, 8);
  scene.add(outerTrim);

  // Tactical sandbag barricades around Garden Task Ring
  for (const c of [
    { x: 0, z: -2.5, w: 6.4, d: 1.3 },
    { x: 0, z: 18.5, w: 6.4, d: 1.3 },
    { x: -10.8, z: 8, w: 1.3, d: 6.4 },
    { x: 10.8, z: 8, w: 1.3, d: 6.4 },
  ]) {
    addBox(c.x, 0.72, c.z, c.w, 1.44, c.d, sandbagMat, { map: true, mapColor: '#b5a27a' });
  }
  minimapRects.push({ x: 0, z: 8, w: 22, d: 22, color: '#cbd5e1', circle: true });

  // Festive Edison string light poles framing the Garden Arena
  const poleCoords = [[-13.2, -5.2], [13.2, -5.2], [13.2, 21.2], [-13.2, 21.2]];
  for (const [px, pz] of poleCoords) {
    const p = new THREE.Mesh(new THREE.CylinderGeometry(0.12, 0.16, 6.2, 8), metalMat);
    p.position.set(px, 3.1, pz);
    p.castShadow = true;
    scene.add(p);
  }
  for (let i = 0; i < 4; i++) {
    const a = poleCoords[i];
    const b = poleCoords[(i + 1) % 4];
    const pts = [];
    for (let s = 0; s <= 12; s++) {
      const t = s / 12;
      const sx = a[0] + (b[0] - a[0]) * t;
      const sz = a[1] + (b[1] - a[1]) * t;
      const sag = Math.sin(t * Math.PI) * 1.15;
      pts.push(new THREE.Vector3(sx, 6.0 - sag, sz));
      if (s > 0 && s < 12 && s % 2 === 0) {
        const bulb = new THREE.Mesh(new THREE.SphereGeometry(0.14, 8, 8), warmGlowMat);
        bulb.position.set(sx, 5.92 - sag, sz);
        scene.add(bulb);
      }
    }
    const wire = new THREE.Line(
      new THREE.BufferGeometry().setFromPoints(pts),
      new THREE.LineBasicMaterial({ color: 0x222222 })
    );
    scene.add(wire);
  }

  // --- 3. LUXURY SWIMMING POOL & TIMBER DECK (West) ---
  const poolX = -32;
  const poolZ = 2;
  const deck = new THREE.Mesh(new THREE.BoxGeometry(20, 0.24, 27), deckMat);
  deck.position.set(poolX, 0.12, poolZ);
  deck.receiveShadow = true;
  scene.add(deck);
  minimapRects.push({ x: poolX, z: poolZ, w: 11, d: 18, color: '#38bdf8' });

  waterMesh = new THREE.Mesh(
    new THREE.PlaneGeometry(11.0, 18.0, 16, 16),
    new THREE.MeshStandardMaterial({
      map: tex.water,
      roughness: 0.08,
      metalness: 0.35,
      transparent: true,
      opacity: 0.9,
      emissive: 0x064e63,
      emissiveIntensity: 0.25,
    })
  );
  waterMesh.rotation.x = -Math.PI / 2;
  waterMesh.position.set(poolX, 0.29, poolZ);
  scene.add(waterMesh);

  // Pool tiled rim coping
  addBox(poolX - 5.8, 0.42, poolZ, 0.7, 0.45, 19.0, tileMat, { collide: false });
  addBox(poolX + 5.8, 0.42, poolZ, 0.7, 0.45, 19.0, tileMat, { collide: false });
  addBox(poolX, 0.42, poolZ - 9.2, 12.2, 0.45, 0.7, tileMat, { collide: false });
  addBox(poolX, 0.42, poolZ + 9.2, 12.2, 0.45, 0.7, tileMat, { collide: false });

  // Poolside loungers + colorful striped umbrellas
  for (const uz of [-5.8, 5.8]) {
    const ux = poolX - 8.2;
    const pole = new THREE.Mesh(new THREE.CylinderGeometry(0.09, 0.12, 3.8, 8), metalMat);
    pole.position.set(ux, 1.9, poolZ + uz);
    pole.castShadow = true;
    scene.add(pole);
    const canopy = new THREE.Mesh(
      new THREE.ConeGeometry(3.0, 1.1, 10),
      new THREE.MeshStandardMaterial({ color: uz < 0 ? 0xf59e0b : 0x0284c7, roughness: 0.72 })
    );
    canopy.position.set(ux, 3.75, poolZ + uz);
    canopy.castShadow = true;
    scene.add(canopy);
    // Wooden lounger chair
    addBox(ux + 0.6, 0.42, poolZ + uz + 1.8, 2.0, 0.24, 0.9, deckMat, { collide: false });
  }
  addBox(poolX + 9.6, 1.5, poolZ - 4, 1.15, 3.0, 9.6, concreteMat, { map: true, mapColor: '#94a3b8' });

  // --- 4. SNIPER WATCHTOWER WITH WAVING FLAG (East High-Ground) ---
  const twX = 34;
  const twZ = -2;
  for (const ox of [-4.2, 4.2]) {
    for (const oz of [-4.2, 4.2]) {
      addBox(twX + ox, 2.25, twZ + oz, 0.62, 4.5, 0.62, metalMat, { collide: false });
    }
  }
  const plat = addBox(twX, 4.15, twZ, 10.2, 0.42, 10.2, deckMat, { map: true, mapColor: '#b45309' });
  plat.receiveShadow = true;
  addBox(twX, 5.05, twZ - 4.85, 9.9, 1.35, 0.4, metalMat, { collide: false });
  addBox(twX - 4.85, 5.05, twZ, 0.4, 1.35, 9.9, metalMat, { collide: false });
  addBox(twX + 4.85, 5.05, twZ, 0.4, 1.35, 9.9, metalMat, { collide: false });
  // Sandbag sniper nest edge
  addBox(twX - 2.6, 4.9, twZ - 4.3, 3.4, 1.1, 0.85, sandbagMat, { collide: false });
  addBox(twX, 8.35, twZ, 10.9, 0.36, 10.9, darkTrimMat, { collide: false });
  for (const ox of [-4.6, 4.6]) {
    for (const oz of [-4.6, 4.6]) {
      addBox(twX + ox, 6.25, twZ + oz, 0.3, 3.9, 0.3, metalMat, { collide: false });
    }
  }
  // Waving Big Boss Banner Flag
  const flagPole = new THREE.Mesh(new THREE.CylinderGeometry(0.08, 0.1, 4.6, 8), goldMat);
  flagPole.position.set(twX + 4.6, 10.7, twZ - 4.6);
  scene.add(flagPole);
  const flagGeo = new THREE.PlaneGeometry(3.2, 1.8, 12, 4);
  flagMesh = new THREE.Mesh(
    flagGeo,
    new THREE.MeshStandardMaterial({ color: 0xf59e0b, emissive: 0x78350f, emissiveIntensity: 0.3, side: THREE.DoubleSide, roughness: 0.65 })
  );
  flagMesh.position.set(twX + 6.2, 12.0, twZ - 4.6);
  scene.add(flagMesh);

  // Walkable ramp
  const rampLen = Math.hypot(9.4, 4.35);
  const rampAngle = Math.atan2(4.35, 9.4);
  const rampMesh = new THREE.Mesh(new THREE.BoxGeometry(3.9, 0.32, rampLen), deckMat);
  rampMesh.position.set(twX, 2.15, twZ + 9.4);
  rampMesh.rotation.x = rampAngle;
  rampMesh.castShadow = true;
  rampMesh.receiveShadow = true;
  scene.add(rampMesh);
  ramps.push({
    minX: twX - 2.0,
    maxX: twX + 2.0,
    minZ: twZ + 4.5,
    maxZ: twZ + 14.2,
    zStart: twZ + 14.2,
    zEnd: twZ + 4.5,
    yStart: 0,
    yEnd: 4.35,
  });

  // --- 5. CORNER GYM & KITCHEN OUTPOSTS ---
  addBox(-44, 2.2, 52, 16, 4.4, 1.2, concreteMat, { map: true, mapColor: '#94a3b8' });
  addBox(-52, 2.2, 44, 1.2, 4.4, 16, concreteMat, { map: true, mapColor: '#94a3b8' });
  addBox(-46, 4.6, 46, 12, 0.35, 12, new THREE.MeshStandardMaterial({ color: 0x1e3a5f, roughness: 0.55 }), { collide: false });
  addBox(42, 1.9, 50, 14, 3.8, 1.2, concreteMat, { map: true, mapColor: '#94a3b8' });
  addBox(48, 1.9, 42, 1.2, 3.8, 16, concreteMat, { map: true, mapColor: '#94a3b8' });
  addBox(43, 4.1, 44, 12, 0.35, 12, new THREE.MeshStandardMaterial({ color: 0x9a3412, roughness: 0.6 }), { collide: false });

  // --- 6. TACTICAL SUPPLY CRATES, BARRELS & ROCKS ---
  const crateSpecs = [
    [-16, -20, 2.6, 2.4, 2.6], [-13.2, -20, 2.0, 1.8, 2.0],
    [16, -18, 2.6, 2.4, 2.6], [19, -15, 2.2, 2.0, 2.2],
    [-18, 22, 2.8, 2.3, 2.2], [17, 23, 2.6, 2.2, 2.6],
    [-46, -16, 3.0, 2.6, 2.6], [46, -24, 3.0, 2.6, 2.6],
    [10, -28, 2.4, 2.1, 2.4], [-8, 34, 3.0, 2.1, 2.0],
    [8, 36, 2.4, 2.0, 2.4], [26, 8, 2.2, 2.0, 2.2],
  ];
  for (const [cx, cz, cw, ch, cd] of crateSpecs) {
    addBox(cx, ch / 2, cz, cw, ch, cd, crateMat, { map: true, mapColor: '#b45309' });
  }

  const drumMat = new THREE.MeshStandardMaterial({ color: 0xb91c1c, roughness: 0.42, metalness: 0.55 });
  for (const [dx, dz] of [[-20, 2], [20, 18], [22, -16], [-18, -8], [40, 18], [-44, 18], [6, -18]]) {
    const drum = new THREE.Mesh(new THREE.CylinderGeometry(0.68, 0.68, 1.55, 18), drumMat);
    drum.position.set(dx, 0.78, dz);
    drum.castShadow = true;
    drum.receiveShadow = true;
    scene.add(drum);
    colliders.push({ x: dx, z: dz, hw: 0.75, hd: 0.75, minY: 0, maxY: 1.55, kind: 'drum' });
  }

  // Mossy rocks for organic open-world detail
  const rockMat = new THREE.MeshStandardMaterial({ color: 0x737067, roughness: 0.92, metalness: 0.04 });
  for (const [rx, rz, rs] of [[-26, 18, 1.1], [24, -24, 1.3], [-42, -32, 1.4], [48, 28, 1.2], [-14, -42, 0.95]]) {
    const rock = new THREE.Mesh(new THREE.DodecahedronGeometry(rs, 1), rockMat);
    rock.scale.set(1.3, 0.75, 1.05);
    rock.position.set(rx, rs * 0.4, rz);
    rock.castShadow = true;
    rock.receiveShadow = true;
    scene.add(rock);
  }

  // --- 7. PERIMETER COMPOUND WALLS ---
  const wallH = 5.6;
  const wallT = 2.0;
  const span = MAP_HALF * 2 + wallT;
  addBox(0, wallH / 2, -MAP_HALF, span, wallH, wallT, concreteMat, { map: true, mapColor: '#64748b' });
  addBox(0, wallH / 2, MAP_HALF, span, wallH, wallT, concreteMat, { map: true, mapColor: '#64748b' });
  addBox(-MAP_HALF, wallH / 2, 0, wallT, wallH, span, concreteMat, { map: true, mapColor: '#64748b' });
  addBox(MAP_HALF, wallH / 2, 0, wallT, wallH, span, concreteMat, { map: true, mapColor: '#64748b' });

  // --- 8. DETAILED TREES & BUSHES ---
  const trunkMat = new THREE.MeshStandardMaterial({ color: 0x4e3523, roughness: 0.95 });
  const folA = new THREE.MeshStandardMaterial({ color: 0x325228, roughness: 0.9 });
  const folB = new THREE.MeshStandardMaterial({ color: 0x466832, roughness: 0.88 });
  const folC = new THREE.MeshStandardMaterial({ color: 0x5c7d3c, roughness: 0.86 });

  const addTree = (tx, tz, scale = 1.0, inside = true) => {
    const g = new THREE.Group();
    const trunk = new THREE.Mesh(new THREE.CylinderGeometry(0.28 * scale, 0.48 * scale, 4.8 * scale, 10), trunkMat);
    trunk.position.y = 2.4 * scale;
    trunk.castShadow = true;
    g.add(trunk);
    const c1 = new THREE.Mesh(new THREE.ConeGeometry(2.9 * scale, 4.4 * scale, 11), folA);
    c1.position.y = 5.0 * scale;
    c1.castShadow = true;
    const c2 = new THREE.Mesh(new THREE.ConeGeometry(2.3 * scale, 3.8 * scale, 11), folB);
    c2.position.y = 7.0 * scale;
    c2.castShadow = true;
    const c3 = new THREE.Mesh(new THREE.ConeGeometry(1.55 * scale, 2.9 * scale, 11), folC);
    c3.position.y = 8.9 * scale;
    c3.castShadow = true;
    g.add(c1, c2, c3);
    g.position.set(tx, 0, tz);
    scene.add(g);
    if (inside) colliders.push({ x: tx, z: tz, hw: 0.65 * scale, hd: 0.65 * scale, minY: 0, maxY: 6 * scale, kind: 'tree' });
  };

  for (const [x, z, s] of [
    [-52, -40, 1.2], [-52, -8, 1.05], [-54, 24, 1.25], [-24, 52, 1.1],
    [52, -40, 1.2], [54, -8, 1.0], [52, 24, 1.18], [22, 52, 1.08],
    [-26, -34, 0.96], [28, -32, 0.98], [46, 44, 1.12], [-48, 48, 1.05],
  ]) addTree(x, z, s, true);

  for (let i = 0; i < 40; i++) {
    const a = (i / 40) * Math.PI * 2;
    const dist = 78 + (i % 3) * 14;
    addTree(Math.cos(a) * dist, Math.sin(a) * dist, 1.35 + (i % 4) * 0.28, false);
  }

  for (const [bx, bz] of [[-12, -10], [12, -10], [-14, 18], [14, 18], [-22, -24], [22, 28], [-40, -28], [42, -30]]) {
    const b = new THREE.Mesh(new THREE.DodecahedronGeometry(1.45, 2), folB);
    b.scale.set(1.25, 0.72, 1.15);
    b.position.set(bx, 0.68, bz);
    b.castShadow = true;
    b.receiveShadow = true;
    scene.add(b);
  }

  // --- 9. INSTANCED 3D SWAYING GRASS BLADES ---
  const GRASS_COUNT = 1200;
  const bladeGeo = new THREE.ConeGeometry(0.11, 0.58, 3);
  bladeGeo.translate(0, 0.29, 0);
  const bladeMat = new THREE.MeshStandardMaterial({
    color: 0x6b8842,
    roughness: 0.9,
    flatShading: true,
  });
  grassInst = new THREE.InstancedMesh(bladeGeo, bladeMat, GRASS_COUNT);
  let placed = 0;
  let attempts = 0;
  while (placed < GRASS_COUNT && attempts < 4500) {
    attempts++;
    const gx = (Math.random() - 0.5) * 116;
    const gz = (Math.random() - 0.5) * 116;
    // Skip roads, pool, central deck & house porch
    if (Math.abs(gx) < 5.2 || Math.abs(gz - 8) < 4.8) continue;
    if (gz < -32 && Math.abs(gx) < 26) continue;
    if (Math.hypot(gx, gz - 8) < 15.2) continue;
    if (gx > -43 && gx < -21 && gz > -12 && gz < 16) continue;
    if (gx > 28 && gx < 41 && gz > -8 && gz < 15) continue;

    const scG = 0.7 + Math.random() * 1.15;
    const yawG = Math.random() * Math.PI * 2;
    grassSeeds.push({ x: gx, z: gz, s: scG, yaw: yawG, phase: Math.random() * Math.PI * 2 });
    grassDummy.position.set(gx, 0, gz);
    grassDummy.scale.set(scG, scG, scG);
    grassDummy.rotation.set(0, yawG, 0);
    grassDummy.updateMatrix();
    grassInst.setMatrixAt(placed, grassDummy.matrix);
    placed++;
  }
  grassInst.count = placed;
  grassInst.instanceMatrix.needsUpdate = true;
  scene.add(grassInst);

  // --- 10. FLOATING GOLDEN DUST MOTES IN SUNLIGHT ---
  const moteCount = 160;
  const motePos = new Float32Array(moteCount * 3);
  for (let i = 0; i < moteCount; i++) {
    motePos[i * 3] = (Math.random() - 0.5) * 90;
    motePos[i * 3 + 1] = 1.0 + Math.random() * 12;
    motePos[i * 3 + 2] = (Math.random() - 0.5) * 90;
  }
  const moteGeo = new THREE.BufferGeometry();
  moteGeo.setAttribute('position', new THREE.BufferAttribute(motePos, 3));
  dustPoints = new THREE.Points(
    moteGeo,
    new THREE.PointsMaterial({ color: 0xffe8a3, size: 0.16, transparent: true, opacity: 0.55, depthWrite: false })
  );
  scene.add(dustPoints);

  // --- 11. GLOWING BLUE EVICTION ZONE (CUSTOM SHADER) ---
  const zoneUniforms = { uTime: { value: 0 } };
  const zoneMat = new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    side: THREE.DoubleSide,
    uniforms: zoneUniforms,
    vertexShader: `
      varying vec2 vUv;
      void main() {
        vUv = uv;
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
      }
    `,
    fragmentShader: `
      uniform float uTime;
      varying vec2 vUv;
      void main() {
        float wave = sin(vUv.x * 160.0 + uTime * 2.4) * 0.5 + 0.5;
        float grid = step(0.92, fract(vUv.x * 64.0)) + step(0.92, fract(vUv.y * 12.0 - uTime * 0.35));
        float fade = smoothstep(1.0, 0.0, vUv.y);
        vec3 col = mix(vec3(0.05, 0.62, 0.96), vec3(0.55, 0.9, 1.0), clamp(grid, 0.0, 1.0));
        float alpha = (0.14 + wave * 0.08 + grid * 0.22) * (0.35 + fade * 0.65);
        gl_FragColor = vec4(col, alpha);
      }
    `,
  });
  const zoneWall = new THREE.Mesh(new THREE.CylinderGeometry(1, 1, 42, 72, 1, true), zoneMat);
  zoneWall.position.set(0, 21, 0);
  zoneWall.scale.set(82, 1, 82);
  scene.add(zoneWall);

  const zoneRing = new THREE.Mesh(
    new THREE.RingGeometry(0.985, 1.0, 72),
    new THREE.MeshBasicMaterial({ color: 0x38bdf8, side: THREE.DoubleSide, transparent: true, opacity: 0.9 })
  );
  zoneRing.rotation.x = -Math.PI / 2;
  zoneRing.position.set(0, 0.14, 0);
  zoneRing.scale.set(82, 82, 1);
  scene.add(zoneRing);

  // Rising flare smoke puffs for central Air-Drop
  const puffMat = new THREE.MeshBasicMaterial({ color: 0xf59e0b, transparent: true, opacity: 0.32, depthWrite: false });
  for (let i = 0; i < 8; i++) {
    const p = new THREE.Mesh(new THREE.SphereGeometry(0.65 + i * 0.12, 8, 8), puffMat.clone());
    p.position.set(8, 2 + i * 2.5, 0);
    scene.add(p);
    smokePuffs.push({ mesh: p, phase: i / 8 });
  }

  // --- Pickup Sync ---
  function syncPickups(pickups) {
    const seen = new Set();
    for (const pk of pickups || []) {
      seen.add(pk.id);
      let entry = pickupMeshes.get(pk.id);
      if (!entry) {
        const g = new THREE.Group();
        const color = pk.kind === 'medkit' ? 0xef4444 : pk.kind === 'shield' ? 0x38bdf8 : pk.kind === 'airdrop' ? 0xf59e0b : 0x22c55e;
        const base = new THREE.Mesh(
          pk.kind === 'airdrop' ? new THREE.BoxGeometry(1.8, 1.45, 1.8) : new THREE.BoxGeometry(0.95, 0.65, 0.72),
          new THREE.MeshStandardMaterial({ color, roughness: 0.3, metalness: 0.32, emissive: color, emissiveIntensity: 0.25 })
        );
        base.castShadow = true;
        g.add(base);
        const halo = new THREE.Mesh(
          new THREE.RingGeometry(0.8, 1.05, 28),
          new THREE.MeshBasicMaterial({ color, side: THREE.DoubleSide, transparent: true, opacity: 0.7 })
        );
        halo.rotation.x = -Math.PI / 2;
        halo.position.y = -0.35;
        g.add(halo);
        if (pk.kind === 'airdrop') {
          // Draped red/gold parachute canopy silhouette
          const tarp = new THREE.Mesh(
            new THREE.BoxGeometry(1.9, 0.28, 1.9),
            new THREE.MeshStandardMaterial({ color: 0xb91c1c, roughness: 0.75 })
          );
          tarp.position.y = 0.78;
          g.add(tarp);
          const beam = new THREE.Mesh(
            new THREE.CylinderGeometry(0.14, 0.55, 32, 12, 1, true),
            new THREE.MeshBasicMaterial({ color: 0xf59e0b, transparent: true, opacity: 0.14, side: THREE.DoubleSide, depthWrite: false })
          );
          beam.position.y = 16;
          g.add(beam);
        }
        g.position.set(pk.x, 0.9, pk.z);
        scene.add(g);
        entry = { group: g, base, kind: pk.kind, x: pk.x, z: pk.z, active: pk.active };
        pickupMeshes.set(pk.id, entry);
      }
      entry.active = pk.active;
      entry.group.visible = !!pk.active;
    }
    for (const [id, entry] of pickupMeshes.entries()) {
      if (!seen.has(id)) {
        scene.remove(entry.group);
        pickupMeshes.delete(id);
      }
    }
  }

  function setQuality(q) {
    if (grassInst) grassInst.visible = q !== 'low';
    if (dustPoints) dustPoints.visible = q === 'ultra' || q === 'high';
    sun.shadow.mapSize.set(q === 'low' ? 1024 : 2048, q === 'low' ? 1024 : 2048);
  }

  let grassTick = 0;
  function update(dt, time, zone) {
    skyUniforms.uTime.value = time;
    zoneUniforms.uTime.value = time;

    if (waterMesh && waterMesh.material.map) {
      waterMesh.material.map.offset.x = (time * 0.045) % 1;
      waterMesh.material.map.offset.y = (time * 0.03) % 1;
    }

    // Subtle wind wave on watchtower flag
    if (flagMesh) {
      const pos = flagMesh.geometry.attributes.position;
      for (let i = 0; i < pos.count; i++) {
        const vx = pos.getX(i);
        const factor = (vx + 1.6) / 3.2;
        pos.setZ(i, Math.sin(time * 5.2 - vx * 2.2) * 0.24 * factor);
      }
      pos.needsUpdate = true;
    }

    // Sway grass blades every 2nd frame for ultra-smooth FPS
    grassTick++;
    if (grassInst && grassInst.visible && grassTick % 2 === 0) {
      for (let i = 0; i < grassSeeds.length; i++) {
        const g = grassSeeds[i];
        grassDummy.position.set(g.x, 0, g.z);
        grassDummy.scale.set(g.s, g.s, g.s);
        grassDummy.rotation.set(Math.sin(time * 1.9 + g.phase) * 0.14, g.yaw, Math.cos(time * 1.5 + g.phase) * 0.08);
        grassDummy.updateMatrix();
        grassInst.setMatrixAt(i, grassDummy.matrix);
      }
      grassInst.instanceMatrix.needsUpdate = true;
    }

    if (dustPoints) {
      dustPoints.rotation.y = time * 0.02;
    }

    // Animate Air-Drop smoke flare rising
    for (const sp of smokePuffs) {
      const t = (sp.phase + time * 0.18) % 1;
      sp.mesh.position.set(8 + Math.sin(time + sp.phase * 10) * (0.4 + t * 1.8), 1.8 + t * 22, Math.cos(time * 0.8 + sp.phase * 8) * (0.3 + t * 1.2));
      const s = 0.6 + t * 1.7;
      sp.mesh.scale.set(s, s, s);
      sp.mesh.material.opacity = (1 - t) * 0.34;
    }

    if (zone) {
      zoneWall.visible = true;
      zoneRing.visible = true;
      zoneWall.position.x = zone.x;
      zoneWall.position.z = zone.z;
      zoneWall.scale.set(zone.radius, 1, zone.radius);
      zoneRing.position.x = zone.x;
      zoneRing.position.z = zone.z;
      zoneRing.scale.set(zone.radius, zone.radius, 1);
    } else {
      zoneWall.visible = false;
      zoneRing.visible = false;
    }

    for (const entry of pickupMeshes.values()) {
      if (!entry.active) continue;
      entry.base.rotation.y = time * 1.5;
      entry.group.position.y = 0.86 + Math.sin(time * 3.1 + entry.x) * 0.16;
    }
  }

  function getGroundHeight(x, z, currentY) {
    let h = 0;
    for (const r of ramps) {
      if (x >= r.minX && x <= r.maxX && z >= r.minZ && z <= r.maxZ) {
        const t = Math.max(0, Math.min(1, (r.zStart - z) / (r.zStart - r.zEnd)));
        h = Math.max(h, r.yStart + (r.yEnd - r.yStart) * t);
      }
    }
    if (x >= twX - 5.1 && x <= twX + 5.1 && z >= twZ - 5.1 && z <= twZ + 5.1 && currentY >= 3.0) {
      h = Math.max(h, 4.35);
    }
    return h;
  }

  function resolveCollisions(pos, radius = 0.58) {
    const bound = MAP_HALF - 1.6;
    if (pos.x < -bound) pos.x = -bound;
    if (pos.x > bound) pos.x = bound;
    if (pos.z < -bound) pos.z = -bound;
    if (pos.z > bound) pos.z = bound;

    for (const c of colliders) {
      if (pos.y >= c.maxY - 0.35) continue;
      if (c.maxY > 3.8 && c.minY > 2.5) continue;
      const dx = pos.x - c.x;
      const dz = pos.z - c.z;
      const px = c.hw + radius - Math.abs(dx);
      const pz = c.hd + radius - Math.abs(dz);
      if (px > 0 && pz > 0) {
        if (px < pz) pos.x += dx >= 0 ? px : -px;
        else pos.z += dz >= 0 ? pz : -pz;
      }
    }
    return pos;
  }

  function rayHitsWorld(origin, dir, maxDist) {
    let bestT = maxDist;
    let hit = false;
    for (const c of colliders) {
      const axes = [
        [origin.x, dir.x, c.x - c.hw, c.x + c.hw],
        [origin.y, dir.y, c.minY, c.maxY],
        [origin.z, dir.z, c.z - c.hd, c.z + c.hd],
      ];
      let tmin = -Infinity;
      let tmax = Infinity;
      let miss = false;
      for (const [o, d, lo, hi] of axes) {
        if (Math.abs(d) < 1e-6) {
          if (o < lo || o > hi) { miss = true; break; }
        } else {
          let t1 = (lo - o) / d;
          let t2 = (hi - o) / d;
          if (t1 > t2) [t1, t2] = [t2, t1];
          tmin = Math.max(tmin, t1);
          tmax = Math.min(tmax, t2);
          if (tmin > tmax) { miss = true; break; }
        }
      }
      if (!miss && tmin >= 0 && tmin < bestT) {
        bestT = tmin;
        hit = true;
      }
    }
    return { hit, dist: bestT };
  }

  return {
    colliders,
    minimapRects,
    pickupMeshes,
    syncPickups,
    setQuality,
    update,
    getGroundHeight,
    resolveCollisions,
    rayHitsWorld,
  };
}

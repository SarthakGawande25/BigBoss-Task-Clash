import * as THREE from '../vendor/three.module.min.js';

export const MAP_HALF = 64;

function makeCanvasTexture(width, height, drawFn, repeatX = 1, repeatY = 1) {
  const c = document.createElement('canvas');
  c.width = width;
  c.height = height;
  const ctx = c.getContext('2d');
  drawFn(ctx, width, height);
  const tex = new THREE.CanvasTexture(c);
  tex.wrapS = THREE.RepeatWrapping;
  tex.wrapT = THREE.RepeatWrapping;
  tex.repeat.set(repeatX, repeatY);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.anisotropy = 4;
  return tex;
}

function createTextures() {
  // Sunlit Erangel-style grass & soil mottling
  const grass = makeCanvasTexture(
    512,
    512,
    (ctx, w, h) => {
      ctx.fillStyle = '#5f6f44';
      ctx.fillRect(0, 0, w, h);
      for (let i = 0; i < 4200; i++) {
        const x = Math.random() * w;
        const y = Math.random() * h;
        const r = 1 + Math.random() * 6;
        const pick = Math.random();
        if (pick < 0.35) ctx.fillStyle = 'rgba(72, 86, 48, 0.45)';
        else if (pick < 0.7) ctx.fillStyle = 'rgba(112, 126, 72, 0.35)';
        else if (pick < 0.92) ctx.fillStyle = 'rgba(130, 114, 78, 0.25)';
        else ctx.fillStyle = 'rgba(54, 66, 36, 0.4)';
        ctx.beginPath();
        ctx.arc(x, y, r, 0, Math.PI * 2);
        ctx.fill();
      }
      // Subtle grass blades
      ctx.strokeStyle = 'rgba(148, 162, 92, 0.22)';
      ctx.lineWidth = 1;
      for (let i = 0; i < 800; i++) {
        const x = Math.random() * w;
        const y = Math.random() * h;
        ctx.beginPath();
        ctx.moveTo(x, y);
        ctx.lineTo(x + (Math.random() - 0.5) * 4, y - 4 - Math.random() * 5);
        ctx.stroke();
      }
    },
    18,
    18
  );

  // Weathered tactical concrete wall
  const concrete = makeCanvasTexture(
    512,
    512,
    (ctx, w, h) => {
      ctx.fillStyle = '#b4aea1';
      ctx.fillRect(0, 0, w, h);
      for (let i = 0; i < 3500; i++) {
        const x = Math.random() * w;
        const y = Math.random() * h;
        const s = 1 + Math.random() * 4;
        const shade = Math.random() > 0.5 ? 210 : 120;
        ctx.fillStyle = `rgba(${shade},${shade - 5},${shade - 12},0.12)`;
        ctx.fillRect(x, y, s, s);
      }
      // Panel seams
      ctx.strokeStyle = 'rgba(65, 60, 52, 0.28)';
      ctx.lineWidth = 3;
      ctx.strokeRect(0, 0, w / 2, h / 2);
      ctx.strokeRect(w / 2, 0, w / 2, h / 2);
      ctx.strokeRect(0, h / 2, w / 2, h / 2);
      ctx.strokeRect(w / 2, h / 2, w / 2, h / 2);
      // Base dirt gradient
      const g = ctx.createLinearGradient(0, h * 0.72, 0, h);
      g.addColorStop(0, 'rgba(60, 50, 35, 0)');
      g.addColorStop(1, 'rgba(60, 50, 35, 0.38)');
      ctx.fillStyle = g;
      ctx.fillRect(0, h * 0.72, w, h * 0.28);
    },
    2,
    1
  );

  // Wooden tactical crate
  const crate = makeCanvasTexture(256, 256, (ctx, w, h) => {
    ctx.fillStyle = '#9a6e43';
    ctx.fillRect(0, 0, w, h);
    for (let y = 0; y < h; y += 32) {
      ctx.fillStyle = y % 64 === 0 ? 'rgba(68,45,24,0.16)' : 'rgba(205,165,112,0.1)';
      ctx.fillRect(0, y, w, 30);
      ctx.fillStyle = 'rgba(42,27,12,0.5)';
      ctx.fillRect(0, y + 30, w, 2);
    }
    ctx.strokeStyle = '#5c3c1e';
    ctx.lineWidth = 22;
    ctx.strokeRect(11, 11, w - 22, h - 22);
    ctx.beginPath();
    ctx.moveTo(22, 22);
    ctx.lineTo(w - 22, h - 22);
    ctx.moveTo(w - 22, 22);
    ctx.lineTo(22, h - 22);
    ctx.lineWidth = 14;
    ctx.stroke();
    // Stencil mark
    ctx.fillStyle = 'rgba(255,216,120,0.45)';
    ctx.font = 'bold 26px sans-serif';
    ctx.textAlign = 'center';
    ctx.fillText('BB-SUPPLY', w / 2, h / 2 + 10);
  });

  // Luxury patio stone tiles
  const tile = makeCanvasTexture(
    256,
    256,
    (ctx, w, h) => {
      ctx.fillStyle = '#cfc7b8';
      ctx.fillRect(0, 0, w, h);
      const step = 64;
      for (let y = 0; y < h; y += step) {
        for (let x = 0; x < w; x += step) {
          const alt = ((x / step) + (y / step)) % 2 === 0;
          ctx.fillStyle = alt ? '#c9c0b0' : '#b7ad9d';
          ctx.fillRect(x + 2, y + 2, step - 4, step - 4);
        }
      }
      ctx.strokeStyle = 'rgba(70, 62, 52, 0.25)';
      ctx.lineWidth = 2;
      for (let i = 0; i <= w; i += step) {
        ctx.beginPath();
        ctx.moveTo(i, 0);
        ctx.lineTo(i, h);
        ctx.stroke();
        ctx.beginPath();
        ctx.moveTo(0, i);
        ctx.lineTo(w, i);
        ctx.stroke();
      }
    },
    6,
    6
  );

  // Shimmering pool water
  const water = makeCanvasTexture(
    256,
    256,
    (ctx, w, h) => {
      const g = ctx.createLinearGradient(0, 0, w, h);
      g.addColorStop(0, '#1aa6c8');
      g.addColorStop(0.5, '#27c4e3');
      g.addColorStop(1, '#128cad');
      ctx.fillStyle = g;
      ctx.fillRect(0, 0, w, h);
      ctx.strokeStyle = 'rgba(220, 252, 255, 0.35)';
      ctx.lineWidth = 2;
      for (let i = 0; i < 45; i++) {
        const x = Math.random() * w;
        const y = Math.random() * h;
        ctx.beginPath();
        ctx.ellipse(x, y, 16 + Math.random() * 20, 4 + Math.random() * 6, Math.random() * 0.4, 0, Math.PI * 2);
        ctx.stroke();
      }
    },
    2,
    3
  );

  // Asphalt / gravel path
  const asphalt = makeCanvasTexture(
    256,
    256,
    (ctx, w, h) => {
      ctx.fillStyle = '#55524d';
      ctx.fillRect(0, 0, w, h);
      for (let i = 0; i < 2400; i++) {
        const v = 60 + Math.floor(Math.random() * 48);
        ctx.fillStyle = `rgb(${v},${v - 2},${v - 5})`;
        ctx.fillRect(Math.random() * w, Math.random() * h, 2, 2);
      }
    },
    4,
    10
  );

  // Iconic Bigg Boss Eye marquee texture
  const eyeSign = makeCanvasTexture(512, 256, (ctx, w, h) => {
    const bg = ctx.createLinearGradient(0, 0, 0, h);
    bg.addColorStop(0, '#16110e');
    bg.addColorStop(1, '#2b1810');
    ctx.fillStyle = bg;
    ctx.fillRect(0, 0, w, h);

    ctx.strokeStyle = '#f5b041';
    ctx.lineWidth = 10;
    ctx.strokeRect(8, 8, w - 16, h - 16);

    // Stylized golden-cyan eye
    const cx = w / 2;
    const cy = h * 0.46;
    ctx.save();
    ctx.beginPath();
    ctx.moveTo(cx - 155, cy);
    ctx.quadraticCurveTo(cx, cy - 115, cx + 155, cy);
    ctx.quadraticCurveTo(cx, cy + 115, cx - 155, cy);
    ctx.closePath();
    const eyeG = ctx.createRadialGradient(cx, cy, 8, cx, cy, 130);
    eyeG.addColorStop(0, '#ffffff');
    eyeG.addColorStop(0.28, '#fef08a');
    eyeG.addColorStop(0.68, '#f59e0b');
    eyeG.addColorStop(1, '#7c2d12');
    ctx.fillStyle = eyeG;
    ctx.fill();
    ctx.lineWidth = 6;
    ctx.strokeStyle = '#fde68a';
    ctx.stroke();

    // Iris
    ctx.beginPath();
    ctx.arc(cx, cy, 38, 0, Math.PI * 2);
    ctx.fillStyle = '#0ea5e9';
    ctx.fill();
    ctx.lineWidth = 5;
    ctx.strokeStyle = '#fef3c7';
    ctx.stroke();

    // Pupil
    ctx.beginPath();
    ctx.arc(cx, cy, 17, 0, Math.PI * 2);
    ctx.fillStyle = '#09090b';
    ctx.fill();
    // Highlight
    ctx.beginPath();
    ctx.arc(cx + 12, cy - 12, 8, 0, Math.PI * 2);
    ctx.fillStyle = '#ffffff';
    ctx.fill();
    ctx.restore();

    ctx.fillStyle = '#fde68a';
    ctx.font = 'bold 34px sans-serif';
    ctx.textAlign = 'center';
    ctx.fillText('BIG BOSS HOUSE', cx, h - 28);
  });

  // Sandbag burlap
  const sandbag = makeCanvasTexture(128, 128, (ctx, w, h) => {
    ctx.fillStyle = '#a6926c';
    ctx.fillRect(0, 0, w, h);
    ctx.fillStyle = 'rgba(70,58,38,0.28)';
    for (let y = 0; y < h; y += 32) {
      ctx.fillRect(0, y + 26, w, 6);
      const off = (y / 32) % 2 === 0 ? 0 : 32;
      for (let x = off; x < w; x += 64) {
        ctx.fillRect(x, y, 4, 32);
      }
    }
  });

  return { grass, concrete, crate, tile, water, asphalt, eyeSign, sandbag };
}

export function buildWorld(scene) {
  const tex = createTextures();
  const colliders = []; // { x, z, hw, hd, maxY, minY, label, color, kind }
  const ramps = [];     // walkable inclined ramps { minX, maxX, minZ, maxZ, zStart, zEnd, yStart, yEnd }
  const minimapRects = [];
  const pickupMeshes = new Map();
  let waterMesh = null;

  // --- Golden-hour Sky Dome ---
  const skyGeo = new THREE.SphereGeometry(260, 24, 16);
  const skyMat = new THREE.ShaderMaterial({
    side: THREE.BackSide,
    uniforms: {
      topColor: { value: new THREE.Color(0x4b89c8) },
      midColor: { value: new THREE.Color(0xb8d1e0) },
      horizonColor: { value: new THREE.Color(0xf0d9b5) },
    },
    vertexShader: `
      varying vec3 vWorldPos;
      void main() {
        vec4 wp = modelMatrix * vec4(position, 1.0);
        vWorldPos = wp.xyz;
        gl_Position = projectionMatrix * viewMatrix * wp;
      }
    `,
    fragmentShader: `
      uniform vec3 topColor;
      uniform vec3 midColor;
      uniform vec3 horizonColor;
      varying vec3 vWorldPos;
      void main() {
        float h = normalize(vWorldPos).y;
        vec3 col = mix(horizonColor, midColor, smoothstep(-0.02, 0.25, h));
        col = mix(col, topColor, smoothstep(0.22, 0.78, h));
        gl_FragColor = vec4(col, 1.0);
      }
    `,
  });
  scene.add(new THREE.Mesh(skyGeo, skyMat));

  // Sun disc
  const sunDisc = new THREE.Mesh(
    new THREE.SphereGeometry(9, 16, 16),
    new THREE.MeshBasicMaterial({ color: 0xfff6d1 })
  );
  sunDisc.position.set(110, 86, -135);
  scene.add(sunDisc);

  // Atmospheric PUBG fog
  scene.fog = new THREE.FogExp2(0xe2d3bc, 0.0038);

  // --- Lighting ---
  const hemi = new THREE.HemisphereLight(0xeef6ff, 0x827456, 1.28);
  hemi.position.set(0, 80, 0);
  scene.add(hemi);

  const sun = new THREE.DirectionalLight(0xffecc9, 2.05);
  sun.position.set(62, 78, -48);
  sun.castShadow = true;
  sun.shadow.mapSize.set(2048, 2048);
  sun.shadow.camera.near = 10;
  sun.shadow.camera.far = 220;
  const sc = 78;
  sun.shadow.camera.left = -sc;
  sun.shadow.camera.right = sc;
  sun.shadow.camera.top = sc;
  sun.shadow.camera.bottom = -sc;
  sun.shadow.bias = -0.0005;
  scene.add(sun);

  // Soft back-fill light so shaded facades and character backs read clearly
  const fill = new THREE.DirectionalLight(0xcbe2ff, 0.68);
  fill.position.set(-55, 36, 58);
  scene.add(fill);

  // --- Ground Terrain ---
  const ground = new THREE.Mesh(
    new THREE.PlaneGeometry(340, 340),
    new THREE.MeshStandardMaterial({ map: tex.grass, roughness: 0.96, metalness: 0.0 })
  );
  ground.rotation.x = -Math.PI / 2;
  ground.receiveShadow = true;
  scene.add(ground);

  // Rolling distant hills outside the compound wall for open-world depth
  const hillMat = new THREE.MeshStandardMaterial({ color: 0x53633c, roughness: 1.0 });
  const hills = [
    [-110, -105, 58, 22], [0, -125, 72, 26], [115, -102, 54, 19],
    [-128, 0, 52, 20], [130, 8, 56, 22],
    [-108, 110, 60, 21], [8, 128, 68, 24], [118, 108, 56, 20],
  ];
  for (const [hx, hz, hr, hh] of hills) {
    const hill = new THREE.Mesh(new THREE.SphereGeometry(hr, 18, 12), hillMat);
    hill.scale.set(1.25, hh / hr, 1.0);
    hill.position.set(hx, -hh * 0.15, hz);
    scene.add(hill);
  }

  // Asphalt / stone cross-roads through compound
  const roadMat = new THREE.MeshStandardMaterial({ map: tex.asphalt, roughness: 0.9 });
  const roadNS = new THREE.Mesh(new THREE.PlaneGeometry(8.5, 112), roadMat);
  roadNS.rotation.x = -Math.PI / 2;
  roadNS.position.set(0, 0.02, 6);
  roadNS.receiveShadow = true;
  scene.add(roadNS);

  const roadEW = new THREE.Mesh(new THREE.PlaneGeometry(116, 7.5), roadMat);
  roadEW.rotation.x = -Math.PI / 2;
  roadEW.position.set(0, 0.025, 8);
  roadEW.receiveShadow = true;
  scene.add(roadEW);

  // Helper to add solid box with shadow + collision + minimap entry
  const addBox = (x, y, z, w, h, d, mat, opts = {}) => {
    const mesh = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), mat);
    mesh.position.set(x, y, z);
    mesh.castShadow = opts.castShadow !== false;
    mesh.receiveShadow = opts.receiveShadow !== false;
    scene.add(mesh);
    if (opts.collide !== false) {
      colliders.push({
        x,
        z,
        hw: w / 2,
        hd: d / 2,
        minY: y - h / 2,
        maxY: y + h / 2,
        kind: opts.kind || 'solid',
      });
    }
    if (opts.map) {
      minimapRects.push({ x, z, w, d, color: opts.mapColor || '#9ca3af' });
    }
    return mesh;
  };

  const concreteMat = new THREE.MeshStandardMaterial({ map: tex.concrete, roughness: 0.85 });
  const darkTrimMat = new THREE.MeshStandardMaterial({ color: 0x2a2724, roughness: 0.7, metalness: 0.25 });
  const warmWallMat = new THREE.MeshStandardMaterial({ color: 0xd6cab3, roughness: 0.82 });
  const crateMat = new THREE.MeshStandardMaterial({ map: tex.crate, roughness: 0.78 });
  const sandbagMat = new THREE.MeshStandardMaterial({ map: tex.sandbag, roughness: 0.95 });
  const tileMat = new THREE.MeshStandardMaterial({ map: tex.tile, roughness: 0.65 });
  const metalMat = new THREE.MeshStandardMaterial({ color: 0x4b5563, roughness: 0.45, metalness: 0.68 });
  const goldMat = new THREE.MeshStandardMaterial({ color: 0xf59e0b, roughness: 0.3, metalness: 0.78, emissive: 0x422006 });

  // --- 1. MAIN BIGG BOSS HOUSE (North Landmark) ---
  const houseZ = -48;
  // Patio deck
  const porch = new THREE.Mesh(new THREE.BoxGeometry(44, 0.32, 20), tileMat);
  porch.position.set(0, 0.16, houseZ + 8);
  porch.receiveShadow = true;
  scene.add(porch);
  minimapRects.push({ x: 0, z: houseZ + 1, w: 42, d: 18, color: '#cbd5e1' });

  // Main house body
  addBox(0, 5.2, houseZ - 3.5, 42, 10.4, 13, warmWallMat, { map: false });
  // Roof overhang
  addBox(0, 10.8, houseZ + 1.5, 46, 0.9, 23, darkTrimMat, { collide: false });
  // Glowing Bigg Boss Eye marquee on front facade
  const eyeBoard = new THREE.Mesh(
    new THREE.BoxGeometry(14, 7.0, 0.6),
    new THREE.MeshStandardMaterial({
      map: tex.eyeSign,
      roughness: 0.25,
      emissive: 0x3b2408,
      emissiveIntensity: 0.55,
    })
  );
  eyeBoard.position.set(0, 14.3, houseZ + 11.4);
  eyeBoard.castShadow = true;
  scene.add(eyeBoard);
  // Marquee support struts
  addBox(-5.5, 11.4, houseZ + 11.2, 0.45, 2.5, 0.45, goldMat, { collide: false });
  addBox(5.5, 11.4, houseZ + 11.2, 0.45, 2.5, 0.45, goldMat, { collide: false });

  // Confession Room glowing double doors
  const doorFrame = new THREE.Mesh(new THREE.BoxGeometry(5.8, 4.9, 0.6), goldMat);
  doorFrame.position.set(0, 2.6, houseZ + 3.2);
  scene.add(doorFrame);
  const doorGlow = new THREE.Mesh(
    new THREE.BoxGeometry(4.4, 4.2, 0.7),
    new THREE.MeshStandardMaterial({ color: 0xb91c1c, emissive: 0x7f1d1d, emissiveIntensity: 0.85, roughness: 0.3 })
  );
  doorGlow.position.set(0, 2.4, houseZ + 3.25);
  scene.add(doorGlow);

  // Tinted glass windows flanking the door
  const glassMat = new THREE.MeshStandardMaterial({
    color: 0x7dd3fc,
    emissive: 0x0c4a6e,
    emissiveIntensity: 0.35,
    roughness: 0.12,
    metalness: 0.7,
  });
  for (const wx of [-14, -8.5, 8.5, 14]) {
    const win = new THREE.Mesh(new THREE.BoxGeometry(3.8, 3.2, 0.35), glassMat);
    win.position.set(wx, 4.2, houseZ + 3.15);
    scene.add(win);
  }

  // Porch pillars (great tactical cover!)
  for (const px of [-18, -9, 9, 18]) {
    addBox(px, 5.2, houseZ + 10.5, 1.35, 10.4, 1.35, concreteMat, { map: true, mapColor: '#94a3b8' });
  }
  // Low planters beside porch steps
  addBox(-11, 0.7, houseZ + 14.5, 6.2, 1.4, 1.8, concreteMat, { map: true, mapColor: '#78716c' });
  addBox(11, 0.7, houseZ + 14.5, 6.2, 1.4, 1.8, concreteMat, { map: true, mapColor: '#78716c' });

  // --- 2. CENTRAL GARDEN TASK RING ---
  const ringDeck = new THREE.Mesh(
    new THREE.CylinderGeometry(13.5, 14.2, 0.3, 40),
    tileMat
  );
  ringDeck.position.set(0, 0.15, 8);
  ringDeck.receiveShadow = true;
  scene.add(ringDeck);

  // Center golden trophy accent ring
  const goldTrim = new THREE.Mesh(
    new THREE.RingGeometry(4.2, 5.0, 36),
    new THREE.MeshBasicMaterial({ color: 0xf59e0b, side: THREE.DoubleSide })
  );
  goldTrim.rotation.x = -Math.PI / 2;
  goldTrim.position.set(0, 0.32, 8);
  scene.add(goldTrim);

  // Four tactical low-cover barricades around the garden task ring
  const coverPositions = [
    { x: 0, z: -2.2, w: 6.2, d: 1.2 },
    { x: 0, z: 18.2, w: 6.2, d: 1.2 },
    { x: -10.5, z: 8, w: 1.2, d: 6.2 },
    { x: 10.5, z: 8, w: 1.2, d: 6.2 },
  ];
  for (const c of coverPositions) {
    addBox(c.x, 0.72, c.z, c.w, 1.44, c.d, sandbagMat, { map: true, mapColor: '#b5a27a' });
  }
  minimapRects.push({ x: 0, z: 8, w: 22, d: 22, color: '#9ca3af', circle: true });

  // --- 3. SWIMMING POOL & LOUNGE DECK (West) ---
  const poolX = -32;
  const poolZ = 2;
  const deck = new THREE.Mesh(new THREE.BoxGeometry(19, 0.22, 26), tileMat);
  deck.position.set(poolX, 0.11, poolZ);
  deck.receiveShadow = true;
  scene.add(deck);
  minimapRects.push({ x: poolX, z: poolZ, w: 11, d: 18, color: '#38bdf8' });

  waterMesh = new THREE.Mesh(
    new THREE.PlaneGeometry(10.5, 17.5),
    new THREE.MeshStandardMaterial({
      map: tex.water,
      roughness: 0.14,
      metalness: 0.3,
      transparent: true,
      opacity: 0.88,
    })
  );
  waterMesh.rotation.x = -Math.PI / 2;
  waterMesh.position.set(poolX, 0.26, poolZ);
  scene.add(waterMesh);

  // Pool low border walls
  addBox(poolX - 5.6, 0.45, poolZ, 0.65, 0.5, 18.4, concreteMat, { collide: false });
  addBox(poolX + 5.6, 0.45, poolZ, 0.65, 0.5, 18.4, concreteMat, { collide: false });

  // Poolside lounge umbrellas & chairs (visual cover + vibe)
  for (const uz of [-5.5, 5.5]) {
    const ux = poolX - 8.2;
    const pole = new THREE.Mesh(new THREE.CylinderGeometry(0.1, 0.12, 3.6, 8), darkTrimMat);
    pole.position.set(ux, 1.8, poolZ + uz);
    pole.castShadow = true;
    scene.add(pole);
    const canopy = new THREE.Mesh(
      new THREE.ConeGeometry(2.8, 1.1, 8),
      new THREE.MeshStandardMaterial({ color: uz < 0 ? 0xf59e0b : 0x0ea5e9, roughness: 0.8 })
    );
    canopy.position.set(ux, 3.6, poolZ + uz);
    canopy.castShadow = true;
    scene.add(canopy);
  }
  // Poolside concrete wall for flank fights
  addBox(poolX + 9.4, 1.45, poolZ - 4, 1.1, 2.9, 9.5, concreteMat, { map: true, mapColor: '#94a3b8' });

  // --- 4. WATCHTOWER / SNIPER NEST (East High-Ground) ---
  const twX = 34;
  const twZ = -2;
  // Steel corner legs
  for (const ox of [-4.2, 4.2]) {
    for (const oz of [-4.2, 4.2]) {
      addBox(twX + ox, 2.25, twZ + oz, 0.65, 4.5, 0.65, metalMat, { collide: false });
    }
  }
  // Upper platform (players can walk up onto y=4.3!)
  const plat = addBox(twX, 4.15, twZ, 10, 0.4, 10, new THREE.MeshStandardMaterial({ color: 0x6b4f35, roughness: 0.85 }), {
    map: true,
    mapColor: '#a16207',
  });
  plat.receiveShadow = true;
  // Low railing cover around platform (leaving south open for ramp)
  addBox(twX, 5.05, twZ - 4.75, 9.8, 1.35, 0.4, metalMat, { collide: false });
  addBox(twX - 4.75, 5.05, twZ, 0.4, 1.35, 9.8, metalMat, { collide: false });
  addBox(twX + 4.75, 5.05, twZ, 0.4, 1.35, 9.8, metalMat, { collide: false });
  // Roof canopy
  addBox(twX, 8.2, twZ, 10.6, 0.35, 10.6, darkTrimMat, { collide: false });
  // Corner upper posts
  for (const ox of [-4.6, 4.6]) {
    for (const oz of [-4.6, 4.6]) {
      addBox(twX + ox, 6.2, twZ + oz, 0.32, 3.8, 0.32, metalMat, { collide: false });
    }
  }
  // Walkable Ramp (from z = twZ + 14 up to z = twZ + 4.8)
  const rampLen = Math.hypot(9.4, 4.35);
  const rampAngle = Math.atan2(4.35, 9.4);
  const rampMesh = new THREE.Mesh(
    new THREE.BoxGeometry(3.8, 0.32, rampLen),
    new THREE.MeshStandardMaterial({ color: 0x7a5938, roughness: 0.88 })
  );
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

  // --- 5. GYM & KITCHEN OUTPOSTS (South-West & South-East) ---
  // SW Blue Corner Warehouse Shed
  addBox(-44, 2.2, 52, 16, 4.4, 1.2, concreteMat, { map: true, mapColor: '#94a3b8' });
  addBox(-52, 2.2, 44, 1.2, 4.4, 16, concreteMat, { map: true, mapColor: '#94a3b8' });
  addBox(-46, 4.6, 46, 12, 0.35, 12, new THREE.MeshStandardMaterial({ color: 0x2c5282, roughness: 0.55 }), { collide: false });
  // SE Kitchen Awning
  addBox(42, 1.9, 50, 14, 3.8, 1.2, concreteMat, { map: true, mapColor: '#94a3b8' });
  addBox(48, 1.9, 42, 1.2, 3.8, 16, concreteMat, { map: true, mapColor: '#94a3b8' });
  addBox(43, 4.1, 44, 12, 0.35, 12, new THREE.MeshStandardMaterial({ color: 0x9a3412, roughness: 0.6 }), { collide: false });

  // --- 6. TACTICAL SUPPLY CRATES & OIL DRUMS ---
  const crateSpecs = [
    [-16, -20, 2.6, 2.4, 2.6],
    [-13.2, -20, 2.0, 1.8, 2.0],
    [16, -18, 2.6, 2.4, 2.6],
    [19, -15, 2.2, 2.0, 2.2],
    [-18, 22, 2.8, 2.3, 2.2],
    [17, 23, 2.6, 2.2, 2.6],
    [-46, -16, 3.0, 2.6, 2.6],
    [46, -24, 3.0, 2.6, 2.6],
    [10, -28, 2.4, 2.1, 2.4],
    [-8, 34, 3.0, 2.1, 2.0],
    [8, 36, 2.4, 2.0, 2.4],
    [26, 8, 2.2, 2.0, 2.2],
  ];
  for (const [cx, cz, cw, ch, cd] of crateSpecs) {
    addBox(cx, ch / 2, cz, cw, ch, cd, crateMat, { map: true, mapColor: '#b45309' });
  }

  // Red industrial oil drums
  const drumMat = new THREE.MeshStandardMaterial({ color: 0xb91c1c, roughness: 0.5, metalness: 0.35 });
  const drums = [
    [-20, 2], [20, 18], [22, -16], [-18, -8], [40, 18], [-44, 18], [6, -18],
  ];
  for (const [dx, dz] of drums) {
    const drum = new THREE.Mesh(new THREE.CylinderGeometry(0.68, 0.68, 1.55, 14), drumMat);
    drum.position.set(dx, 0.78, dz);
    drum.castShadow = true;
    drum.receiveShadow = true;
    scene.add(drum);
    colliders.push({ x: dx, z: dz, hw: 0.75, hd: 0.75, minY: 0, maxY: 1.55, kind: 'drum' });
  }

  // --- 7. PERIMETER COMPOUND WALL (±MAP_HALF) ---
  const wallH = 5.4;
  const wallT = 2.0;
  const span = MAP_HALF * 2 + wallT;
  addBox(0, wallH / 2, -MAP_HALF, span, wallH, wallT, concreteMat, { map: true, mapColor: '#64748b' });
  addBox(0, wallH / 2, MAP_HALF, span, wallH, wallT, concreteMat, { map: true, mapColor: '#64748b' });
  addBox(-MAP_HALF, wallH / 2, 0, wallT, wallH, span, concreteMat, { map: true, mapColor: '#64748b' });
  addBox(MAP_HALF, wallH / 2, 0, wallT, wallH, span, concreteMat, { map: true, mapColor: '#64748b' });

  // --- 8. REALISTIC FOLIAGE: TREES, BUSHES & ROCKS ---
  const trunkMat = new THREE.MeshStandardMaterial({ color: 0x543c29, roughness: 0.96 });
  const foliageA = new THREE.MeshStandardMaterial({ color: 0x3b5930, roughness: 0.92 });
  const foliageB = new THREE.MeshStandardMaterial({ color: 0x4d6b38, roughness: 0.9 });

  const addTree = (tx, tz, scale = 1.0, inside = true) => {
    const g = new THREE.Group();
    const trunk = new THREE.Mesh(new THREE.CylinderGeometry(0.32 * scale, 0.5 * scale, 4.5 * scale, 8), trunkMat);
    trunk.position.y = 2.25 * scale;
    trunk.castShadow = true;
    g.add(trunk);

    const c1 = new THREE.Mesh(new THREE.ConeGeometry(2.8 * scale, 4.6 * scale, 9), foliageA);
    c1.position.y = 5.2 * scale;
    c1.castShadow = true;
    g.add(c1);

    const c2 = new THREE.Mesh(new THREE.ConeGeometry(2.1 * scale, 3.8 * scale, 9), foliageB);
    c2.position.y = 7.4 * scale;
    c2.castShadow = true;
    g.add(c2);

    g.position.set(tx, 0, tz);
    scene.add(g);
    if (inside) {
      colliders.push({ x: tx, z: tz, hw: 0.65 * scale, hd: 0.65 * scale, minY: 0, maxY: 6 * scale, kind: 'tree' });
    }
  };

  const innerTrees = [
    [-52, -40, 1.15], [-52, -8, 1.05], [-54, 24, 1.2], [-24, 52, 1.1],
    [52, -40, 1.2], [54, -8, 1.0], [52, 24, 1.15], [22, 52, 1.05],
    [-26, -34, 0.95], [28, -32, 0.95], [46, 44, 1.1], [-48, 48, 1.0],
  ];
  for (const [x, z, s] of innerTrees) addTree(x, z, s, true);

  // Outer treeline framing the horizon
  for (let i = 0; i < 36; i++) {
    const a = (i / 36) * Math.PI * 2;
    const dist = 78 + (i % 3) * 12;
    addTree(Math.cos(a) * dist, Math.sin(a) * dist, 1.3 + (i % 4) * 0.28, false);
  }

  // Low tactical shrubs/bushes
  const bushMat = new THREE.MeshStandardMaterial({ color: 0x425f31, roughness: 0.95 });
  const bushes = [
    [-12, -10], [12, -10], [-14, 18], [14, 18], [-22, -24], [22, 28], [-40, -28], [42, -30],
  ];
  for (const [bx, bz] of bushes) {
    const b = new THREE.Mesh(new THREE.DodecahedronGeometry(1.4, 1), bushMat);
    b.scale.set(1.25, 0.72, 1.15);
    b.position.set(bx, 0.65, bz);
    b.castShadow = true;
    b.receiveShadow = true;
    scene.add(b);
  }

  // --- 9. SHRINKING BLUE EVICTION ZONE ---
  const zoneGeo = new THREE.CylinderGeometry(1, 1, 38, 64, 1, true);
  const zoneMat = new THREE.MeshBasicMaterial({
    color: 0x0ea5e9,
    transparent: true,
    opacity: 0.22,
    side: THREE.DoubleSide,
    depthWrite: false,
  });
  const zoneWall = new THREE.Mesh(zoneGeo, zoneMat);
  zoneWall.position.set(0, 19, 0);
  zoneWall.scale.set(82, 1, 82);
  scene.add(zoneWall);

  const zoneRing = new THREE.Mesh(
    new THREE.RingGeometry(0.985, 1.0, 64),
    new THREE.MeshBasicMaterial({ color: 0x38bdf8, side: THREE.DoubleSide, transparent: true, opacity: 0.85 })
  );
  zoneRing.rotation.x = -Math.PI / 2;
  zoneRing.position.set(0, 0.12, 0);
  zoneRing.scale.set(82, 82, 1);
  scene.add(zoneRing);

  // --- Pickup Mesh Sync ---
  function syncPickups(pickups) {
    const seen = new Set();
    for (const pk of pickups || []) {
      seen.add(pk.id);
      let entry = pickupMeshes.get(pk.id);
      if (!entry) {
        const g = new THREE.Group();
        const color =
          pk.kind === 'medkit' ? 0xef4444 : pk.kind === 'shield' ? 0x38bdf8 : pk.kind === 'airdrop' ? 0xf59e0b : 0x22c55e;

        const base = new THREE.Mesh(
          pk.kind === 'airdrop' ? new THREE.BoxGeometry(1.6, 1.3, 1.6) : new THREE.BoxGeometry(0.95, 0.65, 0.72),
          new THREE.MeshStandardMaterial({
            color,
            roughness: 0.35,
            metalness: 0.25,
            emissive: color,
            emissiveIntensity: 0.28,
          })
        );
        base.castShadow = true;
        g.add(base);

        // Glowing halo ring
        const halo = new THREE.Mesh(
          new THREE.RingGeometry(0.75, 0.95, 24),
          new THREE.MeshBasicMaterial({ color, side: THREE.DoubleSide, transparent: true, opacity: 0.65 })
        );
        halo.rotation.x = -Math.PI / 2;
        halo.position.y = -0.35;
        g.add(halo);

        // Vertical smoke/beacon beam for airdrop
        if (pk.kind === 'airdrop') {
          const beam = new THREE.Mesh(
            new THREE.CylinderGeometry(0.18, 0.65, 28, 12, 1, true),
            new THREE.MeshBasicMaterial({
              color: 0xf59e0b,
              transparent: true,
              opacity: 0.16,
              side: THREE.DoubleSide,
              depthWrite: false,
            })
          );
          beam.position.y = 14;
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

  function update(dt, time, zone) {
    if (waterMesh && waterMesh.material.map) {
      waterMesh.material.map.offset.x = (time * 0.04) % 1;
      waterMesh.material.map.offset.y = (time * 0.025) % 1;
    }
    if (zone) {
      zoneWall.position.x = zone.x;
      zoneWall.position.z = zone.z;
      zoneWall.scale.set(zone.radius, 1, zone.radius);
      zoneRing.position.x = zone.x;
      zoneRing.position.z = zone.z;
      zoneRing.scale.set(zone.radius, zone.radius, 1);
      zoneMat.opacity = 0.17 + Math.sin(time * 3.0) * 0.05;
    }
    for (const entry of pickupMeshes.values()) {
      if (!entry.active) continue;
      entry.base.rotation.y = time * 1.4;
      entry.group.position.y = 0.85 + Math.sin(time * 3.1 + entry.x) * 0.16;
    }
  }

  function getGroundHeight(x, z, currentY) {
    let h = 0;
    // Check walkable watchtower ramp
    for (const r of ramps) {
      if (x >= r.minX && x <= r.maxX && z >= r.minZ && z <= r.maxZ) {
        const t = Math.max(0, Math.min(1, (r.zStart - z) / (r.zStart - r.zEnd)));
        h = Math.max(h, r.yStart + (r.yEnd - r.yStart) * t);
      }
    }
    // Check watchtower top deck
    if (x >= twX - 5.0 && x <= twX + 5.0 && z >= twZ - 5.0 && z <= twZ + 5.0 && currentY >= 3.0) {
      h = Math.max(h, 4.35);
    }
    return h;
  }

  function resolveCollisions(pos, radius = 0.58) {
    // Clamp inside compound perimeter
    const bound = MAP_HALF - 1.6;
    if (pos.x < -bound) pos.x = -bound;
    if (pos.x > bound) pos.x = bound;
    if (pos.z < -bound) pos.z = -bound;
    if (pos.z > bound) pos.z = bound;

    for (const c of colliders) {
      // Skip if character stands above collider top
      if (pos.y >= c.maxY - 0.35) continue;
      // Skip watchtower platform collision when under it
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
    // Slab ray-AABB intersection against colliders
    let bestT = maxDist;
    let hit = false;
    for (const c of colliders) {
      const minX = c.x - c.hw;
      const maxX = c.x + c.hw;
      const minZ = c.z - c.hd;
      const maxZ = c.z + c.hd;
      const minY = c.minY;
      const maxY = c.maxY;

      let tmin = -Infinity;
      let tmax = Infinity;

      const axes = [
        [origin.x, dir.x, minX, maxX],
        [origin.y, dir.y, minY, maxY],
        [origin.z, dir.z, minZ, maxZ],
      ];
      let miss = false;
      for (const [o, d, lo, hi] of axes) {
        if (Math.abs(d) < 1e-6) {
          if (o < lo || o > hi) {
            miss = true;
            break;
          }
        } else {
          let t1 = (lo - o) / d;
          let t2 = (hi - o) / d;
          if (t1 > t2) [t1, t2] = [t2, t1];
          tmin = Math.max(tmin, t1);
          tmax = Math.min(tmax, t2);
          if (tmin > tmax) {
            miss = true;
            break;
          }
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
    update,
    getGroundHeight,
    resolveCollisions,
    rayHitsWorld,
  };
}

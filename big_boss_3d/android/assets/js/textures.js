import * as THREE from '../vendor/three.module.min.js';

// Deterministic fast PRNG for crisp repeatable procedural textures
function mulberry32(seed) {
  let a = seed >>> 0;
  return function () {
    a |= 0;
    a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function makeCanvas(w, h) {
  const c = document.createElement('canvas');
  c.width = w;
  c.height = h;
  return c;
}

function toTexture(canvas, { repeatX = 1, repeatY = 1, srgb = true, aniso = 8 } = {}) {
  const tex = new THREE.CanvasTexture(canvas);
  tex.wrapS = THREE.RepeatWrapping;
  tex.wrapT = THREE.RepeatWrapping;
  tex.repeat.set(repeatX, repeatY);
  if (srgb) tex.colorSpace = THREE.SRGBColorSpace;
  tex.anisotropy = aniso;
  return tex;
}

function createPbrGrass() {
  const W = 512;
  const rng = mulberry32(101);
  const cCol = makeCanvas(W, W);
  const cBmp = makeCanvas(W, W);
  const ctx = cCol.getContext('2d');
  const btx = cBmp.getContext('2d');

  ctx.fillStyle = '#536738';
  ctx.fillRect(0, 0, W, W);
  btx.fillStyle = '#808080';
  btx.fillRect(0, 0, W, W);

  // Soft soil and sunlit turf patches
  for (let i = 0; i < 420; i++) {
    const x = rng() * W;
    const y = rng() * W;
    const r = 10 + rng() * 34;
    const pick = rng();
    const g = ctx.createRadialGradient(x, y, 2, x, y, r);
    if (pick < 0.35) {
      g.addColorStop(0, 'rgba(104, 126, 62, 0.32)');
      g.addColorStop(1, 'rgba(104, 126, 62, 0)');
    } else if (pick < 0.68) {
      g.addColorStop(0, 'rgba(62, 79, 41, 0.36)');
      g.addColorStop(1, 'rgba(62, 79, 41, 0)');
    } else if (pick < 0.88) {
      g.addColorStop(0, 'rgba(128, 108, 72, 0.24)');
      g.addColorStop(1, 'rgba(128, 108, 72, 0)');
    } else {
      g.addColorStop(0, 'rgba(142, 148, 80, 0.26)');
      g.addColorStop(1, 'rgba(142, 148, 80, 0)');
    }
    ctx.fillStyle = g;
    ctx.beginPath();
    ctx.arc(x, y, r, 0, Math.PI * 2);
    ctx.fill();
  }

  // Fine granular soil micro-bump
  for (let i = 0; i < 5500; i++) {
    const x = rng() * W;
    const y = rng() * W;
    const s = 1 + rng() * 3;
    const v = 90 + Math.floor(rng() * 80);
    btx.fillStyle = `rgb(${v},${v},${v})`;
    btx.fillRect(x, y, s, s);
  }

  // Crisp grass blades
  for (let i = 0; i < 2600; i++) {
    const x = rng() * W;
    const y = rng() * W;
    const h = 4 + rng() * 9;
    const lean = (rng() - 0.5) * 6;
    const bright = rng();
    ctx.strokeStyle =
      bright > 0.6
        ? 'rgba(154, 174, 96, 0.42)'
        : bright > 0.25
        ? 'rgba(92, 114, 56, 0.45)'
        : 'rgba(46, 58, 28, 0.48)';
    ctx.lineWidth = 1.1;
    ctx.beginPath();
    ctx.moveTo(x, y);
    ctx.lineTo(x + lean, y - h);
    ctx.stroke();

    btx.strokeStyle = bright > 0.5 ? '#c4c4c4' : '#4a4a4a';
    btx.beginPath();
    btx.moveTo(x, y);
    btx.lineTo(x + lean, y - h);
    btx.stroke();
  }

  return {
    map: toTexture(cCol, { repeatX: 20, repeatY: 20 }),
    bumpMap: toTexture(cBmp, { repeatX: 20, repeatY: 20, srgb: false }),
  };
}

function createPbrConcrete() {
  const W = 512;
  const rng = mulberry32(202);
  const cCol = makeCanvas(W, W);
  const cBmp = makeCanvas(W, W);
  const ctx = cCol.getContext('2d');
  const btx = cBmp.getContext('2d');

  ctx.fillStyle = '#b9b2a4';
  ctx.fillRect(0, 0, W, W);
  btx.fillStyle = '#909090';
  btx.fillRect(0, 0, W, W);

  // Subtle aggregate speckles & staining
  for (let i = 0; i < 6000; i++) {
    const x = rng() * W;
    const y = rng() * W;
    const s = 1 + rng() * 3.5;
    const shade = rng() > 0.48 ? 225 : 108;
    ctx.fillStyle = `rgba(${shade},${shade - 5},${shade - 13},0.11)`;
    ctx.fillRect(x, y, s, s);
    const bv = rng() > 0.5 ? 168 : 112;
    btx.fillStyle = `rgb(${bv},${bv},${bv})`;
    btx.fillRect(x, y, s, s);
  }

  // Vertical rain-streak weathering
  for (let i = 0; i < 28; i++) {
    const x = rng() * W;
    const w = 6 + rng() * 20;
    const g = ctx.createLinearGradient(0, 0, 0, W * (0.4 + rng() * 0.6));
    g.addColorStop(0, 'rgba(62, 56, 48, 0.22)');
    g.addColorStop(1, 'rgba(62, 56, 48, 0)');
    ctx.fillStyle = g;
    ctx.fillRect(x, 0, w, W);
  }

  // Architectural poured-concrete panel seams & tie-rod holes
  const step = W / 2;
  ctx.strokeStyle = 'rgba(54, 49, 43, 0.44)';
  ctx.lineWidth = 4;
  btx.strokeStyle = '#252525';
  btx.lineWidth = 5;
  for (let y = 0; y < W; y += step) {
    for (let x = 0; x < W; x += step) {
      ctx.strokeRect(x + 2, y + 2, step - 4, step - 4);
      btx.strokeRect(x + 2, y + 2, step - 4, step - 4);
      // Tie-rod holes
      for (const [ox, oy] of [[32, 32], [step - 32, 32], [32, step - 32], [step - 32, step - 32]]) {
        ctx.fillStyle = 'rgba(52, 46, 38, 0.55)';
        ctx.beginPath();
        ctx.arc(x + ox, y + oy, 4, 0, Math.PI * 2);
        ctx.fill();
        btx.fillStyle = '#181818';
        btx.beginPath();
        btx.arc(x + ox, y + oy, 4.5, 0, Math.PI * 2);
        btx.fill();
      }
    }
  }

  // Bottom damp moss/dirt gradient
  const gd = ctx.createLinearGradient(0, W * 0.68, 0, W);
  gd.addColorStop(0, 'rgba(62, 56, 38, 0)');
  gd.addColorStop(1, 'rgba(52, 48, 32, 0.42)');
  ctx.fillStyle = gd;
  ctx.fillRect(0, W * 0.68, W, W * 0.32);

  return {
    map: toTexture(cCol, { repeatX: 2, repeatY: 1 }),
    bumpMap: toTexture(cBmp, { repeatX: 2, repeatY: 1, srgb: false }),
  };
}

function createPbrCrate() {
  const W = 512;
  const rng = mulberry32(303);
  const cCol = makeCanvas(W, W);
  const cBmp = makeCanvas(W, W);
  const ctx = cCol.getContext('2d');
  const btx = cBmp.getContext('2d');

  ctx.fillStyle = '#996a3f';
  ctx.fillRect(0, 0, W, W);
  btx.fillStyle = '#888888';
  btx.fillRect(0, 0, W, W);

  // Horizontal wood planks with grain
  const plankH = 64;
  for (let y = 0; y < W; y += plankH) {
    const tone = (rng() - 0.5) * 28;
    ctx.fillStyle = `rgb(${152 + tone},${105 + tone * 0.7},${60 + tone * 0.5})`;
    ctx.fillRect(0, y, W, plankH - 3);
    for (let g = 0; g < 18; g++) {
      const gy = y + rng() * (plankH - 6);
      ctx.fillStyle = rng() > 0.5 ? 'rgba(60,36,16,0.16)' : 'rgba(220,180,120,0.1)';
      ctx.fillRect(0, gy, W, 1 + rng() * 2.5);
      btx.fillStyle = rng() > 0.5 ? '#707070' : '#9c9c9c';
      btx.fillRect(0, gy, W, 1.5);
    }
    ctx.fillStyle = '#2d1c0d';
    ctx.fillRect(0, y + plankH - 3, W, 3);
    btx.fillStyle = '#181818';
    btx.fillRect(0, y + plankH - 3, W, 4);
  }

  // Heavy wooden frame + diagonal cross brace
  ctx.strokeStyle = '#5f3d1f';
  ctx.lineWidth = 44;
  ctx.strokeRect(22, 22, W - 44, W - 44);
  btx.strokeStyle = '#dadada';
  btx.lineWidth = 44;
  btx.strokeRect(22, 22, W - 44, W - 44);

  ctx.beginPath();
  ctx.moveTo(42, 42);
  ctx.lineTo(W - 42, W - 42);
  ctx.moveTo(W - 42, 42);
  ctx.lineTo(42, W - 42);
  ctx.lineWidth = 26;
  ctx.strokeStyle = '#6c4724';
  ctx.stroke();
  btx.beginPath();
  btx.moveTo(42, 42);
  btx.lineTo(W - 42, W - 42);
  btx.moveTo(W - 42, 42);
  btx.lineTo(42, W - 42);
  btx.lineWidth = 26;
  btx.strokeStyle = '#c8c8c8';
  btx.stroke();

  // Steel corner brackets + rivets
  ctx.fillStyle = '#2f353d';
  const br = 44;
  for (const [cx, cy] of [[0, 0], [W - br, 0], [0, W - br], [W - br, W - br]]) {
    ctx.fillRect(cx, cy, br, br);
    ctx.fillStyle = '#64748b';
    ctx.beginPath();
    ctx.arc(cx + 14, cy + 14, 4, 0, Math.PI * 2);
    ctx.arc(cx + br - 14, cy + br - 14, 4, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = '#2f353d';
  }

  // Military stencil
  ctx.fillStyle = 'rgba(255, 224, 130, 0.72)';
  ctx.font = 'bold 44px sans-serif';
  ctx.textAlign = 'center';
  ctx.fillText('BB-SUPPLY', W / 2, W / 2 + 12);
  ctx.font = 'bold 20px sans-serif';
  ctx.fillStyle = 'rgba(255, 224, 130, 0.48)';
  ctx.fillText('AIR DROP · LOT 02', W / 2, W / 2 + 44);

  return {
    map: toTexture(cCol),
    bumpMap: toTexture(cBmp, { srgb: false }),
  };
}

function createPbrTile() {
  const W = 512;
  const rng = mulberry32(404);
  const cCol = makeCanvas(W, W);
  const cBmp = makeCanvas(W, W);
  const ctx = cCol.getContext('2d');
  const btx = cBmp.getContext('2d');

  ctx.fillStyle = '#8b8378';
  ctx.fillRect(0, 0, W, W);
  btx.fillStyle = '#2a2a2a';
  btx.fillRect(0, 0, W, W);

  const step = 128;
  for (let y = 0; y < W; y += step) {
    for (let x = 0; x < W; x += step) {
      const alt = ((x / step) + (y / step)) % 2 === 0;
      const base = alt ? 214 : 196;
      ctx.fillStyle = `rgb(${base},${base - 9},${base - 22})`;
      ctx.fillRect(x + 4, y + 4, step - 8, step - 8);
      btx.fillStyle = '#c8c8c8';
      btx.fillRect(x + 4, y + 4, step - 8, step - 8);

      // Subtle marble veining
      ctx.strokeStyle = alt ? 'rgba(130,120,104,0.22)' : 'rgba(245,238,225,0.25)';
      ctx.lineWidth = 2;
      ctx.beginPath();
      ctx.moveTo(x + 12 + rng() * 30, y + 10);
      ctx.bezierCurveTo(x + 48, y + 46, x + 76, y + 82, x + step - 14, y + step - 16);
      ctx.stroke();
    }
  }

  return {
    map: toTexture(cCol, { repeatX: 5, repeatY: 5 }),
    bumpMap: toTexture(cBmp, { repeatX: 5, repeatY: 5, srgb: false }),
  };
}

function createPbrWoodDeck() {
  const W = 512;
  const rng = mulberry32(505);
  const cCol = makeCanvas(W, W);
  const cBmp = makeCanvas(W, W);
  const ctx = cCol.getContext('2d');
  const btx = cBmp.getContext('2d');

  ctx.fillStyle = '#3a2618';
  ctx.fillRect(0, 0, W, W);
  btx.fillStyle = '#242424';
  btx.fillRect(0, 0, W, W);

  const ph = 42.66;
  for (let i = 0; i < 12; i++) {
    const y = i * ph;
    const t = (rng() - 0.5) * 26;
    ctx.fillStyle = `rgb(${150 + t},${102 + t * 0.7},${64 + t * 0.45})`;
    ctx.fillRect(0, y + 2, W, ph - 4);
    btx.fillStyle = '#bdbdbd';
    btx.fillRect(0, y + 2, W, ph - 4);
    for (let g = 0; g < 14; g++) {
      ctx.fillStyle = rng() > 0.5 ? 'rgba(62,38,18,0.18)' : 'rgba(215,170,120,0.1)';
      ctx.fillRect(0, y + 4 + rng() * (ph - 8), W, 1.5);
    }
  }

  return {
    map: toTexture(cCol, { repeatX: 3, repeatY: 4 }),
    bumpMap: toTexture(cBmp, { repeatX: 3, repeatY: 4, srgb: false }),
  };
}

function createPbrAsphalt() {
  const W = 512;
  const rng = mulberry32(606);
  const cCol = makeCanvas(W, W);
  const cBmp = makeCanvas(W, W);
  const ctx = cCol.getContext('2d');
  const btx = cBmp.getContext('2d');

  ctx.fillStyle = '#474542';
  ctx.fillRect(0, 0, W, W);
  btx.fillStyle = '#808080';
  btx.fillRect(0, 0, W, W);

  for (let i = 0; i < 12000; i++) {
    const x = rng() * W;
    const y = rng() * W;
    const v = 50 + Math.floor(rng() * 58);
    ctx.fillStyle = `rgb(${v},${v - 2},${v - 4})`;
    ctx.fillRect(x, y, 2, 2);
    btx.fillStyle = `rgb(${v * 2},${v * 2},${v * 2})`;
    btx.fillRect(x, y, 2, 2);
  }

  // Painted yellow center dashed lane stripe + worn white shoulders
  ctx.fillStyle = 'rgba(232, 224, 200, 0.45)';
  ctx.fillRect(14, 0, 10, W);
  ctx.fillRect(W - 24, 0, 10, W);
  ctx.fillStyle = 'rgba(245, 185, 50, 0.68)';
  for (let y = 16; y < W; y += 96) {
    ctx.fillRect(W / 2 - 5, y, 10, 52);
  }

  return {
    map: toTexture(cCol, { repeatX: 1, repeatY: 12 }),
    bumpMap: toTexture(cBmp, { repeatX: 1, repeatY: 12, srgb: false }),
  };
}

function createPbrSandbag() {
  const W = 256;
  const rng = mulberry32(707);
  const cCol = makeCanvas(W, W);
  const cBmp = makeCanvas(W, W);
  const ctx = cCol.getContext('2d');
  const btx = cBmp.getContext('2d');

  ctx.fillStyle = '#6c5d41';
  ctx.fillRect(0, 0, W, W);
  btx.fillStyle = '#202020';
  btx.fillRect(0, 0, W, W);

  for (let row = 0; row < 4; row++) {
    const off = row % 2 === 0 ? 0 : 64;
    for (let col = -1; col < 3; col++) {
      const x = col * 128 + off + 4;
      const y = row * 64 + 4;
      const g = ctx.createLinearGradient(x, y, x, y + 56);
      g.addColorStop(0, '#c2ae82');
      g.addColorStop(0.55, '#a89368');
      g.addColorStop(1, '#756344');
      ctx.fillStyle = g;
      ctx.beginPath();
      ctx.roundRect(x, y, 120, 56, 22);
      ctx.fill();

      const bg = btx.createRadialGradient(x + 60, y + 28, 6, x + 60, y + 28, 62);
      bg.addColorStop(0, '#f0f0f0');
      bg.addColorStop(1, '#343434');
      btx.fillStyle = bg;
      btx.beginPath();
      btx.roundRect(x, y, 120, 56, 22);
      btx.fill();
    }
  }
  for (let i = 0; i < 1600; i++) {
    ctx.fillStyle = 'rgba(70,56,34,0.14)';
    ctx.fillRect(rng() * W, rng() * W, 2, 2);
  }

  return {
    map: toTexture(cCol, { repeatX: 2, repeatY: 1 }),
    bumpMap: toTexture(cBmp, { repeatX: 2, repeatY: 1, srgb: false }),
  };
}

function createEyeSign() {
  const W = 1024;
  const H = 512;
  const c = makeCanvas(W, H);
  const ctx = c.getContext('2d');

  // Luxury dark brushed-gold frame
  const bg = ctx.createLinearGradient(0, 0, 0, H);
  bg.addColorStop(0, '#120f0d');
  bg.addColorStop(0.5, '#241811');
  bg.addColorStop(1, '#120e0b');
  ctx.fillStyle = bg;
  ctx.fillRect(0, 0, W, H);

  // Subtle horizontal brushed sheen
  for (let y = 0; y < H; y += 6) {
    ctx.fillStyle = y % 12 === 0 ? 'rgba(255,215,120,0.03)' : 'rgba(0,0,0,0.06)';
    ctx.fillRect(0, y, W, 3);
  }

  ctx.strokeStyle = '#f59e0b';
  ctx.lineWidth = 18;
  ctx.strokeRect(16, 16, W - 32, H - 32);
  ctx.strokeStyle = '#fef3c7';
  ctx.lineWidth = 4;
  ctx.strokeRect(32, 32, W - 64, H - 64);

  // Hero golden glowing eye
  const cx = W / 2;
  const cy = H * 0.44;
  const halo = ctx.createRadialGradient(cx, cy, 20, cx, cy, 340);
  halo.addColorStop(0, 'rgba(251, 191, 36, 0.5)');
  halo.addColorStop(1, 'rgba(251, 191, 36, 0)');
  ctx.fillStyle = halo;
  ctx.beginPath();
  ctx.arc(cx, cy, 340, 0, Math.PI * 2);
  ctx.fill();

  ctx.save();
  ctx.beginPath();
  ctx.moveTo(cx - 320, cy);
  ctx.quadraticCurveTo(cx, cy - 215, cx + 320, cy);
  ctx.quadraticCurveTo(cx, cy + 215, cx - 320, cy);
  ctx.closePath();
  const eyeG = ctx.createRadialGradient(cx, cy, 18, cx, cy, 280);
  eyeG.addColorStop(0, '#ffffff');
  eyeG.addColorStop(0.26, '#fef08a');
  eyeG.addColorStop(0.62, '#f59e0b');
  eyeG.addColorStop(1, '#78350f');
  ctx.fillStyle = eyeG;
  ctx.fill();
  ctx.lineWidth = 12;
  ctx.strokeStyle = '#fde68a';
  ctx.stroke();
  ctx.clip();

  // Radial sunburst iris rays
  ctx.strokeStyle = 'rgba(255, 255, 255, 0.25)';
  ctx.lineWidth = 5;
  for (let i = 0; i < 24; i++) {
    const a = (i / 24) * Math.PI * 2;
    ctx.beginPath();
    ctx.moveTo(cx + Math.cos(a) * 65, cy + Math.sin(a) * 65);
    ctx.lineTo(cx + Math.cos(a) * 260, cy + Math.sin(a) * 260);
    ctx.stroke();
  }
  ctx.restore();

  // Crisp cyan iris + dark pupil + studio catchlights
  const irisG = ctx.createRadialGradient(cx - 10, cy - 10, 6, cx, cy, 86);
  irisG.addColorStop(0, '#7dd3fc');
  irisG.addColorStop(0.55, '#0284c7');
  irisG.addColorStop(1, '#082f49');
  ctx.beginPath();
  ctx.arc(cx, cy, 84, 0, Math.PI * 2);
  ctx.fillStyle = irisG;
  ctx.fill();
  ctx.lineWidth = 8;
  ctx.strokeStyle = '#fef3c7';
  ctx.stroke();

  ctx.beginPath();
  ctx.arc(cx, cy, 38, 0, Math.PI * 2);
  ctx.fillStyle = '#07090d';
  ctx.fill();

  ctx.fillStyle = '#ffffff';
  ctx.beginPath();
  ctx.arc(cx + 26, cy - 26, 17, 0, Math.PI * 2);
  ctx.fill();
  ctx.beginPath();
  ctx.arc(cx - 18, cy + 20, 7, 0, Math.PI * 2);
  ctx.fill();

  // Brand title
  ctx.fillStyle = '#fef3c7';
  ctx.font = 'bold 74px sans-serif';
  ctx.textAlign = 'center';
  ctx.fillText('BIG BOSS HOUSE', cx, H - 56);

  return toTexture(c);
}

function createBrickAccent() {
  const W = 256;
  const rng = mulberry32(808);
  const cCol = makeCanvas(W, W);
  const cBmp = makeCanvas(W, W);
  const ctx = cCol.getContext('2d');
  const btx = cBmp.getContext('2d');

  ctx.fillStyle = '#c4bab0';
  ctx.fillRect(0, 0, W, W);
  btx.fillStyle = '#383838';
  btx.fillRect(0, 0, W, W);

  const bh = 32;
  const bw = 64;
  for (let r = 0; r < 8; r++) {
    const off = r % 2 === 0 ? 0 : -32;
    for (let c = 0; c < 6; c++) {
      const shade = (rng() - 0.5) * 28;
      ctx.fillStyle = `rgb(${156 + shade},${88 + shade * 0.6},${64 + shade * 0.5})`;
      ctx.fillRect(c * bw + off + 2, r * bh + 2, bw - 4, bh - 4);
      btx.fillStyle = '#cfcfcf';
      btx.fillRect(c * bw + off + 2, r * bh + 2, bw - 4, bh - 4);
    }
  }
  return {
    map: toTexture(cCol, { repeatX: 3, repeatY: 2 }),
    bumpMap: toTexture(cBmp, { repeatX: 3, repeatY: 2, srgb: false }),
  };
}

function createWaterCaustics() {
  const W = 512;
  const rng = mulberry32(909);
  const c = makeCanvas(W, W);
  const ctx = c.getContext('2d');
  const g = ctx.createLinearGradient(0, 0, W, W);
  g.addColorStop(0, '#0ea5c6');
  g.addColorStop(0.5, '#22c5e6');
  g.addColorStop(1, '#0888ab');
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, W, W);

  // Pool tile grid showing through water
  ctx.strokeStyle = 'rgba(200, 245, 255, 0.16)';
  ctx.lineWidth = 2;
  for (let i = 0; i <= W; i += 32) {
    ctx.beginPath();
    ctx.moveTo(i, 0);
    ctx.lineTo(i, W);
    ctx.stroke();
    ctx.beginPath();
    ctx.moveTo(0, i);
    ctx.lineTo(W, i);
    ctx.stroke();
  }

  // Sunlit water caustic ripples
  for (let i = 0; i < 85; i++) {
    ctx.strokeStyle = `rgba(220, 252, 255, ${0.18 + rng() * 0.25})`;
    ctx.lineWidth = 2 + rng() * 2;
    ctx.beginPath();
    ctx.ellipse(rng() * W, rng() * W, 18 + rng() * 34, 6 + rng() * 14, rng() * Math.PI, 0, Math.PI * 2);
    ctx.stroke();
  }

  return toTexture(c, { repeatX: 2, repeatY: 3 });
}

export function createPbrTextures() {
  return {
    grass: createPbrGrass(),
    concrete: createPbrConcrete(),
    crate: createPbrCrate(),
    tile: createPbrTile(),
    woodDeck: createPbrWoodDeck(),
    asphalt: createPbrAsphalt(),
    sandbag: createPbrSandbag(),
    brick: createBrickAccent(),
    eyeSign: createEyeSign(),
    water: createWaterCaustics(),
  };
}

// Generate an instant procedural sunlit sky PMREM environment map for crisp PBR reflections
export function buildSkyEnvironment(renderer) {
  try {
    const pmrem = new THREE.PMREMGenerator(renderer);
    const envScene = new THREE.Scene();
    const sky = new THREE.Mesh(
      new THREE.SphereGeometry(20, 16, 12),
      new THREE.ShaderMaterial({
        side: THREE.BackSide,
        uniforms: {
          top: { value: new THREE.Color(0x3a7bc8) },
          mid: { value: new THREE.Color(0xc2d8e8) },
          horizon: { value: new THREE.Color(0xf6dfb8) },
          ground: { value: new THREE.Color(0x565c3a) },
        },
        vertexShader: `
          varying vec3 vDir;
          void main() {
            vDir = normalize(position);
            gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
          }
        `,
        fragmentShader: `
          uniform vec3 top; uniform vec3 mid; uniform vec3 horizon; uniform vec3 ground;
          varying vec3 vDir;
          void main() {
            float y = vDir.y;
            vec3 c = y >= 0.0
              ? mix(horizon, mix(mid, top, smoothstep(0.18, 0.78, y)), smoothstep(0.0, 0.28, y))
              : mix(horizon, ground, smoothstep(0.0, -0.32, y));
            // Subtle sun hotspot
            float s = pow(max(0.0, dot(vDir, normalize(vec3(0.55, 0.55, -0.62)))), 36.0);
            c += vec3(1.0, 0.92, 0.7) * s * 1.4;
            gl_FragColor = vec4(c, 1.0);
          }
        `,
      })
    );
    envScene.add(sky);
    const envMap = pmrem.fromScene(envScene, 0.04).texture;
    pmrem.dispose();
    return envMap;
  } catch {
    return null;
  }
}

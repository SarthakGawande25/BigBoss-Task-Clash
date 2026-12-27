import * as THREE from '../vendor/three.module.min.js';
import { getCharacter } from './characters.js';

function makeLabelCanvas() {
  const c = document.createElement('canvas');
  c.width = 256;
  c.height = 68;
  return c;
}

function drawNameplate(canvas, name, team, hp, shield, isBot) {
  const ctx = canvas.getContext('2d');
  ctx.clearRect(0, 0, canvas.width, canvas.height);

  ctx.fillStyle = 'rgba(10, 12, 16, 0.78)';
  ctx.beginPath();
  ctx.roundRect(14, 4, 228, 56, 8);
  ctx.fill();

  ctx.fillStyle = team === 'blue' ? '#38bdf8' : '#f43f5e';
  ctx.beginPath();
  ctx.arc(32, 23, 7, 0, Math.PI * 2);
  ctx.fill();

  ctx.fillStyle = '#f8fafc';
  ctx.font = 'bold 20px sans-serif';
  ctx.textAlign = 'left';
  ctx.fillText((isBot ? `${name} [AI]` : name).slice(0, 15), 46, 30);

  const bx = 26, by = 39, bw = 204, bh = 8;
  ctx.fillStyle = 'rgba(255,255,255,0.16)';
  ctx.fillRect(bx, by, bw, bh);
  const hpFrac = Math.max(0, Math.min(1, hp / 100));
  ctx.fillStyle = hpFrac > 0.5 ? '#22c55e' : hpFrac > 0.25 ? '#f59e0b' : '#ef4444';
  ctx.fillRect(bx, by, bw * hpFrac, bh);

  const shFrac = Math.max(0, Math.min(1, shield / 100));
  if (shFrac > 0) {
    ctx.fillStyle = '#38bdf8';
    ctx.fillRect(bx, by + 10, bw * shFrac, 4);
  }
}

function makeBubbleSprite(text, color) {
  const c = document.createElement('canvas');
  c.width = 460;
  c.height = 118;
  const ctx = c.getContext('2d');
  ctx.clearRect(0, 0, c.width, c.height);

  ctx.fillStyle = 'rgba(13, 16, 22, 0.94)';
  ctx.strokeStyle = color || '#f59e0b';
  ctx.lineWidth = 4;
  ctx.beginPath();
  ctx.roundRect(12, 10, 436, 78, 16);
  ctx.fill();
  ctx.stroke();

  ctx.beginPath();
  ctx.moveTo(216, 88);
  ctx.lineTo(230, 110);
  ctx.lineTo(244, 88);
  ctx.closePath();
  ctx.fill();
  ctx.stroke();

  ctx.fillStyle = '#fef3c7';
  ctx.font = 'bold 21px sans-serif';
  ctx.textAlign = 'center';
  const words = text.split(' ');
  let l1 = '', l2 = '';
  for (const w of words) {
    if ((l1 + ' ' + w).trim().length <= 34) l1 = (l1 + ' ' + w).trim();
    else l2 = (l2 + ' ' + w).trim();
  }
  if (l2) {
    ctx.fillText(l1, 230, 42);
    ctx.fillText(l2.slice(0, 36), 230, 70);
  } else {
    ctx.fillText(l1, 230, 56);
  }

  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  const sprite = new THREE.Sprite(new THREE.SpriteMaterial({ map: tex, transparent: true, depthTest: false }));
  sprite.scale.set(4.8, 1.24, 1);
  sprite.position.set(0, 3.55, 0);
  sprite.renderOrder = 999;
  return sprite;
}

function buildWeaponMesh(weaponId, metalMat, darkMat, goldMat) {
  const g = new THREE.Group();
  if (weaponId === 'awm') {
    // Long precision bolt-action sniper with scope & olive stock
    const stock = new THREE.Mesh(new THREE.BoxGeometry(0.085, 0.13, 0.52), new THREE.MeshStandardMaterial({ color: 0x3b4d32, roughness: 0.7 }));
    stock.position.set(0, -0.01, -0.14);
    const receiver = new THREE.Mesh(new THREE.BoxGeometry(0.09, 0.12, 0.42), metalMat);
    receiver.position.set(0, 0.02, -0.34);
    const barrel = new THREE.Mesh(new THREE.CylinderGeometry(0.022, 0.028, 0.72, 10), darkMat);
    barrel.rotation.x = Math.PI / 2;
    barrel.position.set(0, 0.03, -0.86);
    const scope = new THREE.Mesh(new THREE.CylinderGeometry(0.038, 0.034, 0.34, 12), darkMat);
    scope.rotation.x = Math.PI / 2;
    scope.position.set(0, 0.12, -0.34);
    const lens = new THREE.Mesh(new THREE.CylinderGeometry(0.031, 0.031, 0.02, 12), new THREE.MeshBasicMaterial({ color: 0x38bdf8 }));
    lens.rotation.x = Math.PI / 2;
    lens.position.set(0, 0.12, -0.51);
    g.add(stock, receiver, barrel, scope, lens);
  } else if (weaponId === 's12k') {
    // Chunky tactical breach shotgun
    const body = new THREE.Mesh(new THREE.BoxGeometry(0.115, 0.15, 0.56), darkMat);
    body.position.set(0, 0, -0.24);
    const barrel = new THREE.Mesh(new THREE.CylinderGeometry(0.042, 0.042, 0.46, 12), metalMat);
    barrel.rotation.x = Math.PI / 2;
    barrel.position.set(0, 0.03, -0.62);
    const mag = new THREE.Mesh(new THREE.BoxGeometry(0.075, 0.2, 0.12), goldMat);
    mag.position.set(0, -0.13, -0.3);
    g.add(body, barrel, mag);
  } else {
    // M416-BB tactical assault rifle with red-dot optic & curved mag
    const body = new THREE.Mesh(new THREE.BoxGeometry(0.095, 0.14, 0.54), metalMat);
    body.position.set(0, 0.01, -0.24);
    const rail = new THREE.Mesh(new THREE.BoxGeometry(0.06, 0.035, 0.38), goldMat);
    rail.position.set(0, 0.085, -0.25);
    const optic = new THREE.Mesh(new THREE.BoxGeometry(0.065, 0.065, 0.12), darkMat);
    optic.position.set(0, 0.125, -0.2);
    const barrel = new THREE.Mesh(new THREE.CylinderGeometry(0.024, 0.026, 0.4, 10), darkMat);
    barrel.rotation.x = Math.PI / 2;
    barrel.position.set(0, 0.025, -0.68);
    const mag = new THREE.Mesh(new THREE.BoxGeometry(0.055, 0.21, 0.09), darkMat);
    mag.position.set(0, -0.12, -0.28);
    mag.rotation.x = 0.22;
    g.add(body, rail, optic, barrel, mag);
  }

  g.traverse((m) => { if (m.isMesh) m.castShadow = true; });
  return g;
}

export class FighterRig {
  constructor(characterId, options = {}) {
    this.character = getCharacter(characterId);
    this.name = options.name || this.character.shortName;
    this.team = options.team || 'blue';
    this.isSelf = !!options.isSelf;
    this.isBot = !!options.isBot;
    this.showLabel = options.showLabel !== false;
    this.weaponId = options.weaponId || 'm416';

    this.group = new THREE.Group();
    this.body = new THREE.Group();
    const s = this.character.scale || 1.0;
    this.body.scale.setScalar(s);
    this.group.add(this.body);

    this.emoteTimer = 0;
    this.emoteId = 'default';
    this.bubbleSprite = null;
    this.bubbleTimer = 0;
    this.recoilTimer = 0;
    this.reloadTimer = 0;
    this.hitFlashTimer = 0;
    this.walkPhase = Math.random() * 10;

    this._buildMesh();
  }

  _buildMesh() {
    const o = this.character.outfit;
    const teamHex = this.team === 'blue' ? 0x0ea5e9 : 0xf43f5e;
    const accentHex = new THREE.Color(this.character.color).getHex();

    const jacketMat = new THREE.MeshStandardMaterial({ color: o.jacket, roughness: 0.65, metalness: 0.14 });
    const shirtMat = new THREE.MeshStandardMaterial({ color: o.shirt, roughness: 0.82 });
    const pantsMat = new THREE.MeshStandardMaterial({ color: o.pants, roughness: 0.8 });
    const bootMat = new THREE.MeshStandardMaterial({ color: o.boots, roughness: 0.45, metalness: 0.28 });
    const skinMat = new THREE.MeshStandardMaterial({ color: o.skin, roughness: 0.58 });
    const hairMat = new THREE.MeshStandardMaterial({ color: o.hair, roughness: 0.78 });
    const teamMat = new THREE.MeshStandardMaterial({
      color: teamHex,
      emissive: teamHex,
      emissiveIntensity: 0.42,
      roughness: 0.35,
    });
    const vestMat = new THREE.MeshStandardMaterial({ color: 0x262a2e, roughness: 0.7, metalness: 0.22 });
    const metalMat = new THREE.MeshStandardMaterial({ color: 0x3b424c, roughness: 0.3, metalness: 0.86 });
    const darkMat = new THREE.MeshStandardMaterial({ color: 0x16191e, roughness: 0.42, metalness: 0.72 });
    const goldMat = new THREE.MeshStandardMaterial({ color: accentHex, roughness: 0.22, metalness: 0.88, emissive: accentHex, emissiveIntensity: 0.2 });

    this._weaponMats = { metalMat, darkMat, goldMat };

    // Soft contact shadow + crisp ground team ring
    const shadow = new THREE.Mesh(
      new THREE.CircleGeometry(0.56, 24),
      new THREE.MeshBasicMaterial({ color: 0x000000, transparent: true, opacity: 0.34, depthWrite: false })
    );
    shadow.rotation.x = -Math.PI / 2;
    shadow.position.y = 0.03;
    this.group.add(shadow);

    const ring = new THREE.Mesh(
      new THREE.RingGeometry(0.58, 0.7, 32),
      new THREE.MeshBasicMaterial({ color: teamHex, side: THREE.DoubleSide, transparent: true, opacity: this.isSelf ? 0.82 : 0.55 })
    );
    ring.rotation.x = -Math.PI / 2;
    ring.position.y = 0.04;
    this.group.add(ring);

    // Sculpted Capsule Legs + Kneepads + Tactical Boots
    const buildLeg = (sideX) => {
      const leg = new THREE.Group();
      leg.position.set(sideX, 0.9, 0);
      const limb = new THREE.Mesh(new THREE.CapsuleGeometry(0.105, 0.56, 6, 12), pantsMat);
      limb.position.y = -0.36;
      limb.castShadow = true;
      const knee = new THREE.Mesh(new THREE.SphereGeometry(0.088, 10, 8), vestMat);
      knee.position.set(0, -0.38, -0.07);
      const boot = new THREE.Mesh(new THREE.BoxGeometry(0.2, 0.17, 0.3), bootMat);
      boot.position.set(0, -0.78, -0.04);
      boot.castShadow = true;
      leg.add(limb, knee, boot);
      return leg;
    };
    this.leftLeg = buildLeg(-0.165);
    this.rightLeg = buildLeg(0.165);
    this.body.add(this.leftLeg, this.rightLeg);

    // Sculpted Torso + Tactical Level-3 Armor Vest + Level-3 Backpack
    this.torso = new THREE.Group();
    this.torso.position.set(0, 1.28, 0);

    const pelvis = new THREE.Mesh(new THREE.CylinderGeometry(0.24, 0.22, 0.24, 14), pantsMat);
    pelvis.scale.set(1.12, 1, 0.78);
    pelvis.position.y = -0.34;
    pelvis.castShadow = true;

    const chest = new THREE.Mesh(new THREE.CylinderGeometry(0.31, 0.24, 0.64, 16), jacketMat);
    chest.scale.set(1.06, 1, 0.68);
    chest.castShadow = true;
    chest.receiveShadow = true;

    const collar = new THREE.Mesh(new THREE.TorusGeometry(0.15, 0.045, 8, 16), jacketMat);
    collar.rotation.x = Math.PI / 2;
    collar.position.set(0, 0.31, 0);

    const innerShirt = new THREE.Mesh(new THREE.CylinderGeometry(0.12, 0.11, 0.56, 10), shirtMat);
    innerShirt.scale.set(1.0, 1.0, 0.32);
    innerShirt.position.set(0, 0.02, -0.17);

    // Armored plate carrier + ammo pouches
    const vest = new THREE.Mesh(new THREE.BoxGeometry(0.46, 0.42, 0.37), vestMat);
    vest.position.set(0, -0.02, 0);
    vest.castShadow = true;
    for (const px of [-0.14, 0, 0.14]) {
      const pouch = new THREE.Mesh(new THREE.BoxGeometry(0.1, 0.12, 0.06), darkMat);
      pouch.position.set(px, -0.12, -0.2);
      vest.add(pouch);
    }

    // Level-3 PUBG Backpack with rolled sleeping pad & radio antenna
    const pack = new THREE.Mesh(new THREE.BoxGeometry(0.4, 0.48, 0.22), new THREE.MeshStandardMaterial({ color: 0x3f3c33, roughness: 0.82 }));
    pack.position.set(0, 0.02, 0.26);
    pack.castShadow = true;
    const packStripe = new THREE.Mesh(new THREE.BoxGeometry(0.36, 0.065, 0.235), teamMat);
    packStripe.position.set(0, 0.11, 0.26);
    const bedroll = new THREE.Mesh(new THREE.CylinderGeometry(0.065, 0.065, 0.42, 10), new THREE.MeshStandardMaterial({ color: 0x5c5342, roughness: 0.9 }));
    bedroll.rotation.z = Math.PI / 2;
    bedroll.position.set(0, 0.29, 0.25);
    const antenna = new THREE.Mesh(new THREE.CylinderGeometry(0.009, 0.012, 0.56, 6), metalMat);
    antenna.position.set(0.14, 0.48, 0.28);

    // Tactical belt + gold buckle
    const belt = new THREE.Mesh(new THREE.CylinderGeometry(0.26, 0.26, 0.08, 16), darkMat);
    belt.scale.set(1.12, 1, 0.78);
    belt.position.y = -0.26;
    const buckle = new THREE.Mesh(new THREE.BoxGeometry(0.13, 0.085, 0.08), goldMat);
    buckle.position.set(0, -0.26, -0.21);

    this.torso.add(pelvis, chest, collar, innerShirt, vest, pack, packStripe, bedroll, antenna, belt, buckle);
    this.body.add(this.torso);

    // Sculpted Rounded Head + Neck + Facial Features
    this.head = new THREE.Group();
    this.head.position.set(0, 1.82, 0);

    const neck = new THREE.Mesh(new THREE.CylinderGeometry(0.095, 0.11, 0.16, 12), skinMat);
    neck.position.y = -0.18;
    const skull = new THREE.Mesh(new THREE.SphereGeometry(0.205, 18, 16), skinMat);
    skull.scale.set(0.92, 1.08, 0.98);
    skull.castShadow = true;

    // Ears
    const lEar = new THREE.Mesh(new THREE.SphereGeometry(0.042, 8, 8), skinMat);
    lEar.position.set(-0.185, 0.0, 0);
    const rEar = lEar.clone();
    rEar.position.x = 0.185;

    // Nose
    const nose = new THREE.Mesh(new THREE.ConeGeometry(0.028, 0.068, 6), skinMat);
    nose.rotation.x = -Math.PI / 2;
    nose.position.set(0, -0.01, -0.21);

    // Eyes & eyebrows
    const eyeMat = new THREE.MeshBasicMaterial({ color: 0x111111 });
    const lEye = new THREE.Mesh(new THREE.SphereGeometry(0.024, 8, 8), eyeMat);
    lEye.position.set(-0.072, 0.03, -0.18);
    const rEye = lEye.clone();
    rEye.position.x = 0.072;

    this.head.add(neck, skull, lEar, rEar, nose, lEye, rEye);

    // Beard sculpting
    if (o.beard) {
      const beard = new THREE.Mesh(new THREE.SphereGeometry(0.18, 14, 10, 0, Math.PI * 2, Math.PI * 0.56, Math.PI * 0.44), hairMat);
      beard.scale.set(0.94, 0.95, 0.96);
      beard.position.set(0, -0.04, -0.035);
      this.head.add(beard);
    }

    // Distinct sculpted hairstyles per Bigg Boss legend
    const hairCrown = new THREE.Mesh(new THREE.SphereGeometry(0.214, 16, 12, 0, Math.PI * 2, 0, Math.PI * 0.52), hairMat);
    hairCrown.scale.set(0.94, 1.0, 1.0);
    hairCrown.position.y = 0.035;
    hairCrown.castShadow = true;
    this.head.add(hairCrown);

    if (o.hairStyle === 'longWave') {
      const back = new THREE.Mesh(new THREE.CapsuleGeometry(0.16, 0.28, 6, 12), hairMat);
      back.position.set(0, -0.14, 0.13);
      this.head.add(back);
    } else if (o.hairStyle === 'spiky') {
      const spike = new THREE.Mesh(new THREE.ConeGeometry(0.16, 0.18, 8), hairMat);
      spike.position.set(0, 0.24, -0.03);
      spike.rotation.x = -0.25;
      this.head.add(spike);
    } else if (o.hairStyle === 'bun') {
      const bun = new THREE.Mesh(new THREE.SphereGeometry(0.1, 12, 10), hairMat);
      bun.position.set(0, 0.14, 0.2);
      this.head.add(bun);
    } else if (o.hairStyle === 'curly') {
      for (const [cx, cy, cz] of [[-0.08, 0.21, -0.04], [0.08, 0.21, -0.04], [0, 0.23, 0.05]]) {
        const puff = new THREE.Mesh(new THREE.SphereGeometry(0.11, 10, 10), hairMat);
        puff.position.set(cx, cy, cz);
        this.head.add(puff);
      }
    } else if (o.hairStyle === 'dreads') {
      for (let i = 0; i < 6; i++) {
        const a = (i / 6) * Math.PI * 1.4 - 0.7;
        const dr = new THREE.Mesh(new THREE.CapsuleGeometry(0.032, 0.28, 4, 6), hairMat);
        dr.position.set(Math.sin(a) * 0.17, -0.02, Math.cos(a) * 0.15 + 0.02);
        this.head.add(dr);
      }
    }

    // Accessories
    if (o.accessory === 'shades' || o.accessory === 'specs') {
      const glassMat = new THREE.MeshStandardMaterial({
        color: o.accessory === 'shades' ? 0x0b1220 : 0x38bdf8,
        roughness: 0.06,
        metalness: 0.96,
      });
      const lens = new THREE.Mesh(new THREE.BoxGeometry(0.32, 0.075, 0.04), glassMat);
      lens.position.set(0, 0.03, -0.195);
      this.head.add(lens);
    } else if (o.accessory === 'headband') {
      const band = new THREE.Mesh(new THREE.TorusGeometry(0.195, 0.032, 8, 20), teamMat);
      band.rotation.x = Math.PI / 2;
      band.position.y = 0.095;
      this.head.add(band);
    } else if (o.accessory === 'chain') {
      const chain = new THREE.Mesh(new THREE.TorusGeometry(0.17, 0.026, 8, 24), goldMat);
      chain.rotation.x = Math.PI / 2.2;
      chain.position.set(0, -0.26, -0.07);
      this.head.add(chain);
    }

    this.body.add(this.head);

    // Sculpted Capsule Arms with shoulder pads & tactical gloves
    const buildArm = (sideX) => {
      const arm = new THREE.Group();
      arm.position.set(sideX, 1.5, 0);
      const shoulder = new THREE.Mesh(new THREE.SphereGeometry(0.115, 10, 10), jacketMat);
      const sleeve = new THREE.Mesh(new THREE.CapsuleGeometry(0.082, 0.44, 6, 10), jacketMat);
      sleeve.position.y = -0.26;
      sleeve.castShadow = true;
      const band = new THREE.Mesh(new THREE.CylinderGeometry(0.092, 0.092, 0.085, 12), teamMat);
      band.position.y = -0.12;
      const glove = new THREE.Mesh(new THREE.SphereGeometry(0.076, 10, 10), darkMat);
      glove.position.y = -0.56;
      arm.add(shoulder, sleeve, band, glove);
      return arm;
    };
    this.leftArm = buildArm(-0.37);
    this.rightArm = buildArm(0.37);

    // Weapon mount
    this.weaponMount = new THREE.Group();
    this.weaponMount.position.set(0, -0.45, -0.08);
    this.weaponMount.rotation.x = Math.PI / 2;
    this.rightArm.add(this.weaponMount);
    this.setWeapon(this.weaponId);

    // Dynamic muzzle flash + brief point light
    this.muzzleFlash = new THREE.Mesh(
      new THREE.OctahedronGeometry(0.24, 1),
      new THREE.MeshBasicMaterial({ color: 0xffe47a, transparent: true, opacity: 0.94 })
    );
    this.muzzleFlash.position.set(0, 0.03, -0.94);
    this.muzzleFlash.visible = false;
    this.weaponMount.add(this.muzzleFlash);

    this.body.add(this.leftArm, this.rightArm);

    // Emote aura ring
    this.emoteAura = new THREE.Mesh(
      new THREE.RingGeometry(0.88, 1.12, 36),
      new THREE.MeshBasicMaterial({ color: accentHex, side: THREE.DoubleSide, transparent: true, opacity: 0 })
    );
    this.emoteAura.rotation.x = -Math.PI / 2;
    this.emoteAura.position.y = 0.08;
    this.group.add(this.emoteAura);

    // Floating Nameplate
    if (this.showLabel && !this.isSelf) {
      this.labelCanvas = makeLabelCanvas();
      this.labelTex = new THREE.CanvasTexture(this.labelCanvas);
      this.labelTex.colorSpace = THREE.SRGBColorSpace;
      drawNameplate(this.labelCanvas, this.name, this.team, 100, 35, this.isBot);
      this.labelSprite = new THREE.Sprite(new THREE.SpriteMaterial({ map: this.labelTex, transparent: true, depthTest: false }));
      this.labelSprite.scale.set(2.4, 0.64, 1);
      this.labelSprite.position.set(0, 2.52, 0);
      this.labelSprite.renderOrder = 500;
      this.group.add(this.labelSprite);
    }

    this.materials = [jacketMat, shirtMat, pantsMat, vestMat];
  }

  setWeapon(weaponId) {
    this.weaponId = weaponId;
    while (this.weaponMount.children.length > 0) {
      const child = this.weaponMount.children[0];
      if (child === this.muzzleFlash) break;
      this.weaponMount.remove(child);
    }
    const { metalMat, darkMat, goldMat } = this._weaponMats;
    const mesh = buildWeaponMesh(weaponId, metalMat, darkMat, goldMat);
    this.weaponMount.add(mesh);
    if (this.muzzleFlash) {
      this.muzzleFlash.position.z = weaponId === 'awm' ? -1.24 : weaponId === 's12k' ? -0.9 : -0.92;
    }
  }

  updateLabel(hp, shield) {
    if (!this.labelCanvas || !this.labelTex) return;
    drawNameplate(this.labelCanvas, this.name, this.team, hp, shield, this.isBot);
    this.labelTex.needsUpdate = true;
  }

  triggerMuzzle() {
    this.recoilTimer = 0.1;
    this.muzzleFlash.visible = true;
    this.muzzleFlash.rotation.z = Math.random() * Math.PI;
  }

  triggerReload(sec = 1.6) {
    this.reloadTimer = sec;
  }

  triggerHitFlash() {
    this.hitFlashTimer = 0.12;
  }

  triggerEmote(emoteId) {
    this.emoteId = emoteId || this.character.emote.id;
    this.emoteTimer = 2.8;
  }

  showDialogueBubble(line) {
    if (this.bubbleSprite) {
      this.group.remove(this.bubbleSprite);
      this.bubbleSprite.material.map.dispose();
      this.bubbleSprite.material.dispose();
      this.bubbleSprite = null;
    }
    this.bubbleSprite = makeBubbleSprite(line, this.character.color);
    this.group.add(this.bubbleSprite);
    this.bubbleTimer = 3.8;
  }

  animate(dt, { moving = false, sprint = false, crouch = false, alive = true, aimPitch = 0, time = 0 } = {}) {
    if (this.recoilTimer > 0) {
      this.recoilTimer -= dt;
      if (this.recoilTimer <= 0) this.muzzleFlash.visible = false;
    }
    if (this.reloadTimer > 0) this.reloadTimer -= dt;

    if (this.hitFlashTimer > 0) {
      this.hitFlashTimer -= dt;
      const em = this.hitFlashTimer > 0 ? 0xff4444 : 0x000000;
      const ei = this.hitFlashTimer > 0 ? 0.55 : 0;
      for (const m of this.materials) {
        m.emissive.setHex(em);
        m.emissiveIntensity = ei;
      }
    }

    if (this.bubbleTimer > 0) {
      this.bubbleTimer -= dt;
      if (this.bubbleTimer <= 0 && this.bubbleSprite) {
        this.group.remove(this.bubbleSprite);
        this.bubbleSprite.material.map.dispose();
        this.bubbleSprite.material.dispose();
        this.bubbleSprite = null;
      }
    }

    if (!alive) {
      this.body.rotation.x = THREE.MathUtils.lerp(this.body.rotation.x, Math.PI / 2, dt * 8);
      this.body.position.y = THREE.MathUtils.lerp(this.body.position.y, 0.25, dt * 8);
      this.emoteAura.material.opacity = 0;
      return;
    }

    this.body.rotation.x = THREE.MathUtils.lerp(this.body.rotation.x, sprint ? -0.14 : 0, dt * 10);
    const targetY = crouch ? -0.34 : 0;
    this.body.position.y = THREE.MathUtils.lerp(this.body.position.y, targetY, dt * 12);

    if (this.emoteTimer > 0) {
      this.emoteTimer -= dt;
      const t = time * 8.6;
      this.emoteAura.material.opacity = 0.6 * Math.min(1, this.emoteTimer);
      this.emoteAura.scale.setScalar(1 + Math.sin(t) * 0.14);

      if (this.emoteId === 'bhangra_bounce') {
        this.body.position.y = Math.abs(Math.sin(t * 0.9)) * 0.34;
        this.leftArm.rotation.x = -2.4 + Math.sin(t * 1.4) * 0.45;
        this.rightArm.rotation.x = -2.4 - Math.sin(t * 1.4) * 0.45;
        this.leftArm.rotation.z = -0.35;
        this.rightArm.rotation.z = 0.35;
        this.torso.rotation.y = Math.sin(t * 0.5) * 0.28;
      } else if (this.emoteId === 'runway_twirl' || this.emoteId === 'mirror_pose') {
        this.body.rotation.y = (2.8 - this.emoteTimer) * 5.2;
        this.leftArm.rotation.x = -1.6;
        this.rightArm.rotation.x = -1.6;
        this.leftArm.rotation.z = -0.9;
        this.rightArm.rotation.z = 0.9;
      } else if (this.emoteId === 'mic_salute') {
        this.torso.rotation.x = 0.45 * Math.sin(Math.min(1, this.emoteTimer) * Math.PI);
        this.rightArm.rotation.x = -1.2;
        this.leftArm.rotation.x = -0.4;
      } else if (this.emoteId === 'swag_walk') {
        this.leftArm.rotation.x = -1.1;
        this.rightArm.rotation.x = -1.1;
        this.leftArm.rotation.z = 0.55;
        this.rightArm.rotation.z = -0.55;
        this.head.rotation.y = Math.sin(t * 0.5) * 0.35;
      } else {
        this.body.position.y = Math.abs(Math.sin(t * 0.7)) * 0.16;
        this.leftArm.rotation.x = -1.5;
        this.rightArm.rotation.x = -1.5;
        this.leftArm.rotation.z = -0.75 + Math.sin(t) * 0.18;
        this.rightArm.rotation.z = 0.75 - Math.sin(t) * 0.18;
      }
      return;
    }

    this.emoteAura.material.opacity = THREE.MathUtils.lerp(this.emoteAura.material.opacity, 0, dt * 8);
    this.body.rotation.y = THREE.MathUtils.lerp(this.body.rotation.y, 0, dt * 10);
    this.torso.rotation.x = THREE.MathUtils.lerp(this.torso.rotation.x, crouch ? 0.18 : 0, dt * 10);
    this.torso.rotation.y = THREE.MathUtils.lerp(this.torso.rotation.y, 0, dt * 10);
    this.head.rotation.y = THREE.MathUtils.lerp(this.head.rotation.y, 0, dt * 10);
    this.leftArm.rotation.z = THREE.MathUtils.lerp(this.leftArm.rotation.z, 0, dt * 10);
    this.rightArm.rotation.z = THREE.MathUtils.lerp(this.rightArm.rotation.z, 0, dt * 10);

    if (moving) {
      const rate = sprint ? 14.5 : crouch ? 6.5 : 10.2;
      const amp = sprint ? 0.72 : crouch ? 0.32 : 0.52;
      this.walkPhase += dt * rate;
      const s = Math.sin(this.walkPhase);
      this.leftLeg.rotation.x = s * amp;
      this.rightLeg.rotation.x = -s * amp;
      this.leftArm.rotation.x = -s * amp * 0.65;
      this.body.position.y += Math.abs(Math.cos(this.walkPhase)) * (sprint ? 0.09 : 0.05);
    } else {
      this.leftLeg.rotation.x = THREE.MathUtils.lerp(this.leftLeg.rotation.x, 0, dt * 10);
      this.rightLeg.rotation.x = THREE.MathUtils.lerp(this.rightLeg.rotation.x, 0, dt * 10);
      // Subtle breathing idle
      this.leftArm.rotation.x = THREE.MathUtils.lerp(this.leftArm.rotation.x, -0.08 + Math.sin(time * 2.1) * 0.035, dt * 6);
    }

    const reloadDip = this.reloadTimer > 0 ? -0.55 : 0;
    const recoilKick = this.recoilTimer > 0 ? 0.22 : 0;
    this.rightArm.rotation.x = THREE.MathUtils.lerp(
      this.rightArm.rotation.x,
      Math.PI / 2 - 0.12 + aimPitch * 0.65 + recoilKick + reloadDip,
      dt * 18
    );
  }
}

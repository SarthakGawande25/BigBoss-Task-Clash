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

  // Subtle dark pill behind name
  ctx.fillStyle = 'rgba(10, 12, 16, 0.72)';
  ctx.beginPath();
  ctx.roundRect(14, 4, 228, 56, 8);
  ctx.fill();

  // Team dot
  ctx.fillStyle = team === 'blue' ? '#38bdf8' : '#f43f5e';
  ctx.beginPath();
  ctx.arc(32, 23, 7, 0, Math.PI * 2);
  ctx.fill();

  // Name
  ctx.fillStyle = '#f8fafc';
  ctx.font = 'bold 20px sans-serif';
  ctx.textAlign = 'left';
  const label = isBot ? `${name} [AI]` : name;
  ctx.fillText(label.slice(0, 15), 46, 30);

  // HP Bar
  const bx = 26;
  const by = 39;
  const bw = 204;
  const bh = 8;
  ctx.fillStyle = 'rgba(255,255,255,0.16)';
  ctx.fillRect(bx, by, bw, bh);
  const hpFrac = Math.max(0, Math.min(1, hp / 100));
  ctx.fillStyle = hpFrac > 0.5 ? '#22c55e' : hpFrac > 0.25 ? '#f59e0b' : '#ef4444';
  ctx.fillRect(bx, by, bw * hpFrac, bh);

  // Shield strip underneath
  const shFrac = Math.max(0, Math.min(1, shield / 100));
  if (shFrac > 0) {
    ctx.fillStyle = '#38bdf8';
    ctx.fillRect(bx, by + 10, bw * shFrac, 4);
  }
}

function makeBubbleSprite(text, color) {
  const c = document.createElement('canvas');
  c.width = 420;
  c.height = 110;
  const ctx = c.getContext('2d');
  ctx.clearRect(0, 0, c.width, c.height);

  ctx.fillStyle = 'rgba(15, 18, 24, 0.92)';
  ctx.strokeStyle = color || '#f59e0b';
  ctx.lineWidth = 4;
  ctx.beginPath();
  ctx.roundRect(12, 10, 396, 74, 16);
  ctx.fill();
  ctx.stroke();

  // Tail triangle
  ctx.beginPath();
  ctx.moveTo(196, 84);
  ctx.lineTo(210, 104);
  ctx.lineTo(224, 84);
  ctx.closePath();
  ctx.fill();
  ctx.stroke();

  ctx.fillStyle = '#fef3c7';
  ctx.font = 'bold 21px sans-serif';
  ctx.textAlign = 'center';
  // Wrap into up to 2 lines
  const words = text.split(' ');
  let line1 = '';
  let line2 = '';
  for (const w of words) {
    if ((line1 + ' ' + w).trim().length <= 32) {
      line1 = (line1 + ' ' + w).trim();
    } else {
      line2 = (line2 + ' ' + w).trim();
    }
  }
  if (line2) {
    ctx.fillText(line1, 210, 41);
    ctx.fillText(line2.slice(0, 34), 210, 68);
  } else {
    ctx.fillText(line1, 210, 54);
  }

  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  const mat = new THREE.SpriteMaterial({ map: tex, transparent: true, depthTest: false });
  const sprite = new THREE.Sprite(mat);
  sprite.scale.set(4.6, 1.2, 1);
  sprite.position.set(0, 3.65, 0);
  sprite.renderOrder = 999;
  return sprite;
}

export class FighterRig {
  constructor(characterId, options = {}) {
    this.character = getCharacter(characterId);
    this.name = options.name || this.character.shortName;
    this.team = options.team || 'blue';
    this.isSelf = !!options.isSelf;
    this.isBot = !!options.isBot;
    this.showLabel = options.showLabel !== false;

    this.group = new THREE.Group();
    this.body = new THREE.Group();
    this.group.add(this.body);

    this.emoteTimer = 0;
    this.emoteId = 'default';
    this.bubbleSprite = null;
    this.bubbleTimer = 0;
    this.recoilTimer = 0;
    this.hitFlashTimer = 0;
    this.walkPhase = Math.random() * 10;

    this._buildMesh();
  }

  _buildMesh() {
    const o = this.character.outfit;
    const teamHex = this.team === 'blue' ? 0x0ea5e9 : 0xf43f5e;
    const accentHex = new THREE.Color(this.character.color).getHex();

    const jacketMat = new THREE.MeshStandardMaterial({ color: o.jacket, roughness: 0.72, metalness: 0.1 });
    const shirtMat = new THREE.MeshStandardMaterial({ color: o.shirt, roughness: 0.85 });
    const pantsMat = new THREE.MeshStandardMaterial({ color: o.pants, roughness: 0.86 });
    const bootMat = new THREE.MeshStandardMaterial({ color: o.boots, roughness: 0.6, metalness: 0.15 });
    const skinMat = new THREE.MeshStandardMaterial({ color: o.skin, roughness: 0.7 });
    const hairMat = new THREE.MeshStandardMaterial({ color: o.hair, roughness: 0.82 });
    const teamMat = new THREE.MeshStandardMaterial({
      color: teamHex,
      emissive: teamHex,
      emissiveIntensity: 0.35,
      roughness: 0.4,
    });
    const vestMat = new THREE.MeshStandardMaterial({ color: 0x2f3430, roughness: 0.78 });
    const metalMat = new THREE.MeshStandardMaterial({ color: 0x27272a, roughness: 0.32, metalness: 0.8 });
    const goldMat = new THREE.MeshStandardMaterial({ color: accentHex, roughness: 0.25, metalness: 0.82, emissive: accentHex, emissiveIntensity: 0.22 });

    // Contact shadow disc
    const shadow = new THREE.Mesh(
      new THREE.CircleGeometry(0.55, 20),
      new THREE.MeshBasicMaterial({ color: 0x000000, transparent: true, opacity: 0.35, depthWrite: false })
    );
    shadow.rotation.x = -Math.PI / 2;
    shadow.position.y = 0.03;
    this.group.add(shadow);

    // Subtle team ring on ground for clear 1v1/2v2 readability
    const ring = new THREE.Mesh(
      new THREE.RingGeometry(0.58, 0.7, 28),
      new THREE.MeshBasicMaterial({ color: teamHex, side: THREE.DoubleSide, transparent: true, opacity: this.isSelf ? 0.8 : 0.55 })
    );
    ring.rotation.x = -Math.PI / 2;
    ring.position.y = 0.04;
    this.group.add(ring);

    // Legs (pivoted at hips y = 0.88)
    this.leftLeg = new THREE.Group();
    this.leftLeg.position.set(-0.16, 0.88, 0);
    const lThigh = new THREE.Mesh(new THREE.BoxGeometry(0.22, 0.78, 0.23), pantsMat);
    lThigh.position.y = -0.39;
    lThigh.castShadow = true;
    const lBoot = new THREE.Mesh(new THREE.BoxGeometry(0.23, 0.19, 0.31), bootMat);
    lBoot.position.set(0, -0.78, -0.04);
    lBoot.castShadow = true;
    this.leftLeg.add(lThigh, lBoot);

    this.rightLeg = new THREE.Group();
    this.rightLeg.position.set(0.16, 0.88, 0);
    const rThigh = new THREE.Mesh(new THREE.BoxGeometry(0.22, 0.78, 0.23), pantsMat);
    rThigh.position.y = -0.39;
    rThigh.castShadow = true;
    const rBoot = new THREE.Mesh(new THREE.BoxGeometry(0.23, 0.19, 0.31), bootMat);
    rBoot.position.set(0, -0.78, -0.04);
    rBoot.castShadow = true;
    this.rightLeg.add(rThigh, rBoot);

    this.body.add(this.leftLeg, this.rightLeg);

    // Torso (jacket + tactical vest + belt)
    this.torso = new THREE.Group();
    this.torso.position.set(0, 1.24, 0);
    const chest = new THREE.Mesh(new THREE.BoxGeometry(0.58, 0.68, 0.32), jacketMat);
    chest.castShadow = true;
    chest.receiveShadow = true;
    this.torso.add(chest);

    const innerShirt = new THREE.Mesh(new THREE.BoxGeometry(0.24, 0.62, 0.335), shirtMat);
    this.torso.add(innerShirt);

    // PUBG tactical utility vest straps
    const vestPlate = new THREE.Mesh(new THREE.BoxGeometry(0.46, 0.42, 0.36), vestMat);
    vestPlate.position.y = -0.02;
    this.torso.add(vestPlate);

    // Backpack (classic PUBG silhouette!)
    const pack = new THREE.Mesh(new THREE.BoxGeometry(0.38, 0.48, 0.2), new THREE.MeshStandardMaterial({ color: 0x3b3831, roughness: 0.85 }));
    pack.position.set(0, 0.02, 0.24);
    pack.castShadow = true;
    this.torso.add(pack);
    const packStripe = new THREE.Mesh(new THREE.BoxGeometry(0.34, 0.07, 0.215), teamMat);
    packStripe.position.set(0, 0.1, 0.24);
    this.torso.add(packStripe);

    // Gold belt buckle
    const belt = new THREE.Mesh(new THREE.BoxGeometry(0.59, 0.09, 0.34), metalMat);
    belt.position.y = -0.32;
    this.torso.add(belt);
    const buckle = new THREE.Mesh(new THREE.BoxGeometry(0.14, 0.09, 0.36), goldMat);
    buckle.position.y = -0.32;
    this.torso.add(buckle);

    this.body.add(this.torso);

    // Head
    this.head = new THREE.Group();
    this.head.position.set(0, 1.78, 0);
    const skull = new THREE.Mesh(new THREE.BoxGeometry(0.36, 0.38, 0.35), skinMat);
    skull.castShadow = true;
    this.head.add(skull);

    // Eyes (facing -Z forward!)
    const eyeMat = new THREE.MeshBasicMaterial({ color: 0x111111 });
    const lEye = new THREE.Mesh(new THREE.BoxGeometry(0.055, 0.045, 0.02), eyeMat);
    lEye.position.set(-0.08, 0.02, -0.176);
    const rEye = new THREE.Mesh(new THREE.BoxGeometry(0.055, 0.045, 0.02), eyeMat);
    rEye.position.set(0.08, 0.02, -0.176);
    this.head.add(lEye, rEye);

    // Hair styles per legend
    const hairCap = new THREE.Mesh(new THREE.BoxGeometry(0.39, 0.14, 0.38), hairMat);
    hairCap.position.y = 0.17;
    hairCap.castShadow = true;
    this.head.add(hairCap);

    if (o.hairStyle === 'longWave') {
      const back = new THREE.Mesh(new THREE.BoxGeometry(0.4, 0.42, 0.16), hairMat);
      back.position.set(0, -0.02, 0.15);
      this.head.add(back);
    } else if (o.hairStyle === 'spiky') {
      const spike = new THREE.Mesh(new THREE.BoxGeometry(0.32, 0.12, 0.24), hairMat);
      spike.position.set(0, 0.26, -0.04);
      this.head.add(spike);
    } else if (o.hairStyle === 'bun') {
      const bun = new THREE.Mesh(new THREE.SphereGeometry(0.11, 10, 10), hairMat);
      bun.position.set(0, 0.22, 0.16);
      this.head.add(bun);
    } else if (o.hairStyle === 'curly') {
      const puff = new THREE.Mesh(new THREE.DodecahedronGeometry(0.21, 0), hairMat);
      puff.scale.set(1.05, 0.65, 1.0);
      puff.position.set(0, 0.21, 0);
      this.head.add(puff);
    } else if (o.hairStyle === 'sideSweep') {
      const sweep = new THREE.Mesh(new THREE.BoxGeometry(0.28, 0.1, 0.22), hairMat);
      sweep.position.set(0.06, 0.24, -0.08);
      sweep.rotation.z = -0.2;
      this.head.add(sweep);
    }

    // Accessories
    if (o.accessory === 'shades' || o.accessory === 'specs') {
      const glassMat = new THREE.MeshStandardMaterial({
        color: o.accessory === 'shades' ? 0x0f172a : 0x38bdf8,
        roughness: 0.1,
        metalness: 0.9,
      });
      const lens = new THREE.Mesh(new THREE.BoxGeometry(0.33, 0.085, 0.04), glassMat);
      lens.position.set(0, 0.025, -0.185);
      this.head.add(lens);
    } else if (o.accessory === 'headband') {
      const band = new THREE.Mesh(new THREE.BoxGeometry(0.39, 0.065, 0.37), teamMat);
      band.position.y = 0.11;
      this.head.add(band);
    } else if (o.accessory === 'chain') {
      const chain = new THREE.Mesh(new THREE.TorusGeometry(0.16, 0.022, 8, 18), goldMat);
      chain.rotation.x = Math.PI / 2.2;
      chain.position.set(0, -0.24, -0.08);
      this.head.add(chain);
    }

    this.body.add(this.head);

    // Arms
    this.leftArm = new THREE.Group();
    this.leftArm.position.set(-0.39, 1.48, 0);
    const lSleeve = new THREE.Mesh(new THREE.BoxGeometry(0.18, 0.56, 0.2), jacketMat);
    lSleeve.position.y = -0.24;
    lSleeve.castShadow = true;
    const lBand = new THREE.Mesh(new THREE.BoxGeometry(0.195, 0.1, 0.215), teamMat);
    lBand.position.y = -0.06;
    const lHand = new THREE.Mesh(new THREE.BoxGeometry(0.14, 0.14, 0.15), skinMat);
    lHand.position.y = -0.56;
    this.leftArm.add(lSleeve, lBand, lHand);

    this.rightArm = new THREE.Group();
    this.rightArm.position.set(0.39, 1.48, 0);
    const rSleeve = new THREE.Mesh(new THREE.BoxGeometry(0.18, 0.56, 0.2), jacketMat);
    rSleeve.position.y = -0.24;
    rSleeve.castShadow = true;
    const rBand = new THREE.Mesh(new THREE.BoxGeometry(0.195, 0.1, 0.215), teamMat);
    rBand.position.y = -0.06;
    const rHand = new THREE.Mesh(new THREE.BoxGeometry(0.14, 0.14, 0.15), skinMat);
    rHand.position.y = -0.56;
    this.rightArm.add(rSleeve, rBand, rHand);

    // Tactical weapon / Bigg Boss blaster prop in right hand
    this.gun = new THREE.Group();
    const gunBody = new THREE.Mesh(new THREE.BoxGeometry(0.11, 0.14, 0.68), metalMat);
    gunBody.position.set(0, 0, -0.28);
    gunBody.castShadow = true;
    const gunAccent = new THREE.Mesh(new THREE.BoxGeometry(0.12, 0.055, 0.28), goldMat);
    gunAccent.position.set(0, 0.05, -0.2);
    const barrel = new THREE.Mesh(new THREE.CylinderGeometry(0.032, 0.032, 0.28, 8), metalMat);
    barrel.rotation.x = Math.PI / 2;
    barrel.position.set(0, 0.02, -0.68);
    this.gun.add(gunBody, gunAccent, barrel);
    this.gun.position.set(0, -0.44, -0.08);
    this.gun.rotation.x = Math.PI / 2;
    this.rightArm.add(this.gun);

    // Muzzle flash sphere
    this.muzzleFlash = new THREE.Mesh(
      new THREE.SphereGeometry(0.22, 8, 8),
      new THREE.MeshBasicMaterial({ color: 0xffe066, transparent: true, opacity: 0.9 })
    );
    this.muzzleFlash.position.set(0, 0.02, -0.84);
    this.muzzleFlash.visible = false;
    this.gun.add(this.muzzleFlash);

    this.body.add(this.leftArm, this.rightArm);

    // Emote aura ring
    this.emoteAura = new THREE.Mesh(
      new THREE.RingGeometry(0.85, 1.05, 32),
      new THREE.MeshBasicMaterial({
        color: accentHex,
        side: THREE.DoubleSide,
        transparent: true,
        opacity: 0,
      })
    );
    this.emoteAura.rotation.x = -Math.PI / 2;
    this.emoteAura.position.y = 0.08;
    this.group.add(this.emoteAura);

    // Floating Nameplate & HP bar
    if (this.showLabel && !this.isSelf) {
      this.labelCanvas = makeLabelCanvas();
      this.labelTex = new THREE.CanvasTexture(this.labelCanvas);
      this.labelTex.colorSpace = THREE.SRGBColorSpace;
      drawNameplate(this.labelCanvas, this.name, this.team, 100, 35, this.isBot);
      const sm = new THREE.SpriteMaterial({ map: this.labelTex, transparent: true, depthTest: false });
      this.labelSprite = new THREE.Sprite(sm);
      this.labelSprite.scale.set(2.4, 0.64, 1);
      this.labelSprite.position.set(0, 2.55, 0);
      this.labelSprite.renderOrder = 500;
      this.group.add(this.labelSprite);
    }

    this.materials = [jacketMat, shirtMat, pantsMat, vestMat];
  }

  updateLabel(hp, shield) {
    if (!this.labelCanvas || !this.labelTex) return;
    drawNameplate(this.labelCanvas, this.name, this.team, hp, shield, this.isBot);
    this.labelTex.needsUpdate = true;
  }

  triggerMuzzle() {
    this.recoilTimer = 0.09;
    this.muzzleFlash.visible = true;
  }

  triggerHitFlash() {
    this.hitFlashTimer = 0.12;
  }

  triggerEmote(emoteId) {
    this.emoteId = emoteId || this.character.emote.id;
    this.emoteTimer = 2.6;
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

    if (this.hitFlashTimer > 0) {
      this.hitFlashTimer -= dt;
      const em = this.hitFlashTimer > 0 ? 0xff4444 : 0x000000;
      const ei = this.hitFlashTimer > 0 ? 0.5 : 0;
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

    this.body.rotation.x = THREE.MathUtils.lerp(this.body.rotation.x, 0, dt * 10);
    const targetY = crouch ? -0.34 : 0;
    this.body.position.y = THREE.MathUtils.lerp(this.body.position.y, targetY, dt * 12);

    // Emote overrides idle/walk animations dramatically!
    if (this.emoteTimer > 0) {
      this.emoteTimer -= dt;
      const t = time * 8.5;
      this.emoteAura.material.opacity = 0.55 * Math.min(1, this.emoteTimer);
      this.emoteAura.scale.setScalar(1 + Math.sin(t) * 0.14);

      if (this.emoteId === 'bhangra_bounce') {
        this.body.position.y = Math.abs(Math.sin(t * 0.9)) * 0.32;
        this.leftArm.rotation.x = -2.4 + Math.sin(t * 1.4) * 0.45;
        this.rightArm.rotation.x = -2.4 - Math.sin(t * 1.4) * 0.45;
        this.leftArm.rotation.z = -0.35;
        this.rightArm.rotation.z = 0.35;
        this.torso.rotation.y = Math.sin(t * 0.5) * 0.28;
      } else if (this.emoteId === 'runway_twirl' || this.emoteId === 'mirror_pose') {
        this.body.rotation.y = (2.6 - this.emoteTimer) * 5.2;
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
        // flex_roar default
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

    // Locomotion cycle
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
      this.leftArm.rotation.x = THREE.MathUtils.lerp(this.leftArm.rotation.x, -0.08 + Math.sin(time * 2.2) * 0.03, dt * 6);
    }

    // Weapon aim arm always raised slightly toward pitch
    const recoilKick = this.recoilTimer > 0 ? 0.18 : 0;
    this.rightArm.rotation.x = THREE.MathUtils.lerp(
      this.rightArm.rotation.x,
      Math.PI / 2 - 0.12 + aimPitch * 0.65 + recoilKick,
      dt * 18
    );
  }
}

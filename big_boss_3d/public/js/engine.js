import * as THREE from '../vendor/three.module.min.js';
import { getCharacter } from './characters.js';
import { buildWorld, MAP_HALF } from './world.js';
import { FighterRig } from './fighter.js';
import { sound } from './audio.js';

export class BigBossEngine {
  constructor(canvas, callbacks = {}) {
    this.canvas = canvas;
    this.cb = callbacks;

    this.scene = new THREE.Scene();
    this.scene.background = new THREE.Color(0xcabca5);

    this.camera = new THREE.PerspectiveCamera(64, window.innerWidth / Math.max(1, window.innerHeight), 0.15, 420);
    this.renderer = new THREE.WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' });
    this.renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
    this.renderer.setSize(window.innerWidth, window.innerHeight, false);
    this.renderer.shadowMap.enabled = true;
    this.renderer.shadowMap.type = THREE.PCFSoftShadowMap;
    this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
    this.renderer.toneMappingExposure = 1.08;

    this.world = buildWorld(this.scene);

    // State
    this.mode = 'lobby'; // lobby | playing | spectating
    this.room = null;
    this.selfId = null;
    this.isHost = false;
    this.isSpectator = false;

    this.fighters = new Map(); // id -> { data, rig, targetPos, targetYaw, botAi? }
    this.effects = [];         // temporary 3D VFX (tracers, rings, smoke, sparks)
    this.time = 0;
    this.lastFrame = performance.now();

    // Local player control state
    this.pos = new THREE.Vector3(-34, 0, 30);
    this.vel = new THREE.Vector3();
    this.yaw = -Math.PI * 0.75;
    this.pitch = -0.08;
    this.grounded = true;
    this.crouch = false;
    this.sprinting = false;
    this.fireCd = 0;
    this.powerCd = 0;
    this.powerMaxCd = 7;
    this.dialogueCd = 0;
    this.dialogueIdx = 0;
    this.emoteCd = 0;
    this.surgeTimer = 0;
    this.stunTimer = 0;
    this.slowTimer = 0;
    this.empTimer = 0;
    this.revealTimer = 0;
    this.footstepTimer = 0;
    this.shakeAmount = 0;
    this.hitmarkerTimer = 0;
    this.damageFlash = 0;

    // Input flags
    this.keys = {};
    this.mouseDown = false;
    this.draggingLook = false;
    this.lastPointer = { x: 0, y: 0 };
    this.touchMove = { x: 0, y: 0 };
    this.touchFire = false;
    this.netSyncTimer = 0;
    this.botSyncTimer = 0;
    this.minimapCanvas = null;

    // Lobby showcase drone fighter
    this.showcaseRig = null;
    this.showcaseCharId = 'sid';
    this.setShowcaseCharacter('sid');

    this._bindEvents();
    this._loop = this._loop.bind(this);
    this._raf = requestAnimationFrame(this._loop);
  }

  _bindEvents() {
    this._onResize = () => {
      const w = window.innerWidth;
      const h = Math.max(1, window.innerHeight);
      this.camera.aspect = w / h;
      this.camera.updateProjectionMatrix();
      this.renderer.setSize(w, h, false);
    };
    window.addEventListener('resize', this._onResize);

    this._onKeyDown = (e) => {
      if (e.target && (e.target.tagName === 'INPUT' || e.target.tagName === 'TEXTAREA')) return;
      this.keys[e.code] = true;
      if (this.mode !== 'playing') return;

      if (['Space', 'ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight'].includes(e.code)) {
        e.preventDefault();
      }
      if (e.code === 'KeyC') this.crouch = !this.crouch;
      if (e.code === 'KeyQ') this.usePower();
      if (e.code === 'KeyE') this.useDialogue();
      if (e.code === 'KeyF') this.useEmote();
      if (e.code === 'KeyR') this.tryFire();
      if (e.code === 'Space' && this.grounded && this.stunTimer <= 0) {
        this.vel.y = 8.4;
        this.grounded = false;
      }
    };
    this._onKeyUp = (e) => {
      this.keys[e.code] = false;
    };
    window.addEventListener('keydown', this._onKeyDown);
    window.addEventListener('keyup', this._onKeyUp);

    this._onMouseMove = (e) => {
      if (this.mode !== 'playing') return;
      if (document.pointerLockElement === this.canvas) {
        this.yaw -= e.movementX * 0.0024;
        this.pitch = Math.max(-0.55, Math.min(0.45, this.pitch - e.movementY * 0.0021));
      } else if (this.draggingLook) {
        const dx = e.clientX - this.lastPointer.x;
        const dy = e.clientY - this.lastPointer.y;
        this.lastPointer.x = e.clientX;
        this.lastPointer.y = e.clientY;
        this.yaw -= dx * 0.0046;
        this.pitch = Math.max(-0.55, Math.min(0.45, this.pitch - dy * 0.0038));
      }
    };
    window.addEventListener('mousemove', this._onMouseMove);

    this.canvas.addEventListener('mousedown', (e) => {
      if (this.mode !== 'playing') return;
      sound.unlock();
      if (e.button === 0) {
        this.mouseDown = true;
        this.draggingLook = true;
        this.lastPointer = { x: e.clientX, y: e.clientY };
        this.tryFire();
        // Gently try pointer lock on desktop for authentic PUBG feel
        if (!('ontouchstart' in window) && this.canvas.requestPointerLock && document.pointerLockElement !== this.canvas) {
          try {
            this.canvas.requestPointerLock();
          } catch {
            // fallback drag-look still works seamlessly
          }
        }
      } else if (e.button === 2) {
        this.draggingLook = true;
        this.lastPointer = { x: e.clientX, y: e.clientY };
      }
    });
    window.addEventListener('mouseup', () => {
      this.mouseDown = false;
      this.draggingLook = false;
    });
    this.canvas.addEventListener('contextmenu', (e) => e.preventDefault());
  }

  setMinimapCanvas(canvas) {
    this.minimapCanvas = canvas;
  }

  setShowcaseCharacter(charId) {
    this.showcaseCharId = charId;
    if (this.showcaseRig) {
      this.scene.remove(this.showcaseRig.group);
      this.showcaseRig = null;
    }
    if (this.mode === 'lobby') {
      this.showcaseRig = new FighterRig(charId, { team: 'blue', showLabel: false });
      this.showcaseRig.group.position.set(0, 0.32, 8);
      this.showcaseRig.group.scale.setScalar(1.32);
      this.scene.add(this.showcaseRig.group);
    }
  }

  triggerShowcaseEmote() {
    if (this.showcaseRig) {
      sound.unlock();
      sound.playEmote();
      const ch = getCharacter(this.showcaseCharId);
      this.showcaseRig.triggerEmote(ch.emote.id);
      this.showcaseRig.showDialogueBubble(ch.dialogues[0]);
      sound.speakDialogue(ch.dialogues[0], ch.id);
    }
  }

  enterLobbyMode() {
    this.mode = 'lobby';
    if (document.pointerLockElement) document.exitPointerLock?.();
    this._clearFighters();
    this.setShowcaseCharacter(this.showcaseCharId);
  }

  syncRoom(room, selfId, isSpectator = false) {
    this.room = room;
    this.selfId = selfId;
    this.isHost = room.hostId === selfId;
    this.isSpectator = isSpectator;
    this.world.syncPickups(room.pickups);

    const active = ['countdown', 'playing', 'roundOver', 'matchOver'].includes(room.phase);
    if (!active) {
      if (this.mode !== 'lobby') this.enterLobbyMode();
      return;
    }

    // Hide showcase fighter during live match
    if (this.showcaseRig) {
      this.scene.remove(this.showcaseRig.group);
      this.showcaseRig = null;
    }
    this.mode = isSpectator ? 'spectating' : 'playing';

    const seen = new Set();
    for (const p of room.players) {
      seen.add(p.id);
      let entry = this.fighters.get(p.id);
      if (!entry || entry.data.characterId !== p.characterId || entry.data.team !== p.team) {
        if (entry) this.scene.remove(entry.rig.group);
        const rig = new FighterRig(p.characterId, {
          name: p.name,
          team: p.team,
          isSelf: p.id === selfId,
          isBot: p.isBot,
        });
        rig.group.position.set(p.x, p.y, p.z);
        rig.group.rotation.y = p.yaw;
        this.scene.add(rig.group);
        entry = {
          data: { ...p },
          rig,
          targetPos: new THREE.Vector3(p.x, p.y, p.z),
          targetYaw: p.yaw,
          botState: p.isBot
            ? {
                fireCd: 0.9 + Math.random() * 0.7,
                powerCd: 4 + Math.random() * 4,
                dialogueCd: 7 + Math.random() * 10,
                strafeDir: Math.random() > 0.5 ? 1 : -1,
                strafeTimer: 2,
              }
            : null,
        };
        this.fighters.set(p.id, entry);
      } else {
        const wasAlive = entry.data.alive;
        entry.data = { ...p };
        entry.targetPos.set(p.x, p.y, p.z);
        entry.targetYaw = p.yaw;
        entry.rig.updateLabel(p.hp, p.shield);
        if (!wasAlive && p.alive) {
          entry.rig.group.position.set(p.x, p.y, p.z);
        }
      }

      if (p.id === selfId && (room.phase === 'countdown' || room.phase === 'roundStart')) {
        this.pos.set(p.x, p.y, p.z);
        this.vel.set(0, 0, 0);
        this.yaw = p.yaw;
        this.pitch = -0.06;
        this.powerMaxCd = getCharacter(p.characterId).stats.powerCd;
        this.powerCd = 0;
        this.stunTimer = 0;
        this.slowTimer = 0;
        this.empTimer = 0;
        this.surgeTimer = 0;
        this.crouch = false;
      }
    }

    for (const [id, entry] of this.fighters.entries()) {
      if (!seen.has(id)) {
        this.scene.remove(entry.rig.group);
        this.fighters.delete(id);
      }
    }
  }

  onRemotePlayerState(msg) {
    const entry = this.fighters.get(msg.id);
    if (!entry || msg.id === this.selfId) return;
    entry.targetPos.set(msg.x, msg.y, msg.z);
    entry.targetYaw = msg.yaw;
    entry.data.crouch = msg.crouch;
    entry.data.moving = msg.moving;
    entry.data.anim = msg.anim;
    entry.data.hp = msg.hp;
    entry.data.shield = msg.shield;
    entry.rig.updateLabel(msg.hp, msg.shield);
  }

  onRemoteBotStates(bots) {
    for (const b of bots || []) {
      const entry = this.fighters.get(b.id);
      if (!entry) continue;
      entry.targetPos.set(b.x, b.y, b.z);
      entry.targetYaw = b.yaw;
      entry.data.crouch = b.crouch;
      entry.data.moving = b.moving;
      entry.data.anim = b.anim;
      entry.data.hp = b.hp;
      entry.data.shield = b.shield;
      entry.rig.updateLabel(b.hp, b.shield);
    }
  }

  onRemoteFire(msg) {
    const entry = this.fighters.get(msg.actorId);
    if (entry) entry.rig.triggerMuzzle();
    const o = new THREE.Vector3(msg.origin.x, msg.origin.y, msg.origin.z);
    const d = new THREE.Vector3(msg.dir.x, msg.dir.y, msg.dir.z).normalize();
    const hitW = this.world.rayHitsWorld(o, d, 68);
    const end = o.clone().addScaledVector(d, hitW.dist);
    this._spawnTracer(o, end, msg.color || 0xfde047);
    if (hitW.hit) this._spawnSparks(end, 0xfbbf24, 5);
    const dist = o.distanceTo(this.camera.position);
    sound.playShot(Math.max(0.08, 1 - dist / 65), false);
  }

  onRemotePower(msg) {
    const entry = this.fighters.get(msg.actorId);
    const ch = getCharacter(msg.characterId);
    if (entry) {
      entry.data.hp = msg.hp;
      entry.data.shield = msg.shield;
      entry.rig.updateLabel(msg.hp, msg.shield);
    }
    const pos = msg.origin ? new THREE.Vector3(msg.origin.x, msg.origin.y, msg.origin.z) : entry?.rig.group.position.clone() || new THREE.Vector3();
    const colHex = new THREE.Color(ch.color).getHex();

    if (ch.power.id === 'plot_twist') {
      this._spawnSmoke(pos, 0xc4b5fd, 12);
    } else if (ch.power.id === 'sher_volley') {
      this._spawnRing(pos, colHex, 9);
    } else {
      this._spawnRing(pos, colHex, ch.stats.powerRange * 0.9);
      this._spawnSparks(pos.clone().add(new THREE.Vector3(0, 1.0, 0)), colHex, 14);
    }
    sound.playPower(ch.power.id === 'systumm_emp' ? 'emp' : 'default');
  }

  onRemoteDialogue(msg) {
    const entry = this.fighters.get(msg.actorId);
    if (entry) {
      entry.rig.showDialogueBubble(msg.line);
    }
    sound.speakDialogue(msg.line, msg.characterId);
  }

  onRemoteEmote(msg) {
    const entry = this.fighters.get(msg.actorId);
    if (entry) {
      entry.rig.triggerEmote(msg.emoteId);
    }
    sound.playEmote();
  }

  onDamaged(msg) {
    const entry = this.fighters.get(msg.targetId);
    if (entry) {
      entry.data.hp = msg.hp;
      entry.data.shield = msg.shield;
      entry.data.alive = !msg.ko;
      entry.rig.triggerHitFlash();
      entry.rig.updateLabel(msg.hp, msg.shield);
      this._spawnSparks(entry.rig.group.position.clone().add(new THREE.Vector3(0, 1.25, 0)), 0xf87171, 6);
    }
    if (msg.attackerId === this.selfId) {
      this.hitmarkerTimer = 0.2;
      sound.playHit(msg.ko);
    }
    if (msg.targetId === this.selfId) {
      this.damageFlash = 0.35;
      this.shakeAmount = Math.max(this.shakeAmount, msg.ko ? 0.55 : 0.22);
      if (msg.knockback && msg.dir) {
        this.vel.x += msg.dir.x * msg.knockback;
        this.vel.z += msg.dir.z * msg.knockback;
      }
      if (msg.stunSec) this.stunTimer = Math.max(this.stunTimer, msg.stunSec);
      if (msg.slowSec) this.slowTimer = Math.max(this.slowTimer, msg.slowSec);
      if (msg.empSec) this.empTimer = Math.max(this.empTimer, msg.empSec);
      if (msg.ko) sound.playKo();
    }
    if (msg.revealSec && msg.attackerId === this.selfId) {
      this.revealTimer = Math.max(this.revealTimer, msg.revealSec);
    }
  }

  onPickupTaken(msg) {
    if (this.room) {
      const pk = this.room.pickups.find((p) => p.id === msg.pickupId);
      if (pk) pk.active = false;
      this.world.syncPickups(this.room.pickups);
    }
    const entry = this.fighters.get(msg.actorId);
    if (entry) {
      entry.data.hp = msg.hp;
      entry.data.shield = msg.shield;
      entry.rig.updateLabel(msg.hp, msg.shield);
      this._spawnRing(entry.rig.group.position, msg.kind === 'medkit' ? 0xef4444 : msg.kind === 'shield' ? 0x38bdf8 : 0xf59e0b, 3.6);
    }
    if (msg.actorId === this.selfId) {
      sound.playPickup();
      if (msg.kind === 'energy') {
        this.powerCd = Math.max(0, this.powerCd - 3.5);
        this.surgeTimer = Math.max(this.surgeTimer, 3.5);
      }
    }
  }

  _clearFighters() {
    for (const entry of this.fighters.values()) {
      this.scene.remove(entry.rig.group);
    }
    this.fighters.clear();
  }

  _getSelfEntry() {
    return this.fighters.get(this.selfId) || null;
  }

  tryFire() {
    if (this.mode !== 'playing' || !this.room || this.room.phase !== 'playing') return;
    const self = this._getSelfEntry();
    if (!self || !self.data.alive || this.fireCd > 0 || this.stunTimer > 0) return;

    const ch = getCharacter(self.data.characterId);
    const rateMult = this.surgeTimer > 0 ? 0.58 : 1.0;
    this.fireCd = ch.stats.fireRate * rateMult;

    self.rig.triggerMuzzle();
    this.shakeAmount = Math.max(this.shakeAmount, 0.09);

    const origin = new THREE.Vector3(this.pos.x, this.pos.y + (this.crouch ? 1.15 : 1.52), this.pos.z);
    const forward = new THREE.Vector3(0, 0, -1).applyEuler(new THREE.Euler(this.pitch, this.yaw, 0, 'YXZ')).normalize();
    const muzzle = origin.clone().addScaledVector(forward, 0.7);
    const colorHex = new THREE.Color(ch.color).getHex();

    this._performShot(self, muzzle, forward, ch.stats.damage, colorHex, 'bullet');
  }

  _performShot(attackerEntry, origin, dir, damage, colorHex, hitKind) {
    const maxDist = 72;
    const worldHit = this.world.rayHitsWorld(origin, dir, maxDist);
    let bestDist = worldHit.dist;
    let hitTarget = null;

    for (const [id, other] of this.fighters.entries()) {
      if (id === attackerEntry.data.id || !other.data.alive) continue;
      if (other.data.team === attackerEntry.data.team) continue;

      const targetCenter = other.rig.group.position.clone().add(new THREE.Vector3(0, other.data.crouch ? 0.75 : 1.05, 0));
      const toT = targetCenter.clone().sub(origin);
      const proj = toT.dot(dir);
      if (proj < 0 || proj > bestDist) continue;
      const closest = origin.clone().addScaledVector(dir, proj);
      const perpDist = closest.distanceTo(targetCenter);
      if (perpDist < 0.78) {
        bestDist = proj;
        hitTarget = other;
      }
    }

    const end = origin.clone().addScaledVector(dir, bestDist);
    this._spawnTracer(origin, end, colorHex);
    if (hitTarget) {
      this._spawnSparks(end, 0xf87171, 6);
      this.cb.onSend?.({
        type: 'hit',
        targetId: hitTarget.data.id,
        attackerId: attackerEntry.data.id,
        damage,
        hitKind,
        dir: { x: dir.x, y: 0, z: dir.z },
        knockback: hitKind === 'flare' ? 6 : 2.2,
        revealSec: hitKind === 'flare' ? 5 : 0,
      });
    } else if (worldHit.hit) {
      this._spawnSparks(end, 0xfbbf24, 5);
    }

    this.cb.onSend?.({
      type: 'fire',
      actorId: attackerEntry.data.id,
      origin: { x: origin.x, y: origin.y, z: origin.z },
      dir: { x: dir.x, y: dir.y, z: dir.z },
      color: colorHex,
      weaponType: hitKind,
    });
    sound.playShot(attackerEntry.data.id === this.selfId ? 1.0 : 0.45, hitKind === 'flare');
  }

  usePower() {
    if (this.mode !== 'playing' || !this.room || this.room.phase !== 'playing') return;
    const self = this._getSelfEntry();
    if (!self || !self.data.alive || this.powerCd > 0 || this.empTimer > 0 || this.stunTimer > 0) return;
    this._executePower(self, true);
  }

  _executePower(entry, isSelf) {
    const ch = getCharacter(entry.data.characterId);
    const pPos = isSelf ? this.pos.clone() : entry.rig.group.position.clone();
    const yaw = isSelf ? this.yaw : entry.targetYaw;
    const forward = new THREE.Vector3(-Math.sin(yaw), 0, -Math.cos(yaw)).normalize();

    if (isSelf) {
      this.powerMaxCd = ch.stats.powerCd;
      this.powerCd = ch.stats.powerCd;
      this.shakeAmount = Math.max(this.shakeAmount, 0.25);
    }

    let shieldGain = 0;
    let healGain = 0;

    if (ch.power.id === 'lions_charge') {
      // Dash forward + shockwave stun + shield
      shieldGain = 35;
      if (isSelf) {
        this.vel.x += forward.x * 22;
        this.vel.z += forward.z * 22;
      }
      this._aoeHit(entry, pPos, 11.5, 24, { knockback: 18, stunSec: 1.1 });
    } else if (ch.power.id === 'patola_wave') {
      // Radial charm pulse + heal
      healGain = 20;
      this._aoeHit(entry, pPos, 12.5, 20, { knockback: 19, slowSec: 3.0 });
    } else if (ch.power.id === 'beast_sprint') {
      // Turbo speed + rapid fire surge
      if (isSelf) this.surgeTimer = 4.2;
      shieldGain = 18;
    } else if (ch.power.id === 'sher_volley') {
      // Triple flare volley + radar reveal
      const origin = pPos.clone().add(new THREE.Vector3(0, 1.5, 0));
      for (const spread of [-0.11, 0, 0.11]) {
        const d = forward.clone().applyAxisAngle(new THREE.Vector3(0, 1, 0), spread);
        this._performShot(entry, origin, d, 22, 0x38bdf8, 'flare');
      }
      if (isSelf) this.revealTimer = 5.0;
    } else if (ch.power.id === 'plot_twist') {
      // Smoke decoy + forward blink
      shieldGain = 25;
      this._spawnSmoke(pPos, 0xc4b5fd, 14);
      if (isSelf) {
        this.pos.addScaledVector(forward, 9.5);
        this.world.resolveCollisions(this.pos);
      }
    } else if (ch.power.id === 'systumm_emp') {
      // EMP jam + blast
      this._aoeHit(entry, pPos, 14.5, 22, { knockback: 15, empSec: 3.5 });
    }

    this.cb.onSend?.({
      type: 'power',
      actorId: entry.data.id,
      characterId: ch.id,
      origin: { x: pPos.x, y: pPos.y + 0.4, z: pPos.z },
      dir: { x: forward.x, y: 0, z: forward.z },
      shieldGain,
      healGain,
    });
    sound.playPower(ch.power.id === 'systumm_emp' ? 'emp' : 'default');
    this._spawnRing(pPos, new THREE.Color(ch.color).getHex(), ch.stats.powerRange * 0.85);
  }

  _aoeHit(attackerEntry, center, radius, damage, meta) {
    for (const [id, other] of this.fighters.entries()) {
      if (id === attackerEntry.data.id || !other.data.alive) continue;
      if (other.data.team === attackerEntry.data.team) continue;
      const dist = other.rig.group.position.distanceTo(center);
      if (dist <= radius) {
        const dir = other.rig.group.position.clone().sub(center);
        dir.y = 0;
        if (dir.lengthSq() < 0.01) dir.set(1, 0, 0);
        dir.normalize();
        this.cb.onSend?.({
          type: 'hit',
          targetId: id,
          attackerId: attackerEntry.data.id,
          damage,
          hitKind: 'power',
          dir: { x: dir.x, y: 0, z: dir.z },
          knockback: meta.knockback || 0,
          stunSec: meta.stunSec || 0,
          slowSec: meta.slowSec || 0,
          empSec: meta.empSec || 0,
        });
      }
    }
  }

  useDialogue() {
    if (this.mode !== 'playing' || this.dialogueCd > 0) return;
    const self = this._getSelfEntry();
    if (!self) return;
    const ch = getCharacter(self.data.characterId);
    const line = ch.dialogues[this.dialogueIdx % ch.dialogues.length];
    this.dialogueIdx++;
    this.dialogueCd = 2.8;
    self.rig.showDialogueBubble(line);
    sound.speakDialogue(line, ch.id);
    this.cb.onSend?.({ type: 'dialogue', actorId: self.data.id, line, index: this.dialogueIdx });
  }

  useEmote() {
    if (this.mode !== 'playing' || this.emoteCd > 0) return;
    const self = this._getSelfEntry();
    if (!self || !self.data.alive) return;
    const ch = getCharacter(self.data.characterId);
    this.emoteCd = 2.2;
    self.rig.triggerEmote(ch.emote.id);
    sound.playEmote();
    this.cb.onSend?.({ type: 'emote', actorId: self.data.id, emoteId: ch.emote.id });
  }

  // --- Procedural 3D VFX ---
  _spawnTracer(start, end, colorHex) {
    const geo = new THREE.BufferGeometry().setFromPoints([start, end]);
    const mat = new THREE.LineBasicMaterial({ color: colorHex, transparent: true, opacity: 0.95 });
    const line = new THREE.Line(geo, mat);
    this.scene.add(line);
    this.effects.push({ mesh: line, age: 0, maxAge: 0.14, kind: 'fadeLine' });
  }

  _spawnRing(pos, colorHex, maxRadius) {
    const mesh = new THREE.Mesh(
      new THREE.RingGeometry(0.4, 0.9, 32),
      new THREE.MeshBasicMaterial({ color: colorHex, side: THREE.DoubleSide, transparent: true, opacity: 0.85, depthWrite: false })
    );
    mesh.rotation.x = -Math.PI / 2;
    mesh.position.set(pos.x, Math.max(0.2, pos.y + 0.25), pos.z);
    this.scene.add(mesh);
    this.effects.push({ mesh, age: 0, maxAge: 0.45, kind: 'ring', maxRadius });
  }

  _spawnSparks(pos, colorHex, count = 6) {
    for (let i = 0; i < count; i++) {
      const m = new THREE.Mesh(
        new THREE.BoxGeometry(0.11, 0.11, 0.11),
        new THREE.MeshBasicMaterial({ color: colorHex, transparent: true, opacity: 1 })
      );
      m.position.copy(pos);
      this.scene.add(m);
      this.effects.push({
        mesh: m,
        age: 0,
        maxAge: 0.28 + Math.random() * 0.18,
        kind: 'spark',
        vel: new THREE.Vector3((Math.random() - 0.5) * 9, 2 + Math.random() * 5, (Math.random() - 0.5) * 9),
      });
    }
  }

  _spawnSmoke(pos, colorHex, count = 10) {
    for (let i = 0; i < count; i++) {
      const m = new THREE.Mesh(
        new THREE.SphereGeometry(1.1 + Math.random() * 1.1, 8, 8),
        new THREE.MeshBasicMaterial({ color: colorHex, transparent: true, opacity: 0.55, depthWrite: false })
      );
      m.position.set(pos.x + (Math.random() - 0.5) * 5, pos.y + 0.9 + Math.random() * 1.6, pos.z + (Math.random() - 0.5) * 5);
      this.scene.add(m);
      this.effects.push({
        mesh: m,
        age: 0,
        maxAge: 2.8,
        kind: 'smoke',
      });
    }
  }

  _updateEffects(dt) {
    for (let i = this.effects.length - 1; i >= 0; i--) {
      const fx = this.effects[i];
      fx.age += dt;
      const t = fx.age / fx.maxAge;
      if (t >= 1) {
        this.scene.remove(fx.mesh);
        fx.mesh.geometry?.dispose?.();
        fx.mesh.material?.dispose?.();
        this.effects.splice(i, 1);
        continue;
      }
      if (fx.kind === 'fadeLine') {
        fx.mesh.material.opacity = 1 - t;
      } else if (fx.kind === 'ring') {
        const s = 1 + t * fx.maxRadius;
        fx.mesh.scale.set(s, s, 1);
        fx.mesh.material.opacity = (1 - t) * 0.85;
      } else if (fx.kind === 'spark') {
        fx.vel.y -= 16 * dt;
        fx.mesh.position.addScaledVector(fx.vel, dt);
        fx.mesh.material.opacity = 1 - t;
      } else if (fx.kind === 'smoke') {
        fx.mesh.position.y += dt * 0.45;
        fx.mesh.scale.addScalar(dt * 0.25);
        fx.mesh.material.opacity = (1 - t) * 0.5;
      }
    }
  }

  _updateLocalPlayer(dt) {
    const self = this._getSelfEntry();
    if (!self || this.isSpectator || !this.room) return;

    this.fireCd = Math.max(0, this.fireCd - dt);
    this.powerCd = Math.max(0, this.powerCd - dt);
    this.dialogueCd = Math.max(0, this.dialogueCd - dt);
    this.emoteCd = Math.max(0, this.emoteCd - dt);
    this.surgeTimer = Math.max(0, this.surgeTimer - dt);
    this.stunTimer = Math.max(0, this.stunTimer - dt);
    this.slowTimer = Math.max(0, this.slowTimer - dt);
    this.empTimer = Math.max(0, this.empTimer - dt);
    this.revealTimer = Math.max(0, this.revealTimer - dt);
    this.hitmarkerTimer = Math.max(0, this.hitmarkerTimer - dt);
    this.damageFlash = Math.max(0, this.damageFlash - dt);

    const ch = getCharacter(self.data.characterId);
    const canMove = this.room.phase === 'playing' && self.data.alive && this.stunTimer <= 0;

    let ix = this.touchMove.x;
    let iz = this.touchMove.y;
    if (this.keys.KeyW || this.keys.ArrowUp) iz -= 1;
    if (this.keys.KeyS || this.keys.ArrowDown) iz += 1;
    if (this.keys.KeyA || this.keys.ArrowLeft) ix -= 1;
    if (this.keys.KeyD || this.keys.ArrowRight) ix += 1;

    const len = Math.hypot(ix, iz);
    if (len > 1) {
      ix /= len;
      iz /= len;
    }

    const forward = new THREE.Vector3(-Math.sin(this.yaw), 0, -Math.cos(this.yaw));
    const right = new THREE.Vector3(Math.cos(this.yaw), 0, -Math.sin(this.yaw));
    const moveDir = new THREE.Vector3().addScaledVector(forward, -iz).addScaledVector(right, ix);

    this.sprinting = (this.keys.ShiftLeft || this.keys.ShiftRight || this.surgeTimer > 0) && len > 0.2 && !this.crouch;
    let speed = ch.stats.speed;
    if (this.sprinting) speed *= ch.stats.sprintMult;
    if (this.crouch) speed *= 0.56;
    if (this.slowTimer > 0) speed *= 0.58;
    if (this.surgeTimer > 0) speed *= 1.18;

    const moving = canMove && len > 0.1;
    if (moving) {
      this.vel.x = THREE.MathUtils.lerp(this.vel.x, moveDir.x * speed, dt * 11);
      this.vel.z = THREE.MathUtils.lerp(this.vel.z, moveDir.z * speed, dt * 11);
      this.footstepTimer -= dt;
      if (this.grounded && this.footstepTimer <= 0) {
        sound.playFootstep();
        this.footstepTimer = this.sprinting ? 0.28 : 0.42;
      }
    } else {
      this.vel.x = THREE.MathUtils.lerp(this.vel.x, 0, dt * 10);
      this.vel.z = THREE.MathUtils.lerp(this.vel.z, 0, dt * 10);
    }

    // Gravity & ground/ramp elevation
    this.vel.y -= 24 * dt;
    this.pos.addScaledVector(this.vel, dt);
    this.world.resolveCollisions(this.pos);
    const groundY = this.world.getGroundHeight(this.pos.x, this.pos.z, this.pos.y);
    if (this.pos.y <= groundY) {
      this.pos.y = groundY;
      this.vel.y = 0;
      this.grounded = true;
    }

    self.rig.group.position.copy(this.pos);
    self.rig.group.rotation.y = this.yaw;
    self.rig.animate(dt, {
      moving,
      sprint: this.sprinting,
      crouch: this.crouch,
      alive: self.data.alive,
      aimPitch: this.pitch,
      time: this.time,
    });

    if ((this.mouseDown || this.touchFire) && this.room.phase === 'playing') {
      this.tryFire();
    }

    // Check pickups
    if (this.room.phase === 'playing' && self.data.alive) {
      for (const pk of this.room.pickups || []) {
        if (!pk.active) continue;
        if (Math.hypot(this.pos.x - pk.x, this.pos.z - pk.z) < 2.2) {
          this.cb.onSend?.({ type: 'pickup', pickupId: pk.id, actorId: self.data.id });
          pk.active = false;
        }
      }
    }

    // Network sync (20 Hz)
    this.netSyncTimer -= dt;
    if (this.netSyncTimer <= 0) {
      this.netSyncTimer = 0.05;
      this.cb.onSend?.({
        type: 'state',
        x: this.pos.x,
        y: this.pos.y,
        z: this.pos.z,
        yaw: this.yaw,
        pitch: this.pitch,
        crouch: this.crouch,
        moving,
        anim: moving ? (this.sprinting ? 'sprint' : 'walk') : 'idle',
      });
    }

    // Third-person PUBG over-the-shoulder camera
    this.shakeAmount = Math.max(0, this.shakeAmount - dt * 1.6);
    const camDist = this.crouch ? 4.4 : 5.2;
    const camHeight = this.crouch ? 1.85 : 2.38;
    const shoulderOffset = 0.72;
    const back = new THREE.Vector3(Math.sin(this.yaw) * Math.cos(this.pitch), -Math.sin(this.pitch), Math.cos(this.yaw) * Math.cos(this.pitch));
    const camTarget = new THREE.Vector3(this.pos.x, this.pos.y + camHeight, this.pos.z).addScaledVector(right, shoulderOffset);
    const desiredCam = camTarget.clone().addScaledVector(back, camDist);
    // Keep camera inside perimeter walls and above ground
    desiredCam.x = Math.max(-MAP_HALF + 2, Math.min(MAP_HALF - 2, desiredCam.x));
    desiredCam.z = Math.max(-MAP_HALF + 2, Math.min(MAP_HALF - 2, desiredCam.z));
    desiredCam.y = Math.max(1.2, desiredCam.y);

    if (this.shakeAmount > 0.005) {
      desiredCam.x += (Math.random() - 0.5) * this.shakeAmount;
      desiredCam.y += (Math.random() - 0.5) * this.shakeAmount;
    }

    this.camera.position.lerp(desiredCam, Math.min(1, dt * 16));
    const lookTarget = camTarget.clone().addScaledVector(forward, 18);
    lookTarget.y += Math.sin(this.pitch) * 18;
    this.camera.lookAt(lookTarget);

    const targetFov = this.sprinting ? 72 : 64;
    if (Math.abs(this.camera.fov - targetFov) > 0.2) {
      this.camera.fov = THREE.MathUtils.lerp(this.camera.fov, targetFov, dt * 7);
      this.camera.updateProjectionMatrix();
    }
  }

  _updateBots(dt) {
    if (!this.isHost || !this.room || this.room.phase !== 'playing') return;
    const updates = [];

    for (const [id, entry] of this.fighters.entries()) {
      if (!entry.data.isBot || !entry.data.alive) continue;
      const ai = entry.botState;
      const ch = getCharacter(entry.data.characterId);
      const bPos = entry.rig.group.position;

      // Nearest alive enemy
      let nearest = null;
      let nearestDist = Infinity;
      for (const [oid, other] of this.fighters.entries()) {
        if (oid === id || !other.data.alive || other.data.team === entry.data.team) continue;
        const d = bPos.distanceTo(other.rig.group.position);
        if (d < nearestDist) {
          nearestDist = d;
          nearest = other;
        }
      }

      const z = this.room.zone;
      const distFromZone = Math.hypot(bPos.x - z.x, bPos.z - z.z);
      let moveVec = new THREE.Vector3();
      let aimYaw = entry.targetYaw;

      if (distFromZone > z.radius * 0.85) {
        // Rotate inward away from Blue Eviction Zone
        moveVec.set(z.x - bPos.x, 0, z.z - bPos.z).normalize();
        aimYaw = Math.atan2(-moveVec.x, -moveVec.z);
      } else if (nearest) {
        const toE = nearest.rig.group.position.clone().sub(bPos);
        toE.y = 0;
        aimYaw = Math.atan2(-toE.x, -toE.z);
        const dir = toE.clone().normalize();
        const perp = new THREE.Vector3(-dir.z, 0, dir.x).multiplyScalar(ai.strafeDir);

        ai.strafeTimer -= dt;
        if (ai.strafeTimer <= 0) {
          ai.strafeDir *= -1;
          ai.strafeTimer = 1.6 + Math.random() * 1.8;
        }

        if (nearestDist > 18) moveVec.add(dir).addScaledVector(perp, 0.35);
        else if (nearestDist < 7.5) moveVec.addScaledVector(dir, -0.5).addScaledVector(perp, 0.8);
        else moveVec.addScaledVector(perp, 0.9);
        moveVec.normalize();

        // Fire when within range & line of sight
        ai.fireCd -= dt;
        if (nearestDist < 42 && ai.fireCd <= 0) {
          const origin = bPos.clone().add(new THREE.Vector3(0, 1.45, 0));
          const targetPt = nearest.rig.group.position.clone().add(new THREE.Vector3((Math.random() - 0.5) * 0.8, 1.15, (Math.random() - 0.5) * 0.8));
          const shotDir = targetPt.sub(origin).normalize();
          const wall = this.world.rayHitsWorld(origin, shotDir, nearestDist);
          if (!wall.hit) {
            this._performShot(entry, origin, shotDir, Math.round(ch.stats.damage * 0.72), new THREE.Color(ch.color).getHex(), 'bullet');
          }
          ai.fireCd = 0.65 + Math.random() * 0.65;
        }

        // Trigger signature power occasionally
        ai.powerCd -= dt;
        if (nearestDist < ch.stats.powerRange && ai.powerCd <= 0) {
          entry.targetYaw = aimYaw;
          this._executePower(entry, false);
          ai.powerCd = ch.stats.powerCd + 2.5 + Math.random() * 2;
        }
      }

      const speed = ch.stats.speed * 0.84;
      bPos.x += moveVec.x * speed * dt;
      bPos.z += moveVec.z * speed * dt;
      this.world.resolveCollisions(bPos);
      bPos.y = this.world.getGroundHeight(bPos.x, bPos.z, bPos.y);
      entry.targetPos.copy(bPos);
      entry.targetYaw = aimYaw;
      entry.rig.group.rotation.y = aimYaw;
      entry.data.moving = moveVec.lengthSq() > 0.05;
      entry.rig.animate(dt, { moving: entry.data.moving, alive: true, time: this.time });

      // Bots occasionally drop their famous dialogues!
      ai.dialogueCd -= dt;
      if (ai.dialogueCd <= 0) {
        const line = ch.dialogues[Math.floor(Math.random() * ch.dialogues.length)];
        entry.rig.showDialogueBubble(line);
        this.cb.onSend?.({ type: 'dialogue', actorId: id, line });
        ai.dialogueCd = 13 + Math.random() * 14;
      }

      updates.push({
        id,
        x: bPos.x,
        y: bPos.y,
        z: bPos.z,
        yaw: aimYaw,
        moving: entry.data.moving,
        crouch: false,
        anim: entry.data.moving ? 'walk' : 'idle',
      });
    }

    this.botSyncTimer -= dt;
    if (this.botSyncTimer <= 0 && updates.length > 0) {
      this.botSyncTimer = 0.08;
      this.cb.onSend?.({ type: 'botStates', bots: updates });
    }
  }

  _drawMinimap() {
    const c = this.minimapCanvas;
    if (!c || !this.room) return;
    const ctx = c.getContext('2d');
    const w = c.width;
    const h = c.height;
    ctx.clearRect(0, 0, w, h);

    // Tactical terrain base
    ctx.fillStyle = '#2d3726';
    ctx.fillRect(0, 0, w, h);

    const toX = (wx) => ((wx + MAP_HALF) / (MAP_HALF * 2)) * w;
    const toY = (wz) => ((wz + MAP_HALF) / (MAP_HALF * 2)) * h;
    const scale = w / (MAP_HALF * 2);

    // Subtle grid
    ctx.strokeStyle = 'rgba(255,255,255,0.06)';
    ctx.lineWidth = 1;
    for (let i = 1; i < 4; i++) {
      ctx.beginPath();
      ctx.moveTo((w * i) / 4, 0);
      ctx.lineTo((w * i) / 4, h);
      ctx.stroke();
      ctx.beginPath();
      ctx.moveTo(0, (h * i) / 4);
      ctx.lineTo(w, (h * i) / 4);
      ctx.stroke();
    }

    // Roads
    ctx.fillStyle = 'rgba(90, 86, 78, 0.7)';
    ctx.fillRect(toX(-4.2), toY(-50), 8.4 * scale, 112 * scale);
    ctx.fillRect(toX(-58), toY(4.2), 116 * scale, 7.5 * scale);

    // Buildings & cover
    for (const r of this.world.minimapRects) {
      ctx.fillStyle = r.color;
      if (r.circle) {
        ctx.beginPath();
        ctx.arc(toX(r.x), toY(r.z), (r.w / 2) * scale, 0, Math.PI * 2);
        ctx.fill();
      } else {
        ctx.fillRect(toX(r.x - r.w / 2), toY(r.z - r.d / 2), r.w * scale, r.d * scale);
      }
    }

    // Zone safe circle (white) + active blue wall
    const z = this.room.zone;
    if (z) {
      ctx.strokeStyle = 'rgba(255,255,255,0.75)';
      ctx.setLineDash([4, 3]);
      ctx.lineWidth = 1.5;
      ctx.beginPath();
      ctx.arc(toX(z.targetX), toY(z.targetZ), z.targetRadius * scale, 0, Math.PI * 2);
      ctx.stroke();
      ctx.setLineDash([]);

      ctx.strokeStyle = '#38bdf8';
      ctx.lineWidth = 2.2;
      ctx.beginPath();
      ctx.arc(toX(z.x), toY(z.z), z.radius * scale, 0, Math.PI * 2);
      ctx.stroke();
    }

    // Pickups
    for (const pk of this.room.pickups || []) {
      if (!pk.active) continue;
      ctx.fillStyle = pk.kind === 'airdrop' ? '#f59e0b' : pk.kind === 'medkit' ? '#ef4444' : pk.kind === 'shield' ? '#38bdf8' : '#22c55e';
      ctx.fillRect(toX(pk.x) - 2.5, toY(pk.z) - 2.5, 5, 5);
    }

    // Fighters
    const self = this._getSelfEntry();
    for (const [id, entry] of this.fighters.entries()) {
      if (!entry.data.alive) continue;
      const fx = toX(entry.rig.group.position.x);
      const fy = toY(entry.rig.group.position.z);
      const isSelf = id === this.selfId;
      const isAlly = self && entry.data.team === self.data.team;
      const isVisibleEnemy =
        !isAlly && (this.revealTimer > 0 || !self || entry.rig.group.position.distanceTo(this.pos) < 38);

      if (!isSelf && !isAlly && !isVisibleEnemy && !this.isSpectator) continue;

      if (isSelf) {
        ctx.save();
        ctx.translate(fx, fy);
        ctx.rotate(-this.yaw);
        ctx.fillStyle = '#fde047';
        ctx.beginPath();
        ctx.moveTo(0, -6);
        ctx.lineTo(4.5, 5);
        ctx.lineTo(-4.5, 5);
        ctx.closePath();
        ctx.fill();
        ctx.restore();
      } else {
        ctx.fillStyle = entry.data.team === 'blue' ? '#38bdf8' : '#f43f5e';
        ctx.beginPath();
        ctx.arc(fx, fy, 4, 0, Math.PI * 2);
        ctx.fill();
        ctx.strokeStyle = '#09090b';
        ctx.lineWidth = 1;
        ctx.stroke();
      }
    }
  }

  _loop(now) {
    this._raf = requestAnimationFrame(this._loop);
    const dt = Math.min(0.05, (now - this.lastFrame) / 1000);
    this.lastFrame = now;
    this.time += dt;

    this.world.update(dt, this.time, this.room?.zone || null);
    this._updateEffects(dt);

    if (this.mode === 'lobby') {
      // Orbit smoothly around the sunlit Bigg Boss compound & featured fighter
      const angle = this.time * 0.22;
      this.camera.position.set(Math.sin(angle) * 11.5, 4.2 + Math.sin(this.time * 0.4) * 0.35, 8 + Math.cos(angle) * 11.5);
      this.camera.lookAt(0, 1.8, 7.6);
      if (this.showcaseRig) {
        this.showcaseRig.group.rotation.y = Math.sin(this.time * 0.55) * 0.45 + 0.25;
        this.showcaseRig.animate(dt, { moving: false, alive: true, time: this.time });
      }
    } else {
      this._updateLocalPlayer(dt);
      this._updateBots(dt);

      // Smoothly interpolate remote human players
      for (const [id, entry] of this.fighters.entries()) {
        if (id === this.selfId || (entry.data.isBot && this.isHost)) continue;
        entry.rig.group.position.lerp(entry.targetPos, Math.min(1, dt * 12));
        entry.rig.group.rotation.y = entry.targetYaw;
        entry.rig.animate(dt, {
          moving: entry.data.moving,
          crouch: entry.data.crouch,
          alive: entry.data.alive,
          time: this.time,
        });
      }

      if (this.isSpectator) {
        const a = this.time * 0.16;
        this.camera.position.set(Math.sin(a) * 44, 24, Math.cos(a) * 44);
        this.camera.lookAt(0, 2, -6);
      }

      this._drawMinimap();

      // Push HUD telemetry smoothly
      const self = this._getSelfEntry();
      this.cb.onHudTick?.({
        hp: self?.data.hp ?? 0,
        shield: self?.data.shield ?? 0,
        alive: self?.data.alive ?? false,
        powerCd: this.powerCd,
        powerMaxCd: this.powerMaxCd,
        dialogueCd: this.dialogueCd,
        emoteCd: this.emoteCd,
        empLocked: this.empTimer > 0,
        hitmarker: this.hitmarkerTimer > 0,
        damageFlash: this.damageFlash,
        headingDeg: ((-this.yaw * 180) / Math.PI + 360) % 360,
        inZoneDanger:
          self && this.room?.zone
            ? Math.hypot(this.pos.x - this.room.zone.x, this.pos.z - this.room.zone.z) > this.room.zone.radius
            : false,
      });
    }

    this.renderer.render(this.scene, this.camera);
  }

  dispose() {
    cancelAnimationFrame(this._raf);
    window.removeEventListener('resize', this._onResize);
    window.removeEventListener('keydown', this._onKeyDown);
    window.removeEventListener('keyup', this._onKeyUp);
    window.removeEventListener('mousemove', this._onMouseMove);
    this.renderer.dispose();
  }
}

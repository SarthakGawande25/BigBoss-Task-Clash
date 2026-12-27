'use strict';

const http = require('http');
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const os = require('os');

const PORT = Number(process.env.PORT) || 3000;
const HOST = process.env.HOST || '0.0.0.0';
const PUBLIC_DIR = path.join(__dirname, 'public');
const TARGET_ROUNDS = 3;
const MAP_HALF = 68;

const MIME_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.ico': 'image/x-icon',
  '.woff2': 'font/woff2',
  '.txt': 'text/plain; charset=utf-8',
};

const CHARACTER_IDS = ['sid', 'sana', 'asim', 'hina', 'munna', 'elvish', 'stan', 'abdu'];
const BOT_NAMES = {
  sid: 'SID-BOT',
  sana: 'SANA-BOT',
  asim: 'ASIM-BOT',
  hina: 'HINA-BOT',
  munna: 'MUNNA-BOT',
  elvish: 'ELVISH-BOT',
  stan: 'STAN-BOT',
  abdu: 'ABDU-BOT',
};

const SPAWN_POINTS = {
  blue: [
    { x: -30, z: 28, yaw: -0.82 },
    { x: -22, z: 34, yaw: -0.64 },
  ],
  red: [
    { x: 30, z: -28, yaw: 2.32 },
    { x: 22, z: -34, yaw: 2.50 },
  ],
};

const PICKUP_SPOTS = [
  { x: 0, z: 22, kind: 'medkit' },
  { x: 0, z: -18, kind: 'shield' },
  { x: 26, z: 18, kind: 'energy' },
  { x: -28, z: -16, kind: 'medkit' },
  { x: 36, z: 4, kind: 'shield' },
  { x: -38, z: 6, kind: 'energy' },
  { x: 8, z: 0, kind: 'airdrop' },
  { x: -16, z: -34, kind: 'shield' },
  { x: 18, z: 34, kind: 'medkit' },
];

// --- Minimal RFC-6455 WebSocket implementation (zero dependencies) ---
const clients = new Map(); // id -> client
const rooms = new Map();   // code -> room
let nextClientSeq = 1;

function encodeWsFrame(payload, opcode = 0x1) {
  const buf = Buffer.isBuffer(payload) ? payload : Buffer.from(payload, 'utf8');
  const len = buf.length;
  let header;
  if (len < 126) {
    header = Buffer.alloc(2);
    header[0] = 0x80 | opcode;
    header[1] = len;
  } else if (len < 65536) {
    header = Buffer.alloc(4);
    header[0] = 0x80 | opcode;
    header[1] = 126;
    header.writeUInt16BE(len, 2);
  } else {
    header = Buffer.alloc(10);
    header[0] = 0x80 | opcode;
    header[1] = 127;
    header.writeBigUInt64BE(BigInt(len), 2);
  }
  return Buffer.concat([header, buf]);
}

function sendJson(client, obj) {
  if (!client || client.closed || client.socket.destroyed) return;
  try {
    client.socket.write(encodeWsFrame(JSON.stringify(obj), 0x1));
  } catch {
    closeClient(client);
  }
}

function broadcastRoom(room, obj, excludeId = null) {
  const frame = encodeWsFrame(JSON.stringify(obj), 0x1);
  for (const cid of room.connections) {
    if (cid === excludeId) continue;
    const c = clients.get(cid);
    if (c && !c.closed && !c.socket.destroyed) {
      try {
        c.socket.write(frame);
      } catch {
        closeClient(c);
      }
    }
  }
}

function getLocalIps() {
  const nets = os.networkInterfaces();
  const ips = [];
  for (const name of Object.keys(nets)) {
    for (const net of nets[name] || []) {
      if (net.family === 'IPv4' && !net.internal) {
        ips.push(net.address);
      }
    }
  }
  return ips;
}

function generateRoomCode() {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  for (let tries = 0; tries < 50; tries++) {
    let code = '';
    for (let i = 0; i < 4; i++) {
      code += chars[Math.floor(Math.random() * chars.length)];
    }
    if (!rooms.has(code)) return code;
  }
  return String(Date.now()).slice(-4);
}

function sanitizeName(raw) {
  const s = String(raw || 'Player').replace(/[^\w\s-]/g, '').trim().slice(0, 16);
  return s || 'Player';
}

function sanitizeChar(raw) {
  return CHARACTER_IDS.includes(raw) ? raw : 'sid';
}

function maxPlayersForMode(mode) {
  return mode === '2v2' ? 4 : 2;
}

function createRoom({ hostClient, name, characterId, mode, isPublic, botFill }) {
  const code = generateRoomCode();
  const validMode = mode === '2v2' ? '2v2' : '1v1';
  const room = {
    code,
    mode: validMode,
    maxPlayers: maxPlayersForMode(validMode),
    isPublic: isPublic !== false,
    botFill: botFill !== false,
    hostId: hostClient.id,
    phase: 'lobby', // lobby | countdown | playing | roundOver | matchOver
    phaseTimer: 0,
    round: 1,
    scores: { blue: 0, red: 0 },
    targetRounds: TARGET_ROUNDS,
    connections: new Set([hostClient.id]),
    players: new Map(), // id -> fighter/player record
    spectators: new Set(),
    bots: new Map(),
    pickups: new Map(),
    pickupSeq: 1,
    zone: {
      x: 0,
      z: 0,
      radius: 82,
      targetX: 0,
      targetZ: 0,
      targetRadius: 52,
      stage: 0,
      timer: 18,
      shrinking: false,
      dps: 0,
    },
    roundWinner: null,
    matchWinner: null,
    createdAt: Date.now(),
    lastPickupSpawn: Date.now(),
  };

  const p = {
    id: hostClient.id,
    name: sanitizeName(name),
    characterId: sanitizeChar(characterId),
    team: 'blue',
    slot: 0,
    ready: true,
    isBot: false,
    isHost: true,
    alive: true,
    hp: 100,
    maxHp: 100,
    shield: 35,
    maxShield: 100,
    kills: 0,
    deaths: 0,
    damageDealt: 0,
    x: SPAWN_POINTS.blue[0].x,
    y: 0,
    z: SPAWN_POINTS.blue[0].z,
    yaw: SPAWN_POINTS.blue[0].yaw,
    pitch: 0,
    crouch: false,
    moving: false,
    anim: 'idle',
    lastDamageAt: 0,
    lastHitSeq: 0,
  };

  room.players.set(hostClient.id, p);
  rooms.set(code, room);
  hostClient.roomCode = code;
  hostClient.name = p.name;
  return room;
}

function assignTeamAndSlot(room) {
  const perTeam = room.mode === '2v2' ? 2 : 1;
  let blueCount = 0;
  let redCount = 0;
  const usedSlots = new Set();
  for (const p of room.players.values()) {
    if (p.isBot) continue;
    if (p.team === 'blue') blueCount++;
    else redCount++;
    usedSlots.add(`${p.team}:${p.slot}`);
  }
  if (blueCount + redCount >= room.maxPlayers) {
    return null;
  }
  const team = blueCount <= redCount ? 'blue' : 'red';
  for (let s = 0; s < perTeam; s++) {
    if (!usedSlots.has(`${team}:${s}`)) return { team, slot: s };
  }
  const alt = team === 'blue' ? 'red' : 'blue';
  for (let s = 0; s < perTeam; s++) {
    if (!usedSlots.has(`${alt}:${s}`)) return { team: alt, slot: s };
  }
  return null;
}

function serializePlayer(p) {
  return {
    id: p.id,
    name: p.name,
    characterId: p.characterId,
    team: p.team,
    slot: p.slot,
    ready: p.ready,
    isBot: p.isBot,
    isHost: p.isHost,
    alive: p.alive,
    hp: Math.round(p.hp),
    maxHp: p.maxHp,
    shield: Math.round(p.shield),
    maxShield: p.maxShield,
    kills: p.kills,
    deaths: p.deaths,
    damageDealt: Math.round(p.damageDealt),
    x: Number(p.x.toFixed(2)),
    y: Number(p.y.toFixed(2)),
    z: Number(p.z.toFixed(2)),
    yaw: Number(p.yaw.toFixed(3)),
    pitch: Number(p.pitch.toFixed(3)),
    crouch: !!p.crouch,
    moving: !!p.moving,
    anim: p.anim || 'idle',
  };
}

function serializeRoom(room) {
  const players = [];
  for (const p of room.players.values()) players.push(serializePlayer(p));
  for (const b of room.bots.values()) players.push(serializePlayer(b));
  return {
    code: room.code,
    mode: room.mode,
    maxPlayers: room.maxPlayers,
    isPublic: room.isPublic,
    botFill: room.botFill,
    hostId: room.hostId,
    phase: room.phase,
    phaseTimer: Number(room.phaseTimer.toFixed(2)),
    round: room.round,
    scores: room.scores,
    targetRounds: room.targetRounds,
    roundWinner: room.roundWinner,
    matchWinner: room.matchWinner,
    spectatorCount: room.spectators.size,
    players,
    pickups: Array.from(room.pickups.values()),
    zone: {
      x: Number(room.zone.x.toFixed(2)),
      z: Number(room.zone.z.toFixed(2)),
      radius: Number(room.zone.radius.toFixed(2)),
      targetX: Number(room.zone.targetX.toFixed(2)),
      targetZ: Number(room.zone.targetZ.toFixed(2)),
      targetRadius: Number(room.zone.targetRadius.toFixed(2)),
      stage: room.zone.stage,
      timer: Number(room.zone.timer.toFixed(1)),
      shrinking: room.zone.shrinking,
      dps: room.zone.dps,
    },
  };
}

function getPublicRoomsSummary() {
  const list = [];
  for (const r of rooms.values()) {
    if (!r.isPublic) continue;
    const host = r.players.get(r.hostId);
    list.push({
      code: r.code,
      hostName: host ? host.name : 'Host',
      mode: r.mode,
      humanCount: r.players.size,
      maxPlayers: r.maxPlayers,
      phase: r.phase,
      scores: r.scores,
      botFill: r.botFill,
      spectatorCount: r.spectators.size,
      createdAt: r.createdAt,
    });
  }
  list.sort((a, b) => b.createdAt - a.createdAt);
  return list;
}

function allFighters(room) {
  return [...room.players.values(), ...room.bots.values()];
}

function findFighter(room, id) {
  return room.players.get(id) || room.bots.get(id) || null;
}

function resetPickups(room) {
  room.pickups.clear();
  PICKUP_SPOTS.forEach((spot, idx) => {
    const id = `pk_${room.pickupSeq++}`;
    room.pickups.set(id, {
      id,
      x: spot.x,
      z: spot.z,
      kind: spot.kind,
      active: true,
      respawnAt: 0,
    });
  });
  // Slight shuffle bonus spot
  if (room.pickups.size === 0) return;
}

function populateBotsForMatch(room) {
  room.bots.clear();
  if (!room.botFill) return;
  const perTeam = room.mode === '2v2' ? 2 : 1;
  const usedChars = new Set([...room.players.values()].map((p) => p.characterId));
  let pickIdx = 0;

  const pickChar = () => {
    for (let i = 0; i < CHARACTER_IDS.length; i++) {
      const c = CHARACTER_IDS[(pickIdx + i) % CHARACTER_IDS.length];
      if (!usedChars.has(c)) {
        usedChars.add(c);
        pickIdx += i + 1;
        return c;
      }
    }
    return CHARACTER_IDS[pickIdx++ % CHARACTER_IDS.length];
  };

  for (const team of ['blue', 'red']) {
    const usedSlots = new Set(
      [...room.players.values()].filter((p) => p.team === team).map((p) => p.slot)
    );
    for (let slot = 0; slot < perTeam; slot++) {
      if (usedSlots.has(slot)) continue;
      const charId = pickChar();
      const id = `bot_${team}_${slot}`;
      const sp = SPAWN_POINTS[team][slot] || SPAWN_POINTS[team][0];
      room.bots.set(id, {
        id,
        name: BOT_NAMES[charId] || 'BB-BOT',
        characterId: charId,
        team,
        slot,
        ready: true,
        isBot: true,
        isHost: false,
        alive: true,
        hp: 100,
        maxHp: 100,
        shield: 35,
        maxShield: 100,
        kills: 0,
        deaths: 0,
        damageDealt: 0,
        x: sp.x,
        y: 0,
        z: sp.z,
        yaw: sp.yaw,
        pitch: 0,
        crouch: false,
        moving: false,
        anim: 'idle',
      });
    }
  }
}

function resetZone(room) {
  const ox = (Math.random() - 0.5) * 24;
  const oz = (Math.random() - 0.5) * 24;
  room.zone = {
    x: 0,
    z: 0,
    radius: 82,
    targetX: ox,
    targetZ: oz,
    targetRadius: 46,
    stage: 1,
    timer: 16,
    shrinking: false,
    dps: 1.5,
  };
}

function startRound(room) {
  room.roundWinner = null;
  room.phase = 'countdown';
  room.phaseTimer = 3.2;

  for (const f of allFighters(room)) {
    const sp = SPAWN_POINTS[f.team][f.slot] || SPAWN_POINTS[f.team][0];
    f.x = sp.x;
    f.y = 0;
    f.z = sp.z;
    f.yaw = sp.yaw;
    f.pitch = 0;
    f.hp = f.maxHp;
    f.shield = 35;
    f.alive = true;
    f.crouch = false;
    f.moving = false;
    f.anim = 'idle';
  }

  resetPickups(room);
  resetZone(room);

  broadcastRoom(room, {
    type: 'roundStart',
    room: serializeRoom(room),
  });
}

function startMatch(room) {
  room.scores = { blue: 0, red: 0 };
  room.round = 1;
  room.matchWinner = null;
  room.roundWinner = null;
  for (const p of room.players.values()) {
    p.kills = 0;
    p.deaths = 0;
    p.damageDealt = 0;
  }
  populateBotsForMatch(room);
  startRound(room);
}

function checkRoundOutcome(room) {
  if (room.phase !== 'playing') return;
  const fighters = allFighters(room);
  const blueTotal = fighters.filter((f) => f.team === 'blue').length;
  const redTotal = fighters.filter((f) => f.team === 'red').length;
  if (blueTotal === 0 || redTotal === 0) return;

  const blueAlive = fighters.filter((f) => f.team === 'blue' && f.alive).length;
  const redAlive = fighters.filter((f) => f.team === 'red' && f.alive).length;

  if (blueAlive === 0 || redAlive === 0) {
    const winner = blueAlive > redAlive ? 'blue' : redAlive > blueAlive ? 'red' : 'draw';
    room.roundWinner = winner;
    if (winner === 'blue' || winner === 'red') {
      room.scores[winner] += 1;
    }

    if (room.scores.blue >= room.targetRounds || room.scores.red >= room.targetRounds) {
      room.matchWinner = room.scores.blue >= room.targetRounds ? 'blue' : 'red';
      room.phase = 'matchOver';
      room.phaseTimer = 0;
      broadcastRoom(room, {
        type: 'matchOver',
        winner: room.matchWinner,
        scores: room.scores,
        room: serializeRoom(room),
      });
    } else {
      room.phase = 'roundOver';
      room.phaseTimer = 3.8;
      broadcastRoom(room, {
        type: 'roundOver',
        winner,
        round: room.round,
        scores: room.scores,
        room: serializeRoom(room),
      });
    }
  }
}

function applyDamage(room, target, attacker, rawDamage, meta = {}) {
  if (room.phase !== 'playing' || !target || !target.alive) return;
  const dmg = Math.max(1, Math.min(85, Number(rawDamage) || 0));
  if (attacker && attacker.id !== target.id && attacker.team === target.team && meta.hitKind !== 'zone') {
    return; // No friendly fire
  }

  let rem = dmg;
  if (target.shield > 0 && meta.hitKind !== 'zone') {
    const absorb = Math.min(target.shield, rem * 0.65);
    target.shield = Math.max(0, target.shield - absorb);
    rem -= absorb;
  }
  target.hp = Math.max(0, target.hp - rem);
  target.lastDamageAt = Date.now();

  if (attacker && attacker.id !== target.id) {
    attacker.damageDealt += dmg;
  }

  const knockedOut = target.hp <= 0;
  if (knockedOut) {
    target.alive = false;
    target.deaths += 1;
    target.anim = 'ko';
    if (attacker && attacker.id !== target.id) {
      attacker.kills += 1;
    }
  }

  broadcastRoom(room, {
    type: 'damaged',
    targetId: target.id,
    attackerId: attacker ? attacker.id : null,
    attackerName: attacker ? attacker.name : 'EVICTION ZONE',
    targetName: target.name,
    damage: Math.round(dmg),
    hp: Math.round(target.hp),
    shield: Math.round(target.shield),
    hitKind: meta.hitKind || 'bullet',
    headshot: !!meta.headshot,
    dir: meta.dir || null,
    knockback: Number(meta.knockback || 0),
    stunSec: Number(meta.stunSec || 0),
    slowSec: Number(meta.slowSec || 0),
    empSec: Number(meta.empSec || 0),
    revealSec: Number(meta.revealSec || 0),
    ko: knockedOut,
  });

  if (knockedOut) {
    broadcastRoom(room, {
      type: 'ko',
      targetId: target.id,
      targetName: target.name,
      targetTeam: target.team,
      attackerId: attacker ? attacker.id : null,
      attackerName: attacker ? attacker.name : 'EVICTION ZONE',
      attackerTeam: attacker ? attacker.team : null,
      hitKind: meta.hitKind || 'bullet',
      headshot: !!meta.headshot,
    });
    checkRoundOutcome(room);
  }
}

function leaveRoom(client) {
  const code = client.roomCode;
  if (!code) return;
  const room = rooms.get(code);
  client.roomCode = null;
  if (!room) return;

  room.connections.delete(client.id);
  room.spectators.delete(client.id);
  const removed = room.players.get(client.id);
  room.players.delete(client.id);

  if (room.players.size === 0 && room.spectators.size === 0) {
    rooms.delete(code);
    return;
  }

  if (room.hostId === client.id) {
    const nextHost = room.players.values().next().value;
    if (nextHost) {
      room.hostId = nextHost.id;
      for (const p of room.players.values()) p.isHost = p.id === room.hostId;
    } else if (room.spectators.size > 0) {
      const nextSpec = room.spectators.values().next().value;
      room.hostId = nextSpec;
    }
  }

  if (removed) {
    broadcastRoom(room, {
      type: 'system',
      text: `${removed.name} left the house.`,
    });
  }

  broadcastRoom(room, {
    type: 'roomState',
    room: serializeRoom(room),
  });

  if (room.phase === 'playing') {
    checkRoundOutcome(room);
  }
}

function handleMessage(client, msg) {
  if (!msg || typeof msg.type !== 'string') return;

  switch (msg.type) {
    case 'ping':
      sendJson(client, { type: 'pong', t: msg.t });
      return;

    case 'listRooms':
      sendJson(client, { type: 'rooms', rooms: getPublicRoomsSummary() });
      return;

    case 'createRoom': {
      leaveRoom(client);
      const room = createRoom({
        hostClient: client,
        name: msg.name,
        characterId: msg.characterId,
        mode: msg.mode,
        isPublic: msg.isPublic,
        botFill: msg.botFill,
      });
      sendJson(client, {
        type: 'joined',
        selfId: client.id,
        role: 'player',
        room: serializeRoom(room),
      });
      return;
    }

    case 'quickPlay': {
      leaveRoom(client);
      const desiredMode = msg.mode === '2v2' ? '2v2' : '1v1';
      let found = null;
      if (!msg.soloOnly) {
        for (const r of rooms.values()) {
          if (r.isPublic && r.phase === 'lobby' && r.mode === desiredMode && r.players.size < r.maxPlayers) {
            found = r;
            break;
          }
        }
      }
      if (found) {
        joinExistingRoom(client, found, msg.name, msg.characterId);
      } else {
        const room = createRoom({
          hostClient: client,
          name: msg.name,
          characterId: msg.characterId,
          mode: desiredMode,
          isPublic: !msg.soloOnly,
          botFill: true,
        });
        sendJson(client, {
          type: 'joined',
          selfId: client.id,
          role: 'player',
          room: serializeRoom(room),
        });
        if (msg.autoStart) {
          startMatch(room);
        }
      }
      return;
    }

    case 'joinRoom': {
      const code = String(msg.code || '').toUpperCase().trim();
      const room = rooms.get(code);
      if (!room) {
        sendJson(client, { type: 'error', message: `Room "${code}" not found on this network.` });
        return;
      }
      leaveRoom(client);
      joinExistingRoom(client, room, msg.name, msg.characterId);
      return;
    }

    case 'leaveRoom':
      leaveRoom(client);
      sendJson(client, { type: 'left' });
      return;
  }

  // Room-scoped messages below
  const room = rooms.get(client.roomCode);
  if (!room) return;
  const selfPlayer = room.players.get(client.id);

  switch (msg.type) {
    case 'selectCharacter': {
      if (!selfPlayer) return;
      selfPlayer.characterId = sanitizeChar(msg.characterId);
      broadcastRoom(room, { type: 'roomState', room: serializeRoom(room) });
      break;
    }
    case 'switchTeam': {
      if (!selfPlayer || room.phase !== 'lobby') return;
      const targetTeam = msg.team === 'red' ? 'red' : 'blue';
      const perTeam = room.mode === '2v2' ? 2 : 1;
      const usedSlots = new Set(
        [...room.players.values()].filter((p) => p.team === targetTeam && p.id !== selfPlayer.id).map((p) => p.slot)
      );
      for (let s = 0; s < perTeam; s++) {
        if (!usedSlots.has(s)) {
          selfPlayer.team = targetTeam;
          selfPlayer.slot = s;
          broadcastRoom(room, { type: 'roomState', room: serializeRoom(room) });
          break;
        }
      }
      break;
    }
    case 'setReady': {
      if (!selfPlayer) return;
      selfPlayer.ready = !!msg.ready;
      broadcastRoom(room, { type: 'roomState', room: serializeRoom(room) });
      break;
    }
    case 'toggleBotFill': {
      if (room.hostId !== client.id || room.phase !== 'lobby') return;
      room.botFill = !!msg.botFill;
      broadcastRoom(room, { type: 'roomState', room: serializeRoom(room) });
      break;
    }
    case 'setMode': {
      if (room.hostId !== client.id || room.phase !== 'lobby') return;
      room.mode = msg.mode === '2v2' ? '2v2' : '1v1';
      room.maxPlayers = maxPlayersForMode(room.mode);
      broadcastRoom(room, { type: 'roomState', room: serializeRoom(room) });
      break;
    }
    case 'startMatch': {
      if (room.hostId !== client.id) return;
      if (room.phase === 'lobby' || room.phase === 'matchOver') {
        startMatch(room);
      }
      break;
    }
    case 'rematch': {
      if (room.hostId !== client.id) return;
      startMatch(room);
      break;
    }
    case 'state': {
      if (!selfPlayer || !selfPlayer.alive) return;
      selfPlayer.x = Math.max(-MAP_HALF, Math.min(MAP_HALF, Number(msg.x) || 0));
      selfPlayer.y = Math.max(-4, Math.min(18, Number(msg.y) || 0));
      selfPlayer.z = Math.max(-MAP_HALF, Math.min(MAP_HALF, Number(msg.z) || 0));
      selfPlayer.yaw = Number(msg.yaw) || 0;
      selfPlayer.pitch = Number(msg.pitch) || 0;
      selfPlayer.crouch = !!msg.crouch;
      selfPlayer.moving = !!msg.moving;
      if (typeof msg.anim === 'string') selfPlayer.anim = msg.anim.slice(0, 16);
      broadcastRoom(
        room,
        {
          type: 'pState',
          id: selfPlayer.id,
          x: selfPlayer.x,
          y: selfPlayer.y,
          z: selfPlayer.z,
          yaw: selfPlayer.yaw,
          pitch: selfPlayer.pitch,
          crouch: selfPlayer.crouch,
          moving: selfPlayer.moving,
          anim: selfPlayer.anim,
          hp: Math.round(selfPlayer.hp),
          shield: Math.round(selfPlayer.shield),
        },
        client.id
      );
      break;
    }
    case 'botStates': {
      if (room.hostId !== client.id || !Array.isArray(msg.bots)) return;
      const updates = [];
      for (const b of msg.bots) {
        const bot = room.bots.get(b.id);
        if (!bot || !bot.alive) continue;
        bot.x = Math.max(-MAP_HALF, Math.min(MAP_HALF, Number(b.x) || 0));
        bot.y = Math.max(-4, Math.min(18, Number(b.y) || 0));
        bot.z = Math.max(-MAP_HALF, Math.min(MAP_HALF, Number(b.z) || 0));
        bot.yaw = Number(b.yaw) || 0;
        bot.moving = !!b.moving;
        bot.crouch = !!b.crouch;
        bot.anim = typeof b.anim === 'string' ? b.anim.slice(0, 16) : 'idle';
        updates.push({
          id: bot.id,
          x: Number(bot.x.toFixed(2)),
          y: Number(bot.y.toFixed(2)),
          z: Number(bot.z.toFixed(2)),
          yaw: Number(bot.yaw.toFixed(3)),
          moving: bot.moving,
          crouch: bot.crouch,
          anim: bot.anim,
          hp: Math.round(bot.hp),
          shield: Math.round(bot.shield),
        });
      }
      if (updates.length > 0) {
        broadcastRoom(room, { type: 'botStates', bots: updates }, client.id);
      }
      break;
    }
    case 'fire': {
      const actorId = msg.actorId && room.hostId === client.id && room.bots.has(msg.actorId)
        ? msg.actorId
        : selfPlayer?.id;
      if (!actorId) return;
      broadcastRoom(
        room,
        {
          type: 'fire',
          actorId,
          origin: msg.origin,
          dir: msg.dir,
          color: msg.color,
          weaponType: msg.weaponType || 'pulse',
        },
        client.id
      );
      break;
    }
    case 'weaponSwitch': {
      const actorId = selfPlayer?.id;
      if (!actorId) return;
      broadcastRoom(room, { type: 'weaponSwitch', actorId, weaponId: String(msg.weaponId || 'm416') }, client.id);
      break;
    }
    case 'grenade': {
      const actorId = selfPlayer?.id;
      if (!actorId) return;
      broadcastRoom(room, { type: 'grenade', actorId, origin: msg.origin, vel: msg.vel }, client.id);
      break;
    }
    case 'hit': {
      const target = findFighter(room, msg.targetId);
      const attackerId = msg.attackerId && room.hostId === client.id && room.bots.has(msg.attackerId)
        ? msg.attackerId
        : selfPlayer?.id || null;
      const attacker = attackerId ? findFighter(room, attackerId) : null;
      if (!target) return;
      // Allow player to report hits they landed OR host to report bot hits
      if (attacker && attacker.isBot && room.hostId !== client.id) return;
      applyDamage(room, target, attacker, msg.damage, {
        hitKind: msg.hitKind,
        headshot: !!msg.headshot,
        dir: msg.dir,
        knockback: msg.knockback,
        stunSec: msg.stunSec,
        slowSec: msg.slowSec,
        empSec: msg.empSec,
        revealSec: msg.revealSec,
      });
      break;
    }
    case 'power': {
      const actor = msg.actorId && room.hostId === client.id && room.bots.has(msg.actorId)
        ? room.bots.get(msg.actorId)
        : selfPlayer;
      if (!actor || !actor.alive) return;
      if (msg.shieldGain) {
        actor.shield = Math.min(actor.maxShield, actor.shield + Math.min(45, Number(msg.shieldGain) || 0));
      }
      if (msg.healGain) {
        actor.hp = Math.min(actor.maxHp, actor.hp + Math.min(30, Number(msg.healGain) || 0));
      }
      broadcastRoom(room, {
        type: 'power',
        actorId: actor.id,
        characterId: actor.characterId,
        origin: msg.origin,
        dir: msg.dir,
        extra: msg.extra || null,
        hp: Math.round(actor.hp),
        shield: Math.round(actor.shield),
      });
      break;
    }
    case 'dialogue': {
      const actor = msg.actorId && room.hostId === client.id && room.bots.has(msg.actorId)
        ? room.bots.get(msg.actorId)
        : selfPlayer;
      if (!actor) return;
      broadcastRoom(room, {
        type: 'dialogue',
        actorId: actor.id,
        actorName: actor.name,
        characterId: actor.characterId,
        team: actor.team,
        line: String(msg.line || '').slice(0, 140),
        index: Number(msg.index) || 0,
      });
      break;
    }
    case 'emote': {
      const actor = msg.actorId && room.hostId === client.id && room.bots.has(msg.actorId)
        ? room.bots.get(msg.actorId)
        : selfPlayer;
      if (!actor) return;
      broadcastRoom(room, {
        type: 'emote',
        actorId: actor.id,
        characterId: actor.characterId,
        emoteId: String(msg.emoteId || 'default').slice(0, 24),
      });
      break;
    }
    case 'pickup': {
      const actor = msg.actorId && room.hostId === client.id && room.bots.has(msg.actorId)
        ? room.bots.get(msg.actorId)
        : selfPlayer;
      const pk = room.pickups.get(msg.pickupId);
      if (!actor || !actor.alive || !pk || !pk.active) return;
      pk.active = false;
      pk.respawnAt = Date.now() + 18000;
      if (pk.kind === 'medkit') {
        actor.hp = Math.min(actor.maxHp, actor.hp + 40);
      } else if (pk.kind === 'shield') {
        actor.shield = Math.min(actor.maxShield, actor.shield + 45);
      } else if (pk.kind === 'airdrop') {
        actor.hp = Math.min(actor.maxHp, actor.hp + 35);
        actor.shield = Math.min(actor.maxShield, actor.shield + 50);
      }
      broadcastRoom(room, {
        type: 'pickupTaken',
        pickupId: pk.id,
        actorId: actor.id,
        kind: pk.kind,
        hp: Math.round(actor.hp),
        shield: Math.round(actor.shield),
      });
      break;
    }
    case 'chat': {
      const text = String(msg.text || '').trim().slice(0, 120);
      if (!text) return;
      broadcastRoom(room, {
        type: 'chat',
        senderName: selfPlayer ? selfPlayer.name : client.name || 'Spectator',
        team: selfPlayer ? selfPlayer.team : 'spectator',
        text,
      });
      break;
    }
  }
}

function joinExistingRoom(client, room, rawName, rawChar) {
  const name = sanitizeName(rawName);
  client.name = name;
  room.connections.add(client.id);
  client.roomCode = room.code;

  const slotInfo = room.phase === 'lobby' ? assignTeamAndSlot(room) : null;
  if (slotInfo) {
    const sp = SPAWN_POINTS[slotInfo.team][slotInfo.slot] || SPAWN_POINTS[slotInfo.team][0];
    const p = {
      id: client.id,
      name,
      characterId: sanitizeChar(rawChar),
      team: slotInfo.team,
      slot: slotInfo.slot,
      ready: true,
      isBot: false,
      isHost: false,
      alive: true,
      hp: 100,
      maxHp: 100,
      shield: 35,
      maxShield: 100,
      kills: 0,
      deaths: 0,
      damageDealt: 0,
      x: sp.x,
      y: 0,
      z: sp.z,
      yaw: sp.yaw,
      pitch: 0,
      crouch: false,
      moving: false,
      anim: 'idle',
      lastDamageAt: 0,
    };
    room.players.set(client.id, p);
    sendJson(client, {
      type: 'joined',
      selfId: client.id,
      role: 'player',
      room: serializeRoom(room),
    });
    broadcastRoom(
      room,
      {
        type: 'roomState',
        room: serializeRoom(room),
      },
      client.id
    );
    broadcastRoom(room, { type: 'system', text: `${name} entered the Bigg Boss house!` });
  } else {
    room.spectators.add(client.id);
    sendJson(client, {
      type: 'joined',
      selfId: client.id,
      role: 'spectator',
      room: serializeRoom(room),
    });
    broadcastRoom(room, {
      type: 'system',
      text: `${name} joined as spectator.`,
    });
  }
}

function closeClient(client) {
  if (client.closed) return;
  client.closed = true;
  leaveRoom(client);
  clients.delete(client.id);
  try {
    client.socket.destroy();
  } catch {
    // ignore
  }
}

// --- Room simulation tick (10 Hz server authority for phases, pickups & zone) ---
const TICK_MS = 100;
let tickCounter = 0;

setInterval(() => {
  tickCounter++;
  const dt = TICK_MS / 1000;
  const now = Date.now();

  for (const room of rooms.values()) {
    if (room.phase === 'countdown') {
      room.phaseTimer -= dt;
      if (room.phaseTimer <= 0) {
        room.phase = 'playing';
        room.phaseTimer = 0;
        broadcastRoom(room, {
          type: 'phaseChange',
          phase: 'playing',
          round: room.round,
          zone: room.zone,
        });
      }
      continue;
    }

    if (room.phase === 'roundOver') {
      room.phaseTimer -= dt;
      if (room.phaseTimer <= 0) {
        room.round += 1;
        startRound(room);
      }
      continue;
    }

    if (room.phase !== 'playing') continue;

    // Update shrinking Blue Eviction Zone
    const z = room.zone;
    if (!z.shrinking) {
      z.timer -= dt;
      if (z.timer <= 0) {
        z.shrinking = true;
        z.timer = 14;
      }
    } else {
      const shrinkSpeed = 2.6 + z.stage * 0.6;
      const distR = z.radius - z.targetRadius;
      if (distR > 0.2) {
        const step = Math.min(distR, shrinkSpeed * dt);
        const t = distR > 0 ? step / distR : 1;
        z.radius -= step;
        z.x += (z.targetX - z.x) * t;
        z.z += (z.targetZ - z.z) * t;
      } else {
        z.shrinking = false;
        z.stage += 1;
        z.timer = 10;
        const nextR = Math.max(8, z.targetRadius * 0.56);
        z.targetRadius = nextR;
        z.targetX = z.x + (Math.random() - 0.5) * Math.max(4, z.radius * 0.28);
        z.targetZ = z.z + (Math.random() - 0.5) * Math.max(4, z.radius * 0.28);
        z.dps = Math.min(12, 1.5 + z.stage * 1.4);
      }
    }

    // Apply zone damage every 1 second
    if (tickCounter % 10 === 0) {
      for (const f of allFighters(room)) {
        if (!f.alive) continue;
        const d = Math.hypot(f.x - z.x, f.z - z.z);
        if (d > z.radius) {
          applyDamage(room, f, null, z.dps, { hitKind: 'zone' });
        }
      }
      // Respawn loot pickups
      const respawned = [];
      for (const pk of room.pickups.values()) {
        if (!pk.active && now >= pk.respawnAt) {
          pk.active = true;
          respawned.push(pk);
        }
      }
      if (respawned.length > 0) {
        broadcastRoom(room, { type: 'pickupsRespawn', pickups: respawned });
      }
    }

    // Broadcast zone snapshot 2x per second
    if (tickCounter % 5 === 0) {
      broadcastRoom(room, {
        type: 'zoneUpdate',
        zone: {
          x: Number(z.x.toFixed(2)),
          z: Number(z.z.toFixed(2)),
          radius: Number(z.radius.toFixed(2)),
          targetX: Number(z.targetX.toFixed(2)),
          targetZ: Number(z.targetZ.toFixed(2)),
          targetRadius: Number(z.targetRadius.toFixed(2)),
          stage: z.stage,
          timer: Number(z.timer.toFixed(1)),
          shrinking: z.shrinking,
          dps: z.dps,
        },
      });
    }
  }
}, TICK_MS);

// --- HTTP Server ---
const server = http.createServer((req, res) => {
  const url = new URL(req.url || '/', `http://${req.headers.host || 'localhost'}`);
  const pathname = decodeURIComponent(url.pathname);

  if (pathname === '/favicon.ico') {
    res.writeHead(204);
    res.end();
    return;
  }

  if (pathname === '/api/info') {
    const ips = getLocalIps();
    const lanUrls = ips.map((ip) => `http://${ip}:${PORT}`);
    res.writeHead(200, {
      'Content-Type': 'application/json; charset=utf-8',
      'Access-Control-Allow-Origin': '*',
      'Cache-Control': 'no-store',
    });
    res.end(
      JSON.stringify({
        name: 'Big Boss 3D',
        port: PORT,
        localIps: ips,
        lanUrls,
        roomCount: rooms.size,
        onlinePlayers: clients.size,
      })
    );
    return;
  }

  if (pathname === '/api/rooms') {
    res.writeHead(200, {
      'Content-Type': 'application/json; charset=utf-8',
      'Access-Control-Allow-Origin': '*',
      'Cache-Control': 'no-store',
    });
    res.end(JSON.stringify({ rooms: getPublicRoomsSummary() }));
    return;
  }

  // Static files
  let rel = pathname === '/' ? '/index.html' : pathname;
  const target = path.normalize(path.join(PUBLIC_DIR, rel));
  if (!target.startsWith(PUBLIC_DIR)) {
    res.writeHead(403);
    res.end('Forbidden');
    return;
  }

  fs.stat(target, (err, stat) => {
    if (err || !stat.isFile()) {
      res.writeHead(404, { 'Content-Type': 'text/plain' });
      res.end('Not found');
      return;
    }
    const ext = path.extname(target).toLowerCase();
    res.writeHead(200, {
      'Content-Type': MIME_TYPES[ext] || 'application/octet-stream',
      'Cache-Control': ext === '.js' || ext === '.html' || ext === '.css' ? 'no-cache' : 'public, max-age=3600',
    });
    fs.createReadStream(target).pipe(res);
  });
});

// --- WebSocket upgrade handler ---
server.on('upgrade', (req, socket) => {
  const key = req.headers['sec-websocket-key'];
  if (!key) {
    socket.destroy();
    return;
  }

  const accept = crypto
    .createHash('sha1')
    .update(key + '258EAFA5-E914-47DA-95CA-C5AB0DC85B11')
    .digest('base64');

  socket.write(
    [
      'HTTP/1.1 101 Switching Protocols',
      'Upgrade: websocket',
      'Connection: Upgrade',
      `Sec-WebSocket-Accept: ${accept}`,
      '\r\n',
    ].join('\r\n')
  );

  socket.setNoDelay(true);

  const client = {
    id: `p_${nextClientSeq++}_${crypto.randomBytes(2).toString('hex')}`,
    socket,
    name: 'Player',
    roomCode: null,
    closed: false,
    buffer: Buffer.alloc(0),
    fragParts: [],
    fragOpcode: 0,
  };
  clients.set(client.id, client);

  sendJson(client, {
    type: 'welcome',
    id: client.id,
    rooms: getPublicRoomsSummary(),
  });

  socket.on('data', (chunk) => {
    if (client.closed) return;
    client.buffer = Buffer.concat([client.buffer, chunk]);

    while (client.buffer.length >= 2) {
      const b0 = client.buffer[0];
      const b1 = client.buffer[1];
      const fin = (b0 & 0x80) !== 0;
      const opcode = b0 & 0x0f;
      const masked = (b1 & 0x80) !== 0;
      let payloadLen = b1 & 0x7f;
      let offset = 2;

      if (payloadLen === 126) {
        if (client.buffer.length < 4) return;
        payloadLen = client.buffer.readUInt16BE(2);
        offset = 4;
      } else if (payloadLen === 127) {
        if (client.buffer.length < 10) return;
        const bigLen = client.buffer.readBigUInt64BE(2);
        if (bigLen > 1024n * 1024n) {
          closeClient(client);
          return;
        }
        payloadLen = Number(bigLen);
        offset = 10;
      }

      if (payloadLen > 1024 * 1024) {
        closeClient(client);
        return;
      }

      const maskLen = masked ? 4 : 0;
      if (client.buffer.length < offset + maskLen + payloadLen) return;

      const mask = masked ? client.buffer.subarray(offset, offset + 4) : null;
      offset += maskLen;
      const rawPayload = Buffer.from(client.buffer.subarray(offset, offset + payloadLen));
      client.buffer = client.buffer.subarray(offset + payloadLen);

      if (mask) {
        for (let i = 0; i < rawPayload.length; i++) {
          rawPayload[i] ^= mask[i & 3];
        }
      }

      if (opcode === 0x8) {
        closeClient(client);
        return;
      }
      if (opcode === 0x9) {
        socket.write(encodeWsFrame(rawPayload, 0xA));
        continue;
      }
      if (opcode === 0xA) {
        continue;
      }

      if (opcode === 0x0) {
        client.fragParts.push(rawPayload);
        if (fin) {
          const full = Buffer.concat(client.fragParts);
          client.fragParts = [];
          if (client.fragOpcode === 0x1) {
            try {
              handleMessage(client, JSON.parse(full.toString('utf8')));
            } catch {
              // ignore malformed json
            }
          }
        }
      } else if (opcode === 0x1) {
        if (fin) {
          try {
            handleMessage(client, JSON.parse(rawPayload.toString('utf8')));
          } catch {
            // ignore malformed json
          }
        } else {
          client.fragOpcode = opcode;
          client.fragParts = [rawPayload];
        }
      }
    }
  });

  socket.on('close', () => closeClient(client));
  socket.on('error', () => closeClient(client));
});

server.listen(PORT, HOST, () => {
  const ips = getLocalIps();
  console.log('\n================================================');
  console.log('   BIG BOSS 3D — LAN & ROOM-CODE GAME SERVER');
  console.log('================================================');
  console.log(`  Local:   http://localhost:${PORT}`);
  if (ips.length > 0) {
    console.log('  Same Wi-Fi / LAN URLs (open on any phone/PC):');
    for (const ip of ips) {
      console.log(`    -> http://${ip}:${PORT}`);
    }
  }
  console.log('================================================\n');
});

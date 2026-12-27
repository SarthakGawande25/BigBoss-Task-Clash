import { CHARACTERS, getCharacter } from './characters.js';
import { BigBossEngine } from './engine.js';
import { sound } from './audio.js';

const el = (id) => document.getElementById(id);

const canvas = el('gameCanvas');
const minimapCanvas = el('minimapCanvas');
const lobbyOverlay = el('lobbyOverlay');
const roomOverlay = el('roomOverlay');
const hudOverlay = el('hudOverlay');

const connBadge = el('connBadge');
const connText = el('connText');
const playerNameInput = el('playerNameInput');
const roomCodeInput = el('roomCodeInput');
const lobbyError = el('lobbyError');
const lanUrlText = el('lanUrlText');
const publicRoomsList = el('publicRoomsList');
const characterList = el('characterList');
const charStatBars = el('charStatBars');

// State
let ws = null;
let connected = false;
let selfId = null;
let currentRoom = null;
let isSpectator = false;
let selectedMode = '1v1';
let selectedCharId = 'sid';
let customHostBase = null; // e.g. "http://192.168.43.1:3000" for direct APK-to-APK Wi-Fi joining
let lanPrimaryUrl = window.location.origin;
let toastTimer = null;
let lastCountdownInt = -1;

try {
  const savedName = localStorage.getItem('bb3d_name');
  if (savedName) playerNameInput.value = savedName;
  const savedChar = localStorage.getItem('bb3d_char');
  if (savedChar) selectedCharId = savedChar;
  const savedHost = localStorage.getItem('bb3d_host');
  if (savedHost) {
    customHostBase = savedHost;
    el('hostIpInput').value = savedHost.replace(/^https?:\/\//, '');
  }
} catch {}

const engine = new BigBossEngine(canvas, {
  onSend: (msg) => sendWs(msg),
  onHudTick: (hud) => updateHud(hud),
  onDamageNumber: (d) => spawnDamagePopup(d),
  onScoreboard: (show) => toggleScoreboard(show),
});
engine.setMinimapCanvas(minimapCanvas);

function activeHttpBase() {
  return customHostBase || window.location.origin;
}

function activeWsUrl() {
  const base = activeHttpBase();
  return base.replace(/^http/i, 'ws') + '/ws';
}

function connectWs() {
  if (ws) {
    try { ws.close(); } catch {}
  }
  const url = activeWsUrl();
  connText.textContent = customHostBase ? 'Linking Host…' : 'Connecting…';
  ws = new WebSocket(url);

  ws.onopen = () => {
    connected = true;
    connBadge.classList.add('online');
    connText.textContent = customHostBase ? 'Host Linked' : 'Wi-Fi Ready';
    const invite = new URLSearchParams(window.location.search).get('room');
    if (invite) roomCodeInput.value = invite.toUpperCase();
  };

  ws.onmessage = (ev) => {
    let msg;
    try { msg = JSON.parse(ev.data); } catch { return; }
    handleServerMessage(msg);
  };

  ws.onclose = () => {
    connected = false;
    connBadge.classList.remove('online');
    connText.textContent = 'Reconnecting…';
    setTimeout(connectWs, 2000);
  };
}

function sendWs(obj) {
  if (ws && ws.readyState === WebSocket.OPEN) ws.send(JSON.stringify(obj));
}

async function fetchLanInfo() {
  try {
    const res = await fetch(`${activeHttpBase()}/api/info`);
    if (!res.ok) return;
    const info = await res.json();
    lanPrimaryUrl = (info.lanUrls && info.lanUrls[0]) || activeHttpBase();
    lanUrlText.textContent = lanPrimaryUrl;
  } catch {
    lanUrlText.textContent = activeHttpBase();
  }
}

async function refreshRooms() {
  try {
    const res = await fetch(`${activeHttpBase()}/api/rooms`);
    if (!res.ok) return;
    const data = await res.json();
    renderPublicRooms(data.rooms || []);
  } catch {}
}

function renderPublicRooms(rooms) {
  if (!rooms || rooms.length === 0) {
    publicRoomsList.innerHTML = '<div class="rooms-empty">No open rooms yet — create one to play on Wi-Fi!</div>';
    return;
  }
  publicRoomsList.innerHTML = '';
  for (const r of rooms) {
    const row = document.createElement('div');
    row.className = 'room-row';
    row.innerHTML = `<div><strong>${r.code}</strong> · ${r.mode.toUpperCase()} · ${r.hostName} (${r.humanCount}/${r.maxPlayers})</div><button class="tiny-btn accent">JOIN</button>`;
    row.querySelector('button').addEventListener('click', () => {
      sound.unlock();
      sendWs({ type: 'joinRoom', code: r.code, name: getName(), characterId: selectedCharId });
    });
    publicRoomsList.appendChild(row);
  }
}

function getName() {
  const n = playerNameInput.value.trim() || 'Player';
  try { localStorage.setItem('bb3d_name', n); } catch {}
  return n;
}

function showError(text) {
  lobbyError.textContent = text;
  lobbyError.classList.remove('hidden');
  setTimeout(() => lobbyError.classList.add('hidden'), 4200);
}

function renderCharacters() {
  characterList.innerHTML = '';
  for (const ch of CHARACTERS) {
    const btn = document.createElement('button');
    btn.className = `char-card ${ch.id === selectedCharId ? 'active' : ''}`;
    btn.innerHTML = `<div class="char-swatch" style="background:${ch.color}">${ch.shortName}</div><div class="char-card-info"><strong>${ch.name}</strong><span>${ch.power.name}</span></div>`;
    btn.addEventListener('click', () => {
      sound.unlock();
      selectedCharId = ch.id;
      try { localStorage.setItem('bb3d_char', ch.id); } catch {}
      renderCharacters();
      updateShowcase();
      engine.setShowcaseCharacter(ch.id);
      if (currentRoom) sendWs({ type: 'selectCharacter', characterId: ch.id });
    });
    characterList.appendChild(btn);
  }
  updateShowcase();
}

function updateShowcase() {
  const ch = getCharacter(selectedCharId);
  el('showcaseTag').textContent = ch.shortName;
  el('showcaseTag').style.background = ch.color;
  el('showcaseName').textContent = ch.name;
  el('showcaseRole').textContent = ch.title;
  el('showcasePower').textContent = `⚡ ${ch.power.name}`;
  el('showcaseEmote').textContent = `★ ${ch.emote.name}`;
  el('showcaseQuote').textContent = `“${ch.dialogues[0]}”`;
  el('hudPowerLabel').textContent = ch.power.short;
  charStatBars.innerHTML = [
    ['POWER', ch.stats.powerRating],
    ['SPEED', ch.stats.speedRating],
    ['DEFENSE', ch.stats.defenseRating],
    ['CONTROL', ch.stats.controlRating],
  ]
    .map(([l, v]) => `<div class="stat-row"><span>${l}</span><div class="stat-track"><div class="stat-fill" style="width:${v}%;background:${ch.color}"></div></div><span>${v}</span></div>`)
    .join('');
}

function switchScreen(name) {
  lobbyOverlay.classList.toggle('hidden', name !== 'lobby');
  roomOverlay.classList.toggle('hidden', name !== 'room');
  hudOverlay.classList.toggle('hidden', name !== 'hud');
  const isTouch = 'ontouchstart' in window || navigator.maxTouchPoints > 0;
  el('touchControls').classList.toggle('hidden', !(name === 'hud' && isTouch));
  if (name !== 'hud') el('scopeOverlay').classList.add('hidden');
}

function renderRoomLobby(room) {
  el('activeRoomCode').textContent = room.code;
  el('minimapRoomCode').textContent = `ROOM ${room.code}`;
  el('roomModeLabel').textContent = `${room.mode.toUpperCase()} · FIRST TO ${room.targetRounds} ROUNDS`;
  const isHost = room.hostId === selfId;
  el('botFillToggle').checked = !!room.botFill;
  el('botFillToggle').disabled = !isHost;
  el('startMatchBtn').classList.toggle('hidden', !isHost);
  el('waitingHint').textContent = isHost
    ? `Share code ${room.code} or ${lanPrimaryUrl}/?room=${room.code} with friends on Wi-Fi.`
    : 'Waiting for the room host to start the match…';
  document.querySelectorAll('[data-room-mode]').forEach((b) => {
    b.classList.toggle('active', b.dataset.roomMode === room.mode);
    b.disabled = !isHost;
  });

  const perTeam = room.mode === '2v2' ? 2 : 1;
  for (const team of ['blue', 'red']) {
    const container = el(team === 'blue' ? 'blueRoster' : 'redRoster');
    container.innerHTML = '';
    const members = room.players.filter((p) => p.team === team && !p.isBot);
    for (let i = 0; i < perTeam; i++) {
      const m = members[i];
      const card = document.createElement('div');
      if (m) {
        const ch = getCharacter(m.characterId);
        card.className = 'slot-card';
        card.innerHTML = `<div><strong>${m.name} ${m.isHost ? '👑' : ''}</strong><span>${ch.name} · ${ch.power.short}</span></div><div style="font-size:11px;color:#22c55e;font-weight:700">${m.id === selfId ? 'YOU' : 'READY'}</div>`;
      } else {
        card.className = 'slot-card empty';
        card.textContent = room.botFill ? 'Open Slot (AI Bot will fill on start)' : 'Waiting for player…';
      }
      container.appendChild(card);
    }
  }
}

function toggleScoreboard(show) {
  const panel = el('scoreboardPanel');
  if (!show || !currentRoom) { panel.classList.add('hidden'); return; }
  const body = el('scoreboardBody');
  body.innerHTML = currentRoom.players
    .map((p) => `<tr><td>${p.name}${p.isBot ? ' [AI]' : ''}</td><td style="color:${p.team === 'blue' ? '#38bdf8' : '#f43f5e'};font-weight:700">${p.team.toUpperCase()}</td><td>${p.kills || 0}</td><td>${p.deaths || 0}</td><td>${p.damageDealt || 0}</td></tr>`)
    .join('');
  panel.classList.remove('hidden');
}

function spawnDamagePopup({ damage, headshot }) {
  const d = document.createElement('div');
  d.className = `dmg-num ${headshot ? 'hs' : ''}`;
  d.style.left = `${50 + (Math.random() - 0.5) * 6}%`;
  d.textContent = headshot ? `-${damage} CRIT!` : `-${damage}`;
  el('dmgPopups').appendChild(d);
  setTimeout(() => d.remove(), 750);
}

function addKillFeed(text, color = '#f59e0b') {
  const feed = el('killFeed');
  const item = document.createElement('div');
  item.className = 'kill-entry';
  item.style.borderRightColor = color;
  item.textContent = text;
  feed.prepend(item);
  while (feed.children.length > 5) feed.lastChild.remove();
  setTimeout(() => item.remove(), 5500);
}

function showDialogueToast(speaker, line) {
  el('toastSpeaker').textContent = speaker;
  el('toastLine').textContent = `“${line}”`;
  el('dialogueToast').classList.remove('hidden');
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => el('dialogueToast').classList.add('hidden'), 3800);
}

function appendChat(sender, text, team) {
  const log = el('roomChatLog');
  const div = document.createElement('div');
  const col = team === 'blue' ? '#38bdf8' : team === 'red' ? '#f43f5e' : '#fbbf24';
  div.innerHTML = `<b style="color:${col}">${sender}:</b> ${text.replace(/</g, '&lt;')}`;
  log.appendChild(div);
  log.scrollTop = log.scrollHeight;
}

function handleServerMessage(msg) {
  switch (msg.type) {
    case 'welcome': selfId = msg.id; renderPublicRooms(msg.rooms || []); break;
    case 'rooms': renderPublicRooms(msg.rooms || []); break;
    case 'error': showError(msg.message || 'Action failed.'); break;
    case 'joined':
      selfId = msg.selfId; isSpectator = msg.role === 'spectator'; currentRoom = msg.room;
      el('roomChatLog').innerHTML = '';
      if (['countdown', 'playing', 'roundOver', 'matchOver'].includes(currentRoom.phase)) switchScreen('hud');
      else { switchScreen('room'); renderRoomLobby(currentRoom); }
      engine.syncRoom(currentRoom, selfId, isSpectator);
      break;
    case 'left':
      currentRoom = null; isSpectator = false;
      engine.enterLobbyMode(); switchScreen('lobby'); refreshRooms(); break;
    case 'roomState':
      currentRoom = msg.room;
      if (currentRoom.phase === 'lobby') { switchScreen('room'); renderRoomLobby(currentRoom); }
      engine.syncRoom(currentRoom, selfId, isSpectator);
      break;
    case 'roundStart':
      currentRoom = msg.room; lastCountdownInt = -1;
      switchScreen('hud'); engine.syncRoom(currentRoom, selfId, isSpectator); updateTopScore(currentRoom);
      el('bannerActions').classList.add('hidden');
      el('bannerTitle').textContent = '3';
      el('bannerSub').textContent = `ROUND ${currentRoom.round} — GET READY`;
      el('centerBanner').classList.remove('hidden');
      break;
    case 'phaseChange':
      if (currentRoom) { currentRoom.phase = msg.phase; currentRoom.zone = msg.zone; }
      if (msg.phase === 'playing') {
        sound.playCountdown(true);
        el('bannerTitle').textContent = 'FIGHT!';
        el('bannerSub').textContent = 'BIG BOSS TASK STARTED';
        el('centerBanner').classList.remove('hidden');
        setTimeout(() => el('centerBanner').classList.add('hidden'), 950);
      }
      break;
    case 'roundOver':
      currentRoom = msg.room; updateTopScore(currentRoom);
      el('bannerActions').classList.add('hidden');
      el('bannerTitle').textContent = msg.winner === 'draw' ? 'DRAW!' : `${msg.winner.toUpperCase()} WINS!`;
      el('bannerSub').textContent = `ROUND ${msg.round} COMPLETE`;
      el('centerBanner').classList.remove('hidden');
      break;
    case 'matchOver':
      currentRoom = msg.room; updateTopScore(currentRoom);
      engine.celebrateVictory(msg.winner);
      document.exitPointerLock?.();
      el('bannerTitle').textContent = `${msg.winner.toUpperCase()} VICTORY!`;
      el('bannerSub').textContent = `FINAL SCORE ${msg.scores.blue} - ${msg.scores.red}`;
      el('rematchBtn').classList.toggle('hidden', currentRoom.hostId !== selfId);
      el('bannerActions').classList.remove('hidden');
      el('centerBanner').classList.remove('hidden');
      break;
    case 'pState': engine.onRemotePlayerState(msg); break;
    case 'botStates': engine.onRemoteBotStates(msg.bots); break;
    case 'weaponSwitch': engine.onRemoteWeaponSwitch(msg); break;
    case 'grenade': engine.onRemoteGrenade(msg); break;
    case 'fire': engine.onRemoteFire(msg); break;
    case 'power': engine.onRemotePower(msg); break;
    case 'dialogue': engine.onRemoteDialogue(msg); showDialogueToast(msg.actorName, msg.line); break;
    case 'emote': engine.onRemoteEmote(msg); break;
    case 'damaged': engine.onDamaged(msg); break;
    case 'ko':
      addKillFeed(`${msg.attackerName} ➜ ${msg.targetName} ${msg.headshot ? '🎯 HS' : `(${msg.hitKind.toUpperCase()})`}`,
        msg.attackerTeam === 'blue' ? '#38bdf8' : msg.attackerTeam === 'red' ? '#f43f5e' : '#f59e0b');
      break;
    case 'pickupTaken': engine.onPickupTaken(msg); break;
    case 'pickupsRespawn':
      if (currentRoom) {
        for (const u of msg.pickups) { const pk = currentRoom.pickups.find((p) => p.id === u.id); if (pk) pk.active = true; }
        engine.world.syncPickups(currentRoom.pickups);
      }
      break;
    case 'zoneUpdate':
      if (currentRoom) {
        currentRoom.zone = msg.zone;
        el('hudZoneTimer').textContent = msg.zone.shrinking ? `SHRINKING · ${msg.zone.dps.toFixed(0)} DPS` : `ZONE ${Math.ceil(msg.zone.timer)}s`;
      }
      break;
    case 'chat': appendChat(msg.senderName, msg.text, msg.team); break;
    case 'system': appendChat('HOUSE', msg.text, 'system'); addKillFeed(msg.text, '#f59e0b'); break;
  }
}

function updateTopScore(room) {
  el('hudBlueScore').textContent = room.scores.blue;
  el('hudRedScore').textContent = room.scores.red;
  el('hudRound').textContent = `R${room.round}`;
}

function updateHud(h) {
  el('hudHpFill').style.width = `${Math.max(0, Math.min(100, h.hp))}%`;
  el('hudHpText').textContent = `${Math.round(h.hp)}`;
  el('hudShieldFill').style.width = `${Math.max(0, Math.min(100, h.shield))}%`;
  el('hudShieldText').textContent = `${Math.round(h.shield)}`;
  const dirs = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
  el('compassTrack').textContent = `${dirs[Math.round(h.headingDeg / 45) % 8]} ${Math.round(h.headingDeg)}°`;

  el('hudAmmo').textContent = h.ammo;
  el('hudMag').textContent = `/${h.magSize}`;
  el('hudGrenades').textContent = h.grenades;
  document.querySelectorAll('.weapon-slot').forEach((b) => b.classList.toggle('active', b.dataset.weapon === h.weaponId));

  el('reloadBarWrap').classList.toggle('hidden', !h.reloading);
  if (h.reloading) el('reloadBarFill').style.width = `${Math.round(h.reloadFrac * 100)}%`;

  el('scopeOverlay').classList.toggle('hidden', !h.scoped);
  el('crosshair').classList.toggle('hidden', !!h.scoped);

  const cdBadge = el('hudPowerCd');
  if (h.powerCd > 0.05) { cdBadge.classList.remove('hidden'); cdBadge.textContent = h.powerCd.toFixed(1); }
  else if (h.empLocked) { cdBadge.classList.remove('hidden'); cdBadge.textContent = 'EMP'; }
  else cdBadge.classList.add('hidden');

  const hm = el('hitmarker');
  hm.classList.toggle('hidden', !h.hitmarker);
  hm.classList.toggle('hs', !!h.headshot);
  el('damageVignette').classList.toggle('hidden', h.damageFlash <= 0.02);
  el('zoneVignette').classList.toggle('hidden', !h.inZoneDanger);

  if (currentRoom && currentRoom.phase === 'countdown') {
    currentRoom.phaseTimer = Math.max(0, currentRoom.phaseTimer - 0.016);
    const n = Math.ceil(currentRoom.phaseTimer);
    if (n >= 1 && n <= 3 && n !== lastCountdownInt) {
      lastCountdownInt = n;
      el('bannerTitle').textContent = String(n);
      sound.playCountdown(false);
    }
  }
}

// --- Bind Events ---
document.querySelectorAll('[data-mode]').forEach((b) => {
  b.addEventListener('click', () => {
    selectedMode = b.dataset.mode;
    document.querySelectorAll('[data-mode]').forEach((x) => x.classList.toggle('active', x === b));
  });
});
document.querySelectorAll('[data-room-mode]').forEach((b) => b.addEventListener('click', () => sendWs({ type: 'setMode', mode: b.dataset.roomMode })));
document.querySelectorAll('.weapon-slot').forEach((b) => b.addEventListener('click', () => engine.switchWeapon(b.dataset.weapon)));

el('quickPlayBtn').addEventListener('click', () => {
  sound.unlock();
  if (!connected) return showError('Connecting to game server…');
  sendWs({ type: 'quickPlay', name: getName(), characterId: selectedCharId, mode: selectedMode, autoStart: true });
});
el('createRoomBtn').addEventListener('click', () => {
  sound.unlock();
  if (!connected) return showError('Connecting to game server…');
  sendWs({ type: 'createRoom', name: getName(), characterId: selectedCharId, mode: selectedMode, isPublic: true, botFill: true });
});
el('joinRoomBtn').addEventListener('click', () => {
  sound.unlock();
  const code = roomCodeInput.value.trim().toUpperCase();
  if (!code) return showError('Enter a 4-character room code.');
  sendWs({ type: 'joinRoom', code, name: getName(), characterId: selectedCharId });
});

el('copyLanBtn').addEventListener('click', async () => {
  try { await navigator.clipboard.writeText(lanPrimaryUrl); el('copyLanBtn').textContent = 'COPIED'; setTimeout(() => (el('copyLanBtn').textContent = 'COPY'), 1400); } catch {}
});
el('copyRoomLinkBtn').addEventListener('click', async () => {
  if (!currentRoom) return;
  try { await navigator.clipboard.writeText(`${lanPrimaryUrl}/?room=${currentRoom.code}`); el('copyRoomLinkBtn').textContent = 'COPIED!'; setTimeout(() => (el('copyRoomLinkBtn').textContent = 'COPY LINK'), 1400); } catch {}
});
el('previewEmoteBtn').addEventListener('click', () => engine.triggerShowcaseEmote());

const toggleMute = () => {
  sound.unlock(); sound.setMuted(!sound.muted);
  const icon = sound.muted ? '🔇' : '🔊';
  el('lobbyMuteBtn').textContent = icon; el('hudMuteBtn').textContent = icon;
};
el('lobbyMuteBtn').addEventListener('click', toggleMute);
el('hudMuteBtn').addEventListener('click', toggleMute);

// Settings modal & Direct APK-to-APK Host IP connector
const openSettings = () => el('settingsModal').classList.remove('hidden');
el('openSettingsBtn').addEventListener('click', openSettings);
el('hudSettingsBtn').addEventListener('click', openSettings);
el('closeSettingsBtn').addEventListener('click', () => el('settingsModal').classList.add('hidden'));
document.querySelectorAll('[data-quality]').forEach((b) => {
  b.addEventListener('click', () => {
    document.querySelectorAll('[data-quality]').forEach((x) => x.classList.toggle('active', x === b));
    engine.setQuality(b.dataset.quality);
  });
});
el('sensSlider').addEventListener('input', (e) => {
  el('sensVal').textContent = `${Number(e.target.value).toFixed(1)}x`;
  engine.setSensitivity(e.target.value);
});
el('voiceToggle').addEventListener('change', (e) => { sound.voiceEnabled = e.target.checked; });
el('connectHostBtn').addEventListener('click', () => {
  let raw = el('hostIpInput').value.trim();
  if (!raw) return;
  if (!/^https?:\/\//i.test(raw)) raw = `http://${raw}`;
  if (!/:\d+$/.test(raw)) raw += ':3000';
  customHostBase = raw;
  try { localStorage.setItem('bb3d_host', raw); } catch {}
  el('settingsModal').classList.add('hidden');
  fetchLanInfo(); refreshRooms(); connectWs();
});
el('resetHostBtn').addEventListener('click', () => {
  customHostBase = null;
  el('hostIpInput').value = '';
  try { localStorage.removeItem('bb3d_host'); } catch {}
  el('settingsModal').classList.add('hidden');
  fetchLanInfo(); refreshRooms(); connectWs();
});

el('joinBlueBtn').addEventListener('click', () => sendWs({ type: 'switchTeam', team: 'blue' }));
el('joinRedBtn').addEventListener('click', () => sendWs({ type: 'switchTeam', team: 'red' }));
el('botFillToggle').addEventListener('change', (e) => sendWs({ type: 'toggleBotFill', botFill: e.target.checked }));
el('startMatchBtn').addEventListener('click', () => { sound.unlock(); sendWs({ type: 'startMatch' }); });
el('rematchBtn').addEventListener('click', () => sendWs({ type: 'rematch' }));
el('leaveRoomBtn').addEventListener('click', () => sendWs({ type: 'leaveRoom' }));
el('hudLeaveBtn').addEventListener('click', () => { document.exitPointerLock?.(); sendWs({ type: 'leaveRoom' }); });
el('bannerLeaveBtn').addEventListener('click', () => sendWs({ type: 'leaveRoom' }));
el('roomChatForm').addEventListener('submit', (e) => {
  e.preventDefault();
  const txt = el('roomChatInput').value.trim();
  if (!txt) return;
  sendWs({ type: 'chat', text: txt });
  el('roomChatInput').value = '';
});

el('btnGrenade').addEventListener('click', () => engine.throwGrenade());
el('btnActionFire').addEventListener('click', () => engine.tryFire());
el('btnActionPower').addEventListener('click', () => engine.usePower());
el('btnActionDialogue').addEventListener('click', () => engine.useDialogue());
el('btnActionEmote').addEventListener('click', () => engine.useEmote());

// Mobile Touch Controls
let joyId = null, joyOrigin = { x: 0, y: 0 };
el('touchJoyZone').addEventListener('touchstart', (e) => { sound.unlock(); const t = e.changedTouches[0]; joyId = t.identifier; joyOrigin = { x: t.clientX, y: t.clientY }; });
el('touchJoyZone').addEventListener('touchmove', (e) => {
  for (const t of e.changedTouches) {
    if (t.identifier !== joyId) continue;
    const dx = Math.max(-42, Math.min(42, t.clientX - joyOrigin.x));
    const dy = Math.max(-42, Math.min(42, t.clientY - joyOrigin.y));
    engine.touchMove = { x: dx / 42, y: dy / 42 };
    el('touchJoyKnob').style.transform = `translate(${dx}px, ${dy}px)`;
  }
});
el('touchJoyZone').addEventListener('touchend', () => { joyId = null; engine.touchMove = { x: 0, y: 0 }; el('touchJoyKnob').style.transform = 'translate(0, 0)'; });

let lookId = null, lastLook = { x: 0, y: 0 };
el('touchLookZone').addEventListener('touchstart', (e) => { const t = e.changedTouches[0]; lookId = t.identifier; lastLook = { x: t.clientX, y: t.clientY }; });
el('touchLookZone').addEventListener('touchmove', (e) => {
  for (const t of e.changedTouches) {
    if (t.identifier !== lookId) continue;
    engine.yaw -= (t.clientX - lastLook.x) * 0.0055 * engine.sensitivity;
    engine.pitch = Math.max(-0.55, Math.min(0.48, engine.pitch - (t.clientY - lastLook.y) * 0.0045 * engine.sensitivity));
    lastLook = { x: t.clientX, y: t.clientY };
  }
});
el('touchLookZone').addEventListener('touchend', () => { lookId = null; });

el('touchFireBtn').addEventListener('touchstart', (e) => { e.preventDefault(); sound.unlock(); engine.touchFire = true; engine.tryFire(); });
el('touchFireBtn').addEventListener('touchend', () => { engine.touchFire = false; });
el('touchScopeBtn').addEventListener('touchstart', (e) => { e.preventDefault(); engine.toggleAds(); });
el('touchGrenadeBtn').addEventListener('touchstart', (e) => { e.preventDefault(); engine.throwGrenade(); });
el('touchPowerBtn').addEventListener('touchstart', (e) => { e.preventDefault(); engine.usePower(); });
el('touchEmoteBtn').addEventListener('touchstart', (e) => { e.preventDefault(); engine.useEmote(); });
el('touchDialogueBtn').addEventListener('touchstart', (e) => { e.preventDefault(); engine.useDialogue(); });

renderCharacters();
engine.setShowcaseCharacter(selectedCharId);
fetchLanInfo();
refreshRooms();
connectWs();
setInterval(() => { if (!currentRoom) refreshRooms(); }, 4000);

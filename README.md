# Bigg Boss: Task Clash (v2.0.0) & Big Boss 3D

This repository now includes:
1. **Big Boss 3D** (`big_boss_3d/`) — A **PUBG-style 3D open-world compound** tactical game playable in **1v1** or **2v2** over the **same Wi-Fi network (LAN)** or via **4-character Room Codes**, featuring 6 iconic Bigg Boss legends, unique powers, famous dialogues (with voice/bubbles), animated 3D emotes, shrinking Eviction Zone, loot drops, live radar minimap, and smart AI bot-fill.
2. **Bigg Boss: Task Clash (Flutter + Flame 2D)** — The original native Android ring-out arcade game (`lib/`, `android/`, `releases/`).

## Download & Run Big Boss 3D v2.0 ULTRA (Android APK + Same Wi-Fi / Room Code Multiplayer)

- **Latest Android APK (`v2.0.0`, `258 KB`, offline PBR 3D + built-in Wi-Fi LAN & Room-Code server):**
  [BigBoss-3D-v2.0.0.apk](https://github.com/SarthakGawande25/BigBoss-Task-Clash/raw/main/releases/BigBoss-3D-v2.0.0.apk)
- **Previous (`v1.0.0`):**
  [BigBoss-3D-v1.0.0.apk](https://github.com/SarthakGawande25/BigBoss-Task-Clash/raw/main/releases/BigBoss-3D-v1.0.0.apk)
- **What's New in v2.0 ULTRA:**
  - Procedural **512×512 PBR textures** (albedo + bump maps) & **PMREM sky reflections** on metals/glass/shades
  - Custom GLSL **drifting clouds sky dome**, **waving watchtower flag**, **1,200 swaying 3D grass blades**, golden dust motes, festoon string lights, and energy-grid **Blue Eviction Zone**
  - **Sculpted 3D characters** (capsule limbs, Level-3 backpack & armor vest, distinct hairstyles, beards, accessories, yellow shoes on MC Stan!)
  - **8 Real-Life Bigg Boss Legends:** Sidharth Shukla, Shehnaaz Gill, Asim Riaz, Hina Khan, Munawar Faruqui, Elvish Yadav, **MC Stan** (`Bass Drop 808`), and **Abdu Rozik** (`Turbo Burgir Boost`)
  - **3 Switchable Tactical Weapons (`1/2/3`):** `M416-BB` AR · `AWM-BB` Sniper (**2.8× mil-dot ADS Scope**) · `S12K-BB` Shotgun, plus magazine reloads (`R`), **headshot crits**, floating damage popups, **frag grenades (`G`)**, **TAB scoreboard**, **Graphics Quality (`LOW/HIGH/ULTRA`)**, and **Settings → Direct APK-to-APK Host IP connector**!

- **Run on PC / Laptop (zero `npm install` needed, Three.js bundled offline):**

```bash
cd big_boss_3d
node server.js
```

Open `http://localhost:3000` on the host machine, or open the printed **Same Wi-Fi URL** (e.g., `http://192.168.1.x:3000`) on any phone, tablet, or laptop connected to the same Wi-Fi.

- **Lobby:** Choose `1v1 DUEL` or `2v2 SQUAD`, pick your fighter, click **CREATE ROOM CODE** (or **PLAY NOW** for instant match with AI bots). Two APK users can also link directly via **⚙ Settings → Connect to Friend's Wi-Fi Host IP**.
- **Desktop Controls:** `WASD` Move · `Shift` Sprint · `Space` Jump · `C` Crouch · `1/2/3` Weapons · `LMB` Fire · `RMB` ADS / Sniper Scope · `R` Reload · `G` Grenade · `Q` Power · `E` Famous Dialogue · `F` Emote · `TAB` Scoreboard.
- **Mobile Controls:** Automatic virtual joystick, look pad, and `FIRE` / `PWR` / `QUOTE` / `EMOTE` buttons on touch devices.

---

## Original Flutter 2D App — Download APK

- **Latest (`v2.0.0`, `49.1 MB`, direct Android download):**
  https://raw.githubusercontent.com/SarthakGawande25/BigBoss-Task-Clash/main/releases/BiggBoss-Task-Clash-v2.0.0.apk
- **Previous (`v1.0.0`):**
  https://raw.githubusercontent.com/SarthakGawande25/BigBoss-Task-Clash/main/releases/BiggBoss-Task-Clash-v1.0.0.apk

*(Includes `arm64-v8a`, `armeabi-v7a`, and `x86_64` ABIs. Signed with debug keystore for direct sideloading.)*

## What's New in v2.0.0

### 8 All-Star Playable Characters (Unique Active Powers)
Each character has custom procedural Canvas vector art, stats, and a distinct signature ability:

| Character | Power | Effect |
| --- | --- | --- |
| **ScoutOP** (`SCT`) | **CLUTCH EMP** | Electric shockwave that stuns/slows hit rivals |
| **MC Stan** (`STN`) | **BASS DROP** | Huge double sub-bass wave for massive ring-out KOs |
| **Yung Dsa** (`DSA`) | **CIPHER RUSH** | Blazing fire dash with brief knockback armor |
| **Qazi** (`QAZ`) | **MAGNET CHARM** | Swirling vortex that pulls rivals in, then flings them outward |
| **Munawar** (`MNW`) | **ROAST WAVE** | Piercing forward sonic cone that slows targets |
| **Elvish** (`ELV`) | **SYSTUMM SLAM** | Heavy tremor slam + brief knockback immunity shield |
| **Hina** (`HIN`) | **STAR SPIN** | Whirling aura that deflects dashes and throws rivals sideways |
| **Abdu** (`ABD`) | **TURBO BOUNCE** | Hyper-speed ricochet surge with fastest cooldowns |

### Connect & Interact With Other Players
- **Wi-Fi / Hotspot LAN Multiplayer (`WI-FI PLAY`):** Connect two Android phones on the same Wi-Fi network or one phone's hotspot. Host a room (auto-broadcasts via UDP discovery) or join by tapping a nearby room / entering the host IP. Real-time host-authoritative sync over TCP!
- **Live Emote Speech Bubbles (`EMOTE`):** Tap the bottom-center `EMOTE` button mid-match to pop animated speech bubbles (`⚡ SYSTUMM!`, `🔥 BAWAAL!`, `😎 CHILL!`, `👋 BYE BYE!`, `👑 GG!`) above your fighter — synced live to your opponent over Wi-Fi!
- **Local 2-Player Split Controls (`2P SPLIT`):** Play head-to-head on one phone or tablet (P1 Blue on left edge, P2 Red on right edge).

## Other Fixes
- Fixed a root `Stack` layout bug where `GameWidget` and `HudOverlay` could collapse under `Scaffold.body`'s loose constraints on some screen sizes (`StackFit.expand`).

## Keyboard Fallback (Emulator / Desktop)

- **Player 1:** `WASD` to move, `Space` to Shove/Dash, `E` for Special Power
- **Player 2 (2P Split):** Arrow keys to move, `Enter` to Shove/Dash, `Right Shift` for Special Power

## Build from Source

```bash
flutter pub get
flutter test
flutter build apk --release
```

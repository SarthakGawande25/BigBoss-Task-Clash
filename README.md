# Bigg Boss: Task Clash (v2.0.0)

A native Android ring-out arcade game built with **Flutter** and the **Flame 2D** game engine, configured strictly for **landscape orientation** and **full-screen immersive mode**.

## Download APK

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

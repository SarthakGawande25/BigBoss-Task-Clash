# Bigg Boss: Task Clash (v3.0.0) & Big Boss 3D

This repository includes:
1. **Bigg Boss: Task Clash (Flutter + Flame, v3.0.0)** — Native Android 2.5D ring-out arcade game (`lib/`, `android/`, `assets/`, `releases/BiggBoss-Task-Clash-v3.0.0.apk`).
2. **Big Boss 3D** (`big_boss_3d/`) — A **PUBG-style 3D open-world compound** tactical game playable in **1v1** or **2v2** over the **same Wi-Fi network (LAN)** or via **4-character Room Codes**, featuring 8 iconic Bigg Boss legends, unique powers, famous dialogues, animated 3D emotes, shrinking Eviction Zone, loot drops, live radar minimap, and smart AI bot-fill.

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

- **Latest (`v3.0.0`, `51.6 MB`, direct Android download):**
  https://raw.githubusercontent.com/SarthakGawande25/BigBoss-Task-Clash/main/releases/BiggBoss-Task-Clash-v3.0.0.apk
- **Previous (`v2.0.0`):**
  https://raw.githubusercontent.com/SarthakGawande25/BigBoss-Task-Clash/main/releases/BiggBoss-Task-Clash-v2.0.0.apk
- **Previous (`v1.0.0`):**
  https://raw.githubusercontent.com/SarthakGawande25/BigBoss-Task-Clash/main/releases/BiggBoss-Task-Clash-v1.0.0.apk

*(Includes `arm64-v8a`, `armeabi-v7a`, and `x86_64` ABIs. Same signing key — upgrades directly over v1/v2.)*

## What's New in v3.0.0

- **Cinematic 2.5D Luxury Stage:** Photorealistic 3D-rendered **Garden Area courtyard** & **Grand Finale studio** backdrops, an extruded 2.5D stone-and-LED circular arena pedestal, dynamic volumetric spotlights, rippling pool caustics, Y-sorted upright figurines, squash-and-stretch/jump-lift/falling-drop animations, and tilted perspective shockwaves.
- **16 Unique Active Powers (2 per Character + Passive):** Every contestant has **`SHOVE`**, **`PWR`**, and a golden **`ULT`** button, plus triple floor cooldown arcs!
- **Real Arcade SFX & Character Voices:** Native zero-plugin Android `SoundPool` playing 10 bundled WAV SFX (`shove`, `hit`, `power_bass`, `power_emp`, `power_magnet`, `countdown`, `task_on`, `ko_evict`, `victory`, `tap`) + Android `TextToSpeech` (Indian English `en_IN` with fallback) with distinct per-character pitch & rate speaking researched Bigg Boss catchphrases! Separate `SFX` and `VOICE` mute toggles on Home & HUD.
- **1v1 & 2v2 AI Difficulty Levels:** **`EASY`**, **`PRO`**, and **`LEGEND`** (edge-trapping, dash-dodges, aggressive recoveries, combo ults).
- **Interactive Player Manual (`MANUAL`):** Accessible from Home and Pause — covers Rules, Touch & Keyboard Controls, Difficulty Levels, Status Effects, and all 8 Fighters' powers & dialogues.
- **Wi-Fi / Hotspot LAN Multiplayer (`WI-FI`) & Live Emotes (`EMOTE`):** Real-time 2-phone local play + live animated speech bubbles synced across devices.

## All-Star Roster (BB20 & Classic Legends)

| Character | Season | Power 1 (`PWR`) | Ultimate (`ULT`) | Iconic Line |
| --- | --- | --- | --- | --- |
| **ScoutOP** (`SCT`) | BB20 Finalist | `CLUTCH EMP` | `SNIPER SNAP` | *"Scout Army, ready? Zone ban raha hai!"* |
| **Yung Dsa** (`DSA`) | BB20 Winner | `CIPHER RUSH` | `PUNE STORM` | *"Aare, ja ghar pe!"* |
| **Qazi** (`QAZ`) | BB20 Runner-Up | `MAGNET CHARM` | `TROPHY FLARE` | *"I am the trophy!"* |
| **MC Stan** (`STN`) | BB16 Winner | `BASS DROP` | `DRIP NOVA` | *"P-Town baby! 80 hazaar ke joote!"* |
| **Elvish** (`ELV`) | OTT2 Winner | `SYSTUMM SLAM` | `IRON BHAI` | *"Systumm hila dunga bhai!"* |
| **Munawar** (`MNW`) | BB17 Winner | `ROAST WAVE` | `SHAYARI FREEZE` | *"Arz kiya hai! Dongri ka game!"* |
| **Hina** (`HIN`) | BB11 Icon | `STAR SPIN` | `DIVA FLASH` | *"Talk to the walls! Showstopper!"* |
| **Abdu** (`ABD`) | BB16 Star | `TURBO BOUNCE` | `ROCKET BARRAGE` | *"You very chalak bro!"* |

## Keyboard Fallback (Emulator / Desktop)

- **Player 1:** `WASD` move, `Space` Shove, `E` Power 1, `Q` Ultimate
- **Player 2 (2P Split):** Arrows move, `Enter` Shove, `Right Shift` Power 1, `/` Ultimate

## Notes on Assets & Audio

- Backdrops are original 3D-rendered architectural studio visuals (no copyrighted show logos or celebrity photos scraped from fan sites).
- Character avatars are custom stylized procedural vector illustrations.
- Character dialogues use Android's built-in TTS with distinct pitch/rate profiles (no cloned/scraped celebrity voice recordings).
- Gameplay uses a GPU-accelerated 2.5D perspective engine on Flutter + Flame (rather than a full PBR 3D engine like Unity/Unreal/Godot).

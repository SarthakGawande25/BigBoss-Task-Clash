# Bigg Boss: Task Clash

A native Android ring-out arcade game built with **Flutter** and the **Flame 2D** game engine, configured strictly for **landscape orientation** and **full-screen immersive mode**.

## Download APK

Grab the installable Android APK (`arm64-v8a`, `armeabi-v7a`, `x86_64`, `44.0 MB`) directly here:
[BiggBoss-Task-Clash-v1.0.0.apk](https://github.com/SarthakGawande25/BigBoss-Task-Clash/raw/main/releases/BiggBoss-Task-Clash-v1.0.0.apk)

Or build it yourself from source below.

## Features

- **Bold Reality-TV Home Screen:** Animated studio spotlights, stylized eye emblem, mode selector (`1v1` / `2v2`), control selector (`1P vs AI` / `2P SPLIT`), team selector, 6 contestant archetypes with custom vector badges & stats, and a pulsing **START TASK** button.
- **Garden Area Stage:** Centered circular lawn arena with concentric mowed stripes, marquee bulbs, studio spotlights, and a glowing hazard ring that intensifies as fighters approach the edge. First team to **3 KOs** wins.
- **Mobile-First Multi-Touch Controls:**
  - **Left thumb:** Smooth floating `JoystickComponent` for 360° movement.
  - **Right thumb:** Tactile circular **SHOVE / DASH** and **MIC DROP** (radial shockwave) buttons with live radial cooldown rings.
  - **Local 2-Player Split Controls:** Play on one tablet/phone with P1 (Blue) on the left edge and P2 (Red) on the right edge.
- **Physics & Smart AI:** Velocity, friction, mass-aware circle-to-circle elastic collisions with momentum transfer, hitstop, screen shake, dash trails, and tactical AI bots (edge avoidance, flanking, shove aiming, dash dodging, and Mic Drop timing).
- **100% Procedural Visuals:** Crisp Canvas-drawn badges, directional indicators, dual cooldown arcs, spin-out elimination animations, and custom launcher icons with zero external asset dependencies.

## Keyboard Fallback (Emulator / Desktop)

- **Player 1:** `WASD` to move, `Space` to Shove/Dash, `E` for Mic Drop
- **Player 2 (2P Split):** Arrow keys to move, `Enter` to Shove/Dash, `Right Shift` for Mic Drop

## Build from Source

```bash
flutter pub get
flutter test
flutter build apk --release
```

Output APK: `build/app/outputs/flutter-apk/app-release.apk`

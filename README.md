# Shadekin (Godot 4.8-stable · Android)

A sunlit-and-moonlit **3D temple courtyard puzzle-adventure** built with **Godot 4.8-stable**, **GDScript**, and **Jolt Physics 3D** for landscape Android devices.

> *Walk Kira inside a glowing 3D temple courtyard and earn the trust of Umbra — your living shadow climbing across the stone floor and up the carved wall.*

---

## Features

- **Landscape-Only Android Experience**: Locked to `sensor_landscape` with an **animated splash logo screen** (tap to skip) and minimal glassmorphic HUD.
- **3 Handcrafted Courtyard Chambers** (`scripts/courtyard_data.gd`):
  1. **Chamber 01 — The Warm Seam**: Learn floor plate movement and overhead brass lantern projection up the back wall.
  2. **Chamber 02 — The Two Switches**: Drag the teal **Chime Lure** into the shaded alcove to earn Trust and cooperation.
  3. **Chamber 03 — Moonwell Glare**: Time the lantern around the sweeping blue glare cone, stone pillar shield, and collectible **Echo Chime**.
- **Original Theme & Icons**: Warm amber lantern + midnight-blue courtyard app icon (`icon.svg` and `assets/icon_*.png`).
- **100% Copyright-Free Procedural Music & SFX**: Synthesized mathematically at runtime via `AudioStreamGenerator` (`scripts/adaptive_music.gd`) — zero external MP3s or samples.
- **Codemagic CI/CD**: Includes `codemagic.yaml` to automatically build, test, sign, and verify release APKs.

---

## Local Verification & Build

Run headless tests:
```bash
godot --headless --path . -s res://tests/verify_courtyard.gd
```

Built Android App Bundle (Google Play Store):
```
build/shadekin.aab
```

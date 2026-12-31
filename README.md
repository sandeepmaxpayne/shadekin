# Shadow Master: Infinite Castle (Godot 4.8-stable · Android)

A stark monochrome noir **3D third-person Infinite Castle** game built for **Android** using **Godot 4.8-stable**, **GDScript**, and **Jolt Physics 3D**.

> *Move freely through an endless floating castle of dark monoliths and glowing souls. Aim floating Light Orbs to cast solid walkable Shadow Bridges across the void, Dash and Flare past creatures that live in darkness, and climb forever.*

---

## Core Features

- **Third-Person Character & Touch Controls**: Luminous pale-white soul with personal overhead crown orb, smooth `CharacterBody3D` locomotion (Android virtual joystick + `WASD`/Arrows), **Shadow Dash** (`Space` / button), and **Radial Flare Blast** (`F` / button).
- **Dynamic Walkable Shadow Bridges**: Floating Light Orbs rotate each monolith's cast shadow across pitch-black void gaps. Aligned bridges lock with a silver edge glow and chime, becoming solid platforms you can run across.
- **Infinite Procedural Castle (`Room 1 → Room ∞`)**:
  - **EASY (`Rooms 1–3`)**: Wide monochrome halls, gentle bridge alignment, 0–1 slow Darkness Stalker.
  - **MODERATE (`Rooms 4–7`)**: Zigzag islands, multiple gaps, 2 patrolling/chasing Stalkers.
  - **HARD (`Rooms 8–12`)**: Narrower bridges, longer gaps, faster Stalker packs.
  - **ABYSSAL (`Rooms 13+`)**: Endless high-speed procedural gauntlets.
- **Darkness Creatures**: Hunched ink-black silhouettes with glowing eyes that patrol unlit corridors, chase you in the dark, freeze/recoil when lit by a Light Orb, and shatter on Flare.
- **Unlockable Shadow Skins & Persistence**: Collect **Soul Shards** to unlock *Pale Soul*, *Lantern Ember*, *Moon Wraith*, and *Eclipse Knight*. Saves Best Floor, Souls, and Skins to `user://shadow_master_save.json`.
- **100% Copyright-Free Procedural Audio**: Live synthesis via Godot's `AudioStreamGenerator` (`scripts/adaptive_music.gd`) — zero external copyrighted MP3s.

---

## Project Structure

```
/home/antigravity/shadow_soul/
├── project.godot                       # Godot 4.8-stable, Mobile Vulkan, Jolt 3D
├── export_presets.cfg                  # Android 64-bit APK preset (API 36 target)
├── assets/                             # Launcher icons (192px & adaptive 432px)
├── scenes/main.tscn                    # Entry scene
├── shaders/
│   ├── noir_stone.gdshader             # Floating charcoal slabs & monolith cubes
│   ├── shadow_bridge.gdshader          # Walkable shadow bridge with lock edge glow
│   └── soul_glow.gdshader              # Luminous soul aura & Light Orb glow
├── scripts/
│   ├── game_state.gd                   # Save state, Best Floor, Souls, Skins
│   ├── adaptive_music.gd               # Original procedural audio & SFX
│   ├── shadow_player.gd                # Third-person controller, Dash, Flare
│   ├── darkness_stalker.gd             # Creature patrol/chase/light-stun AI
│   ├── infinite_castle_gen.gd          # Procedural Rooms 1..∞ generator
│   ├── castle_camera.gd                # Angled 3rd-person follow cam + shake
│   ├── noir_hud.gd                     # Virtual joystick, Light slider, Skins UI
│   └── main.gd                         # Room orchestration & game loop
└── tests/verify_infinite_castle.gd     # Headless Godot 4.8 test suite
```

---

## Verification & APK Build

Run the automated test suite:
```bash
godot --headless --path . -s res://tests/verify_infinite_castle.gd
```

Built Android APK output:
```
build/shadow_master_infinite_castle.apk
```

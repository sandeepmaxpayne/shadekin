# Shadekin

**Shadekin** is a 100% offline 3D temple courtyard puzzle-adventure built with **Godot 4.8-stable** and **GDScript** for **Android (landscape-only)**.

- **Package Name:** `com.shadekin.game`
- **Version:** `1.2.0` (`versionCode: 3`)
- **Privacy Policy:** https://sandeepmaxpayne.github.io/shadekin/privacy-policy.html
- **Preview Video:** [docs/gameplay.mp4](docs/gameplay.mp4)

## Features
- **50 Levels across 8 Worlds** (*Sun-Cinder Courtyard*, *Moonwell Galleries*, *Prismatic Sanctum*, *Hollow Eclipse*, *Dawn Observatory*, *Sovereign Spire*, *The Converging Triad*, and *Apex Gauntlets*).
- **Home Screen:** Launch straight into **Story Mode**. Once **Level 50** (*Final Equilibrium*) is completed, **Daily Challenge** unlocks right beside Story Mode with date-seeded trials, modifiers, streaks, and Ember Shards.
- **Multi-Storey Shifting Sanctum:** Floating connected blocks (`RAIL_SLIDE`, `DRIFT_VERTICAL`, `FLIP_90`, `CONVERGE_*`) suspended above a parallax pagoda abyss.
- **Smooth Block Transitions & Camera Focus:** Clearing a block lights up stairs, brass pulley lifts, and outer inverted stairs (`OUTER_INVERTED_STAIR` with camera flip/roll), gliding the camera straight to your active block.
- **Original Procedural Audio & Assets:** Copyright-free real-time ambient synth music, SFX, 3D visuals, and amber lantern icons — zero ads, zero accounts, zero data collection.

## Local Verification
```bash
godot --headless --path . -s res://tests/verify_courtyard.gd
```

## CI/CD
Push to `main` builds a release-signed Android App Bundle (`.aab`) on Codemagic (`mac_mini_m2`) using the global `shadekin` keystore reference (`codemagic.yaml`).

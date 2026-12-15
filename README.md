# Cozy Farm Android

A top-down 2D cozy farming life-sim for Android inspired by *Stardew Valley* and *Harvest Moon*, built with **Godot 4.3 (`GL Compatibility`)** and GDScript.

## Tech Specs

| Spec | Value |
| --- | --- |
| Engine | Godot 4.3 (`GL Compatibility`, Nearest pixel filtering) |
| Language | GDScript |
| Automated Tests | GUT (`57/57` tests passing across 8 suites, 541 assertions) |
| Target ABI | `arm64-v8a` |
| Android SDK | `minSdk 21` / `targetSdk 34` |
| Package ID | `com.cozyfarm.android` |
| Version | `1.0.0` (`versionCode 6`) |

---

## Features (`v1.0.0`)

### Visuals & Atmosphere
- 16×16 CC0 pixel-art `TileMapLayer` (`GroundLayer`, `PathLayer`, `SoilLayer`) with `y_sort_enabled`.
- 4-directional `AnimatedSprite2D` for the Player and NPCs (`Aria`, `Bima`) with contact shadows.
- 2.2× crisp pixel camera with `CanvasModulate` day/night cycle and dynamic night lights.
- Textured weather particles (rain & snow) and a 9-slice wood/parchment `CozyTheme`.

### Android Controls & Audio
- Floating virtual joystick + Tap-to-Walk + Tap-Tile-to-Interact + toggleable Smart Auto-Tool.
- Zero HUD touch-through, `SafeAreaHelper` (notch & gesture bar support), layered Android Back navigation, and automatic pause/autosave on app backgrounding.
- High-refresh-rate (`90Hz`/`120Hz`) `delta` clamping for consistent movement and simulation speed.
- Finite watering can (`20`/`30`/`40` capacity) with `PondSpot` refill.
- Crossfading day/night/rain BGM, 13 tactile SFX effects, and persistent volume/mute settings.

### Farming & Depth
- Rainy morning auto-watering for tilled/planted crops and non-blocking crop inspect tooltips.
- Shop season labels and season-end planting warnings.
- Daily 0-stamina wild foraging (anti soft-lock economy).
- Daily Bulletin Board Orders and an itemized `SleepRecapPanel` with next-day weather forecast.
- Tool & bag upgrades and an in-game Cozy Almanac.

### Living Farm & Festival
- Mini Coop (`CoopSpot`, up to 4 Chickens & 2 Cows) with 0-stamina petting.
- Sunny outdoor grazing vs rainy indoor `FeedingTrough` Hay feeding; Egg/Milk and Golden (`1.8×`) produce.
- 5 reclaimable farm decorations including GPU-safe `BLEND_MODE_ADD` night lanterns.
- NPC daily gifting (`loved`/`liked`/`neutral`), friendship milestones (`2♥`/`4♥`), and daily NPC routines.
- End-of-Season Mini Festival (Day 28) with Harvest Showcase trophies.

### Release Experience
- Custom adaptive Android launcher icon (`icon_main_192`, `icon_adaptive_fg_432`, `icon_adaptive_bg_432`) and boot splash (`boot_splash.png`).
- `TitleScreen` with 3-slot atomic save system (`.tmp` + `.bak` + atomic rename), legacy save auto-migration, and zero-bleed `reset_all_managers()`.
- Non-intrusive 4-step Day-1 tutorial with a Skip option.

---

## Directory Structure

```text
cozy-farm-android/
├── autoload/       # Singletons (EventBus, GameData, TimeManager, InventoryManager, SaveManager, FriendshipManager, AudioManager)
├── scenes/         # Farm, player, animals, NPCs, objects, mine, minigames, and UI scenes
├── data/           # JSON definitions (crops.json, items.json, npcs.json, recipes.json)
├── assets/         # Generated CC0 pixel-art sprites, UI 9-slice panels, icons, and synthesized WAV audio
└── tests/          # 8 GUT test suites (57 tests)
```

---

## Running Automated Tests (Headless GUT)

Import project resources once if `.godot/` is not yet generated, then run the full GUT suite:

```bash
godot --headless --import
godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

---

## Android Release Build Guide

### Prerequisites
- **Godot 4.3** (`stable`) with Android export templates installed.
- **OpenJDK 21** and Android SDK Build-Tools (`apksigner`, `zipalign`).
- Target architecture: **ARM64 (`arm64-v8a`)**.

### Signing & Exporting via Environment Variables
Do not hardcode keystore paths or credentials in `export_presets.cfg`. Provide them through environment variables at export time:

```bash
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="/path/to/release.keystore"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="your_key_alias"
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="your_keystore_password"

mkdir -p build
godot --headless --export-release "Android APK" build/cozy-farm-android-v1.0.0-release.apk
apksigner verify --verbose --print-certs build/cozy-farm-android-v1.0.0-release.apk
```

---

## Android Installation

1. Download `cozy-farm-android-v1.0.0-release.apk` from the **GitHub Releases** page.
2. Enable **Install unknown apps** for your browser or file manager if prompted.
3. **Important (Upgrading from pre-`v1.0.0` debug builds):** If you previously installed a debug-signed build (`v0.4.0` or earlier), you **must uninstall the old debug APK first** before installing the release-signed `v1.0.0` APK due to Android signature mismatch rules.

---

## Credits

All visual and audio assets in `assets/` are **100% original / procedurally generated in-repository** under **CC0 1.0 Universal (Public Domain Dedication)**. See [assets/CREDITS.md](assets/CREDITS.md) for the full asset breakdown.

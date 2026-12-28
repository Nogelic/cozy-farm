# Cozy Farm Android

A top-down 2D cozy farming life-sim for Android inspired by *Stardew Valley* and *Harvest Moon*, built with **Godot 4.5.2 (`GL Compatibility`)** and GDScript.

## Tech Specs

| Spec | Value |
| --- | --- |
| Engine | Godot 4.5.2-stable (`GL Compatibility`, Nearest pixel filtering) |
| Language | GDScript |
| Automated Tests | GUT `v9.5.0` (`138/138` tests passing across 23 suites, `2,566` asserts, `0` warnings, including `test_data_integrity.gd`, `0` resource/ObjectDB exit leaks, `0 PointLight2D`) |
| Target ABI | `arm64-v8a` |
| Android SDK | `minSdk 24` / `targetSdk 35` |
| Package ID | `com.cozyfarm.android` |
| Version | `1.6.1` (`versionCode 16`) |

---

## Features (`v1.6.1` — AAA UI Polish, Endgame Fixes, Save-Reactive Diorama & Android 15 Gradle Build)

- **Critical UI, Endgame & Logic Fixes:** Fixed `HUD` `TopBarHBox` button layout, upgraded `panel_wood` / `WoodLabel` / `PausePanel` palette to WCAG **AAA** (`7.49–15.41:1`), wrapped `PausePanel` in a safe-area `ScrollContainer`, unblocked Ancient Tree restoration (`mine_deepest_floor` sync) and Almanac `100%` milestone (`trophy_ancient_tree` catch-22), fixed `MinimapPanel` (`YSortRoot/`), live `FarmCardExporter` stats, mine exit/BGM state leaks, full-bag reward guard, `energy_saver` farm buff, and dangling `EventBus` listeners.
- **Home Screen, Anti-Stiffness & Mobile UX Polish:** Save-reactive 4-season Living Diorama + pixel-art clouds + 1-tap New Game, `CircleShape2D` corner-sliding collider + integer `2.0x` camera, 0-permission `Efek Dinamis` visual kinesthetics (removed dead `vibrate_handheld`), `AudioEffectLimiter` + SFX voice-stealing, smooth modal transitions, `scroll_deadzone=12` across all 15 `ScrollContainer`s, `>= 40px` touch targets, explicit NPC gift confirmation, 100% Indonesian copy, and balanced artisan/cooking/crop economy.
- **Android 15 Gradle Build, Performance & Security:** Unified Gradle APK + AAB pipeline (`0` duplicate `android:authorities`, `extractNativeLibs=false`, Android 12+ `dataExtractionRules`, Android 13+ monochrome themed icon, `16 KB` ELF & ZIP alignment, `0` permissions), 17 SFX compressed with IMA-ADPCM (`-72.4%`), mine floor `TileMapLayer`, hardened `SaveManager` Bidi/RLO/DoS protection, and **`138/138` GUT tests across 23 suites** (`2,566` asserts, `0` warnings, `0` exit leaks).

---

## Features (`v1.6.0` — Godot 4.5.2, 16 KB ELF, Target API 35 & Living Diorama)

- **Godot `4.5.2-stable` & Play Store Readiness:** Upgraded engine from `4.3` to `4.5.2-stable` (NDK `r28b`, `targetSdk 35`, `minSdk 24`), native **16 KB ELF page alignment (`0x4000`)**, stripped `libc++_shared.so`, custom 2D-only APK shrunk further to **`14.39 MB` (`15,091,950` B, `-36.3%` vs `v1.4.0` `22.59 MB`)**, `0` Android permissions (`allowBackup=false`), `v2+v3` signing, plus SHA-pinned unsigned **AAB** CI workflow (`build-aab-unsigned.yml`) designed for local release signing.
- **Home Screen Living Diorama:** 3-layer animated `VistaLayer` (parallax clouds, swaying trees, chimney smoke, drifting leaves, wandering animals, pulsing fireflies — `0 PointLight2D`), dominant `Lanjutkan` CTA with live save summary, and `0.8s` BGM fade-in respecting mute state.
- **Gameplay Feel, Crispness & Battery Saver:** Pixel snapping (`snap_2d_transforms_to_pixel` + `snap_2d_vertices_to_pixel`), `3x3`/`5x5` sprinkler coverage preview (held + placed), micro-squash feedback + artisan steam, tailored SFX pitch jitter, and `FPS: 60 / 30 / Native` Battery Saver cap (`user://settings.json`).
- **FarmCardExporter Upgrade:** `SubViewport` text/icon PNG card (`640x360`, `TEXTURE_FILTER_NEAREST`, `0 PointLight2D`) with deterministic headless fallback.
- **Test Baseline:** Upgraded `addons/gut/` to **`v9.5.0`** (Godot `4.5` compatible), passing **`117/117` GUT tests across 21 suites** (`2,142` asserts, `3/3` zero-flake, `0` exit leaks).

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

## Features (`v1.1.1` — "Hearth, Mine & Portability", Hardened Release)

### Hearth & House Upgrades
- Progressive House Upgrades (`Lv1 -> Lv2 -> Lv3`) with `max_stamina` scaling (`300`/`350` at higher levels).
- Anti soft-lock `Wood`/`Stone` stock in the Shop so upgrade materials are always obtainable.
- Lv3 house grants 100% stamina recovery on midnight sleep.

### Cooking & Buffs
- Balanced 10-recipe Cooking system (`1.2x–1.35x` ingredient value) with touch-safe contextual `Makan` action and a no-waste guard.
- Deterministic single-active-buff model: `energy_saver`, `speed_boost`, `mine_luck`.

### Cozy Mine
- Lightweight 15-floor Cozy Mine with Elevator checkpoints at floors `5`/`10`/`15`.
- Pickaxe tier scaling, full-bag guard, and input isolation while inside the mine.
- Safe `NOTIFICATION_APPLICATION_PAUSED` respawn outside `MineSpot` (no clip-through on app pause).

### Portability
- Portable `COZYFARM1` clipboard Save Export/Import (`GZIP` + `Base64` + 8-char `SHA256` checksum, `decompress_dynamic`).
- Import is TitleScreen-only with a preview before applying, protecting in-game state.

### Hardening Highlights
- Solid world/building/pond colliders (no walking through scenery or into water).
- Seasonal Daily Orders (`npc_aria`/`npc_bima`) and in-game Weekly Quests with turn-in.
- `spirit_fox`/`slime` pasture rendering and `coop_lv2` animal cap scaling; Coop rainy-day hay guard.
- SafeArea-centered modals with proper touch locks, Almanac recording fixes, and `0 PointLight2D` GPU-safe rendering.

---

## Features (`v1.2.0` — "Icons, Notice Board & Ogg Audio")

### Item Icons
- Full 16×16 pixel-art item icon coverage (`75/75` items) via `ItemIconAtlas` across the Hotbar (with selected-item label, quantity, and star quality badges), Bag, Shop, Cooking, and Shipping Bin panels.

### Town Notice Board
- `NoticeBoard` landmark and `NoticeBoardPanel` UI for seasonal Daily Orders and idempotent Weekly Quest turn-ins.

### Performance & Audio
- Ogg Vorbis BGM compression (`~1.83 MB` smaller release APK vs `v1.1.1`), a `_deco_dirty` decoration rebuild cache, and a `MagicChants` harvest mana guard with unified audio mute sync.

### Release Verification
- Portable zero-secret release verification gate (`scripts/verify_release.sh`).

---

## Features (`v1.2.1` — "Security, Core Logic & Mobile UX Hardening")

### Security Hardening
- `android:allowBackup=false` (`0` Android permissions) in release exports.
- Strict `COZYFARM1` type/schema validation, `upgrades` allowlist, sanitized `farm_name` preview, and occupied-slot overwrite confirmation on save import.

### Gameplay & Core Logic
- Closed Day-1 `CraftPanel` cooking bypass (`18` structured cooking recipes gated to House Lv2 Kitchen).
- Added Mine cavern wall & per-rock colliders, withered crop harvest guard, Pond decoration block, anti-stacking & tree trunk colliders, and balanced Scarecrow/Glowshroom/Melon/Pumpkin economy.

### Mobile UI & UX
- Warm wood `TopBar` backdrop, centered `TreePanel` & modal SafeArea alignment, and non-overlapping `ToastPill`/buff/tutorial layout.
- Non-giftable raw materials guard, walk-to-pet animals, tool-safe `BagPanel` sorting + quick-sell confirmation, and `ShopUI` `x10`/`x5` bulk buy with scroll preservation.

---

## Features (`v1.3.0` — "Anti-Stiffness & Living World")

### World Depth & Fluid Controls
- Shared `YSortRoot` for actors, landmarks, and props, with smooth `move_toward` acceleration/deceleration.
- 3-frame directional tool swing plus a directional 1×3 Lv2 sweep, and `AStarGrid2D` (`FarmPathfinder`) tap-to-walk & NPC steering.

### Tactile Juice & Audio
- White hit-flash with rock/crop bursts, damped micro camera shake, SFX pitch variation, and toggleable persistent Android haptics (`SavePanel`).

### Living World & Visuals
- Themed pixel-art `FishingMinigame` with tier speeds, star quality (`★`/`★★`), and localized catch toasts.
- Dedicated 3-frame `spirit_fox`, animated squash-and-stretch `slime`, and animal mood bubbles (`hungry`/`pet`/`produce`).
- Distinct Aria/Bima seasonal/weather/heart dialogue plus mid-interval & rainy-day schedules; 4-season terrain palettes and smooth scene fade transitions.

### Visual Almanac & Mobile Polish
- 3-column icon `CatalogPanel` with category filters & silhouettes, plus `TitleScreen` `20:9` framing and back-stack polish.

---

## Features (`v1.4.0` — "Artisan, Heart Events & Endgame")

### Artisan Automation
- Craftable `Preserves Jar` (`6h` crop-to-jam/pickles) and `Cheese Press` (`4h` milk-to-aged/golden cheese) with `YSortRoot` & `AStarGrid2D` integration.
- `Sprinkler Lv2` (`5x5`, `24` tiles automatic morning watering).

### Narrative Depth
- 6 interactive Indonesian Heart Events (`2♥`, `5♥`, `8♥`) for Aria & Bima via `HeartEventPanel` with player choices, bonus friendship, keepsake gifts, and idempotent save tracking.

### Endgame & Completion Goals
- Almanac milestone rewards (`25%`/`50%`/`75%`/`100%` + permanent `+10%` sell bonus) in `CatalogPanel`.
- Ancient Tree restoration finale ("Kebangkitan Pohon Kuno" / Greenhouse Blessing preventing seasonal crop withering + `+15%` star quality chance).

### Offline Showcase
- Zero-permission offline `FarmCardExporter` rendering a `640x360` PNG farm summary card + clipboard stats copy.

---

## Features (`v1.5.0` — "Slim 2D-Only APK & Public Launch Kit")

### Custom 2D-Only Godot 4.3 Export Template (`-31.9%` APK Size)
- Stripped 3D/Vulkan/VR/network modules via `build_profiles/android_2d_custom.py` and `.github/workflows/build-2d-template.yml`, cutting signed APK size from `22.59 MB` (`23,688,815` B) down to **`15.38 MB` (`16,127,599` B)** while retaining `gl_compatibility` (GLES3), `text_server_adv`, `godot_physics_2d`, `ogg`/`vorbis`, and `0` Android permissions (`allowBackup=false`).

### Release Tooling
- Added `--custom-template` injection flag to `scripts/verify_release.sh` and strict `exclude_filter` + `.gdignore` keeping `0` non-game leaks in `.pck`.

### Public SEO & ASO Kit
- Bilingual static landing page (`site/index.html`, `site/id/index.html`, `site/privacy.html`) with dual `VideoGame` + `SoftwareApplication` JSON-LD.
- Deterministic CC0 lossless WebP/PNG marketing asset generator (`scripts/generate_marketing_assets.py`), automated SEO verifier (`scripts/verify_seo_site.py`), and `docs/ASO_LAUNCH_CHECKLIST.md`.

---

## Features (`v1.5.1` — "Gameplay Fixes, MIT License Notice & CI Hardening")

### Gameplay & UI Fixes
- `seed_glowshroom` ROI rebalance (`+25G` base) and a Heart Event full-bag keepsake guard.
- Single unified Almanac milestone bar, dynamic `FarmCardExporter` version stamp, and `"Simpan"` HUD label.
- `TreePanel` `SafeAreaHelper` support with AAA `WoodLabel` contrast (`7.92:1`).

### Legal & Compliance
- Repository `LICENSE` (MIT), `CONTRIBUTING.md`, `SECURITY.md`, and an in-game `Tentang & Lisensi` modal (Godot Engine MIT license + CC0 credits).

### SEO & CI Hardening
- `<picture>` lossless WebP, COPPA/data-deletion privacy policy, `manifest.webmanifest`, and `404.html`.
- 40-char SHA-pinned `build-2d-template.yml` and verify-only `android-build.yml` (zero Actions artifact quota usage).

### Release Verification
- Test baseline: `107/107` GUT tests across 19 suites (`1,848` asserts, `3/3` zero-flake runs, `0` exit leaks).

---

## Directory Structure

```text
cozy-farm-android/
├── autoload/       # Singletons (EventBus, GameData, TimeManager, InventoryManager, SaveManager, FriendshipManager, AudioManager)
├── scenes/         # Farm, player, animals, NPCs, objects, mine, minigames, and UI scenes
├── data/           # JSON definitions (crops.json, items.json, npcs.json, recipes.json)
├── assets/         # Generated CC0 pixel-art sprites, UI 9-slice panels, icons, and synthesized Ogg Vorbis/WAV audio
└── tests/          # 23 GUT test suites (138 tests)
```

---

## Running Automated Tests (Headless GUT)

Import project resources once if `.godot/` is not yet generated, then run the full GUT suite:

```bash
godot --headless --import
godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

### Portable Release Verification

`scripts/verify_release.sh` runs the full zero-secret release gate (addon/export hygiene, version check, resource import, GUT runs, and a verbose leak check) before signing:

```bash
# Full gate: hygiene + import + 3 consecutive GUT runs + verbose leak check
./scripts/verify_release.sh --runs 3

# Tests only, single run (fast feedback)
./scripts/verify_release.sh --test-only --runs 1

# Optional: source keystore env vars and export a signed APK after the gate passes
./scripts/verify_release.sh --export build/cozy-farm-android-v1.6.1-release.apk --env-file /path/to/release.env
```

---

## Android Release Build Guide

### Prerequisites
- **Godot 4.5.2** (`stable`) with 2D-only Android export templates installed.
- **OpenJDK 17+** (CI uses Temurin 17; local signing works on OpenJDK 17/21) and Android SDK Build-Tools (`apksigner`, `zipalign`).
- Target platform: **Android 7.0+ (API 24+, `arm64-v8a`)**, `targetSdk 35`, 16 KB ELF page alignment.

### Signing & Exporting via Environment Variables
Do not hardcode keystore paths or credentials in `export_presets.cfg`. Provide them through environment variables at export time:

```bash
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="/path/to/release.keystore"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="your_key_alias"
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="your_keystore_password"

mkdir -p build
godot --headless --export-release "Android APK" build/cozy-farm-android-v1.6.1-release.apk
apksigner verify --verbose --print-certs build/cozy-farm-android-v1.6.1-release.apk
```

---

## Android Installation

1. Download `cozy-farm-android-v1.6.1-release.apk` from the **GitHub Releases** page.
2. Enable **Install unknown apps** for your browser or file manager if prompted.
3. **Upgrading from `v1.0.0`+:** `v1.6.1` is signed with the same release key and supports seamless in-place upgrades — install directly over the existing app and your saves are preserved.
4. **Important (Upgrading from pre-`v1.0.0` debug builds):** If you previously installed a debug-signed build (`v0.4.0` or earlier), you **must uninstall the old debug APK first** before installing the release-signed APK due to Android signature mismatch rules.

---

## License & Third-Party Notices

- **Game Source Code:** Licensed under the [MIT License](LICENSE) (`Copyright (c) 2026 Nogelic`).
- **Third-Party Software & Asset Credits:** See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) (Godot Engine MIT, GUT MIT, and CC0 1.0 asset notices).
- **Original Assets:** All visual and audio assets in `assets/` are **100% original / procedurally generated in-repository** under **CC0 1.0 Universal (Public Domain Dedication)**. See [assets/CREDITS.md](assets/CREDITS.md) for the full asset breakdown.

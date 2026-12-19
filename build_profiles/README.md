# Custom 2D-Only Godot 4.3 Android Export Template

Profile [`android_2d_custom.py`](android_2d_custom.py) builds a stripped `arm64` `template_release` binary (`gl_compatibility` / GLES3 only) tailored to Cozy Farm Android.

## Step 0 Runtime Audit Summary (`v1.4.0` / `d7cf9de`)

- **Renderer & Physics:** Pure 2D (`GL Compatibility`), `0` 3D nodes, `0` `PointLight2D` nodes, `AStarGrid2D` pathfinding (`core/math`, does not require `module_navigation`).
- **Scripting & Data:** GDScript, JSON (`GameData`, `SaveManager`), `Marshalls` + GZIP (`COZYFARM1`), `Image.save_png` (`FarmCardExporter`), `0` `RegEx` usages.
- **Audio & Textures:** Ogg Vorbis BGM (`bgm_*.ogg`), uncompressed PCM WAV tactile SFX (`sfx_*.wav`), PNG UI/sprites (`compress/mode=0`), `0` `.webp`/`.mp3`/`.ogv` sources (`webp` kept enabled as requested).
- **Audio Trim Check (4 longest SFX WAVs):** `sfx_festival_fanfare.wav` (`~26 KB`), `sfx_morning_rooster.wav` (`~20 KB`), `sfx_gem_found.wav` (`~19 KB`), and `sfx_gift_love.wav` (`~17 KB`) were left as `.wav` untouched (`~82 KB` total) because `tests/test_data_integrity.gd` (`test_bgm_ogg_vorbis_migration_and_no_leftover_wavs`) explicitly asserts every `AudioManager.SFX_PATHS` asset ends with `.wav`.
- **Networking:** `0` `HTTPRequest`, `WebSocket`, `WebRTC`, `ENet`, or `Multiplayer` calls.
- **Text Server (`text_server_adv`):** Kept enabled (`module_text_server_adv_enabled="yes"`, `module_text_server_fb_enabled="no"`) because 7 UI panels use `TextServer.AUTOWRAP_WORD_SMART` and UI strings render Unicode symbols and color emojis (`♥`, `★`, `⚠️`, `✓`, `✗`, `•`, `—`, `🌱`, `🎁`, `💧`, `🟫`) via Android system font fallback.

## Expected APK Size Reduction

| Build | Template Type | Expected Exported APK Size |
| --- | --- | --- |
| `v1.4.0` baseline | Official Godot 4.3 universal template (`Vulkan` + `3D` + all modules) | `~23.69 MB` (`23,688,815` bytes) |
| Custom 2D-only (`adv`) | `arm64` GLES3-only, `disable_3d=yes`, `lto=thin`, unused modules stripped | `~12–13.5 MB` |

## Building the Template

### Option A: GitHub Actions (Recommended)

Run the manual `Build 2D Android Export Template` workflow (`.github/workflows/build-2d-template.yml`) with:
- `godot_tag`: `4.3-stable` (matching VPS Godot CLI `4.3.stable`)
- `text_server_mode`: `adv` (safe default) or `fb` (optional size-benchmark override)

Download the `android-2d-release-template` artifact (`android_release_2d.apk` + `SHA256SUMS.txt`, `retention-days: 1`).

### Option B: Local Linux Build

Prerequisites: Python 3 + `scons`, OpenJDK 17, Android SDK (`platforms;android-34`, `build-tools;34.0.0`, `ndk;23.2.8568313`, `cmake;3.22.1`), `ANDROID_HOME`/`ANDROID_SDK_ROOT` and `ANDROID_NDK_ROOT` set.

```bash
git clone --depth 1 --branch 4.3-stable https://github.com/godotengine/godot.git /tmp/godot-4.3
cd /tmp/godot-4.3
scons -j"$(nproc)" profile=/path/to/cozy-farm-android/build_profiles/android_2d_custom.py
cd platform/android/java
./gradlew generateGodotTemplates
# Output: /tmp/godot-4.3/bin/android_release.apk
```

## Exporting With `verify_release.sh`

```bash
./scripts/verify_release.sh \
  --custom-template /path/to/android_release_2d.apk \
  --env-file /path/to/cozy-farm-release.env \
  --export build/cozy-farm-android-v1.5.0-release.apk
```

When `--custom-template` is omitted, `scripts/verify_release.sh` preserves the standard official template export behavior unchanged.

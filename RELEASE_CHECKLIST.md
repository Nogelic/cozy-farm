# Release Checklist — Cozy Farm Android

## 1. Godot & Android SDK Setup
- [ ] Godot 4.3+ dengan **Export Templates** terpasang.
- [ ] Android SDK (`minSdk 24`, `targetSdk 34`) & OpenJDK 17 terkonfigurasi di `Editor -> Editor Settings -> Export -> Android`.
- [ ] Debug keystore (`debug.keystore`) untuk test APK, dan Release keystore (`.jks`) untuk AAB Play Store.

## 2. Asset & Polish
- [ ] Tambahkan file audio BGM & SFX ke `assets/audio/` dan hubungkan via `AudioManager.play_bgm()` / `AudioManager.play_sfx()`.
- [ ] Ganti placeholder sprite/icon dengan pixel-art final (`default_texture_filter=0` sudah aktif).
- [ ] Uji kontrol sentuh di layar HP (virtual joystick / tap-to-move, hotbar 12-slot, minigame fishing tap-and-hold).

## 3. Build & Verification
- [ ] Export `Android APK` -> `build/cozy-farm-android.apk` dan install via `adb install -r build/cozy-farm-android.apk`.
- [ ] Verifikasi save/load (`user://save_slot_1.json`), pergantian hari (`TimeManager`), toko, crafting, mining, & ternak.
- [ ] Untuk Play Store: export `Android AAB (Play Store)` -> `build/cozy-farm-android.aab` dengan Release keystore.

# Cozy Farm — Public Launch & ASO Checklist

> **Scope:** Public store & web launch kit for `Nogelic/cozy-farm` (`v1.6.1`). Keep all links strictly public (GitHub, GitHub Pages, Google Play, itch.io).

---

## 1. Google Play Store Listing

### App Metadata
- **App Name (<= 30 chars):** `Cozy Farm: Offline Pixel RPG` (28 chars)
- **Default Language:** English (`en-US`) + Indonesian (`id`)
- **App Category:** Game -> Role Playing (or Simulation)
- **Content Rating:** Everyone / IARC 3+ (mild fantasy slime combat, no violence/IAP/chat)
- **Privacy Policy URL:** `https://nogelic.github.io/cozy-farm/privacy.html`

### Short Description (<= 80 chars)
- **EN (76 chars):**
  `100% offline 4-season pixel farming RPG. Crops, Spirit Fox, 15-floor Mine!`
- **ID (80 chars):**
  `RPG berkebun pixel 4 musim 100% offline. Tanaman, Spirit Fox, Tambang 15 lantai!`

### Full Description (EN)
```text
Unwind on your own pixel-art homestead in Cozy Farm — a 100% offline, zero-ads, zero-permissions farming RPG built for Android!

🌱 4-SEASON FARMING
Plant and harvest Parsnips, Strawberries, Melons, Pumpkins, Moonberries, and Glowshrooms across Spring, Summer, Autumn, and Winter festivals.

🦊 LIVESTOCK & SPIRIT FOX
Raise Chickens and Cows for golden eggs and milk, and welcome the mystical Spirit Fox companion to your pasture.

⛏️ 15-FLOOR MINE & COMBAT
Delve into 15 mine floors to gather Copper, Iron, Gold, Quartz, Amethyst, Ruby, and Emerald, and challenge the Slime Boss.

🧀 ARTISAN MACHINES & SPRINKLER LV2
Turn harvests into high-value Berry Jam, Pickles, Aged Cheese, and Golden Cheese with Preserves Jars and Cheese Presses. Automate watering with 5x5 Sprinkler Lv2!

💛 ARIA & BIMA HEART EVENTS
Befriend villagers Aria and Bima through daily chats, favorite gifts, and multi-stage Heart Events.

🌳 ANCIENT TREE ENDGAME & FARM CARD PNG
Complete seasonal milestones to awaken the Ancient Tree, earn the Golden Trophy, and export an offline Farm Card PNG of your homestead stats.

✅ 100% Offline • Zero Ads • Zero Tracking • Zero Permissions
```

### Full Description (ID)
```text
Bersantai di lahan pixel-art milikmu dalam Cozy Farm — RPG berkebun 100% offline, tanpa iklan, dan tanpa izin akses untuk Android!

🌱 PERTANIAN 4 MUSIM
Tanam dan panen Parsnip, Stroberi, Melon, Labu, Moonberry, serta Glowshroom melewati Spring, Summer, Autumn, hingga festival Winter.

🦊 TERNAK & SPIRIT FOX
Pelihara Ayam dan Sapi untuk produk emas, serta ajak Spirit Fox sebagai sahabat mistis di padang rumput.

⛏️ TAMBANG 15 LANTAI
Gali 15 lantai tambang untuk mengumpulkan Copper, Iron, Gold, Quartz, Amethyst, Ruby, Emerald, dan hadapi Slime Boss.

🧀 MESIN ARTISAN & SPRINKLER LV2
Olah panen menjadi Berry Jam, Pickles, Aged Cheese, dan Golden Cheese dengan Preserves Jar dan Cheese Press. Otomatiskan penyiraman dengan Sprinkler Lv2 (5x5)!

💛 HEART EVENT ARIA & BIMA
Dekati Aria dan Bima lewat obrolan harian, hadiah favorit, dan rangkaian Heart Event.

🌳 ENDGAME ANCIENT TREE & FARM CARD PNG
Selesaikan target musiman untuk membangkitkan Ancient Tree, raih Golden Trophy, dan ekspor Farm Card PNG secara offline.

✅ 100% Offline • Tanpa Iklan • Tanpa Pelacakan • Tanpa Izin Akses
```

### Data Safety Form Answers
- **Does your app collect or share any of the required user data types?** `No`
- **Is all of the user data collected by your app encrypted in transit?** N/A (zero data collected, 100% offline)
- **Do you provide a way for users to request that their data is deleted?** N/A (all saves reside locally on-device)

### AAB Export & Graphic Asset Specs
- **AAB Export:** Use Godot 4.5.2 Android Gradle Build (`export_format=1` / `.aab`) signed with release keystore + enroll in Play App Signing; configured for **Android 7.0+ (API 24+, `arm64-v8a`)**, **`targetSdk 35`**, **16 KB ELF page alignment**, `allowBackup=false`, and `dataExtractionRules` (`v1.6.1`).
- **App Icon:** `site/assets/icon-512.png` (`512x512` RGBA, 32-bit PNG).
- **Feature Graphic:** `site/assets/feature-graphic-1024x500.png` (`1024x500` RGB PNG).
- **Phone Screenshots:** Capture 4–6 `1280x720` (16:9 landscape) gameplay screenshots (Farm, Mine, Artisan Machines, Heart Event, Farm Card PNG).

---

## 2. itch.io Indie Page
- **Title:** `Cozy Farm`
- **Tagline:** `100% Offline 4-Season Pixel Farming RPG for Android (Zero Ads)`
- **Classification:** Games
- **Kind of project:** Downloadable (Android `.apk`)
- **Genre:** Role Playing / Simulation
- **Tags:** `cozy`, `farming`, `pixel-art`, `android`, `offline`, `godot`
- **Cover Image:** `site/assets/og-cover-1200x630.png` (or `site/assets/feature-graphic-1024x500.png`)
- **APK Upload Notes:** Upload signed `cozy-farm-android-v1.6.1-release.apk` alongside `SHA256SUMS.txt`; note Android 7.0+ (API 24+, `arm64-v8a`) and zero permissions required.

---

## 3. GitHub Public Flip Checklist (`Nogelic/cozy-farm`)
Before switching repository visibility from `private` -> `public`:
1. **Repository Description:**
   `100% offline 4-season pixel farming RPG for Android built with Godot 4.5.2 — crops, livestock, Spirit Fox, 15-floor Mine, Artisan Machines, zero ads.`
2. **Homepage URL:**
   `https://nogelic.github.io/cozy-farm/`
3. **Topics:**
   `godot`, `godot4`, `android-game`, `cozy-game`, `farming-sim`, `pixel-art`, `gdscript`, `indie-game`
4. **`README.md` Pre-Flip Polish:**
   - Add a `## Screenshots` section referencing `site/assets/feature-graphic-1024x500.png` and gameplay captures.
   - Verify `.gitignore` excludes `.env*`, `*.keystore`, `*.jks`, and `build/`.
   - Enable GitHub Pages from `site/` via `.github/workflows/deploy-pages.yml` so `https://nogelic.github.io/cozy-farm/` resolves live.

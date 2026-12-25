<div align="center">
  <img src="watch-gt5/entry/src/main/resources/base/media/icon.png" alt="GT5 Nav Pro" width="114" />
  <h1>GT5 Nav Pro (v1.0)</h1>
  <p><strong>Navigasi Turn-by-Turn, Peta Full-Screen &amp; Trip Computer 100% Gratis (Rp 0) untuk Huawei Watch GT 5 + iPhone (iOS)</strong></p>
  <p>Terinspirasi dari <a href="https://github.com/just-era/amazfit-balance2-nav">amazfit-balance2-nav</a> — dibangun ulang khusus untuk <strong>HarmonyOS 5 (466×466)</strong> dan <strong>iOS 16.2+ SwiftUI + Dynamic Island</strong>, dengan fitur jauh lebih lengkap!</p>
</div>

---

## Kenapa GT5 Nav Pro Lebih Powerful?

| Fitur | Amazfit Balance 2 Nav v2.5 | **GT5 Nav Pro (Watch GT 5 + iOS)** |
| :--- | :--- | :--- |
| Platform Jam | Zepp OS 3+ (480×480) | **Huawei Watch GT 5 (HarmonyOS 5.0 Lite Wearable, 466×466)** |
| Companion App | Android (Kotlin) | **iOS 16.2+ Native (SwiftUI + MapKit/OSM)** |
| Halaman di Jam | 1 layar peta | **3 halaman `<swiper>` AMOLED**: Peta Live HUD • Manuver & Kompas Live • Trip Computer & Kontrol |
| Live Activity / Dynamic Island | ❌ | **✅ ActivityKit Dynamic Island + Lock Screen HUD** |
| Komunikasi 2 Arah | Polling 1 arah | **✅ 2 arah**: Kontrol Rumah, Kantor, Reroute, Tema, Mute, SOS, HR & Barometer langsung dari jam |
| Multi-Waypoint (Titik Singgah) | ❌ | **✅ Tambah beberapa titik singgah (via) + hingga 3 rute alternatif** |
| Import / Export GPX | ❌ | **✅ Import trek `.gpx` (hiking/touring/sepeda) + Rekam & bagikan trip ke `.gpx`** |
| Cuaca & Peringatan Hujan | ❌ | **✅ Open-Meteo gratis (suhu, angin, % hujan, suara & getar alert hujan)** |
| Elevasi, Kemiringan & Barometer | ❌ | **✅ Profil elevasi Open-Meteo + sensor barometer Watch GT 5 + total tanjakan** |
| Detak Jantung (Biometrik) | ❌ | **✅ Sensor HR Watch GT 5 opsional terkirim ke log perjalanan iPhone** |
| Kendaraan | Mobil, Motor, Jalan, Bus | **Mobil, Motor (otomatis bebas tol), Sepeda, Jalan Kaki, Bus** |
| Opsi Hindari Rute | Tol (Motor) | **Hindari Tol, Feri, dan Jalan Raya Besar** |
| Peta Offline Bersama | Cache disk Android | **Cache disk iOS dipakai bersama oleh Peta iPhone & Watch GT 5 PNG renderer** |
| Peringatan Kecepatan | Rambu + getar + TTS | **Rambu bulat + garis merah + getar ganda + TTS Indonesia** |
| Mode Jam Tanpa Install App | Notifikasi GTR 1 | **Notifikasi Prioritas Tinggi (`timeSensitive`) lewat Huawei Health** |
| Mode Simulasi Demo | ❌ | **✅ Demo Rute Jakarta (Monas → Bundaran HI → GBK) langsung di iOS & Simulator HTML5** |

---

## Arsitektur Sistem

```mermaid
flowchart LR
    OSM["OpenStreetMap + Valhalla/OSRM + Photon + Open-Meteo (Gratis, 0 API Key)"] --> iOS["iOS Companion App (SwiftUI + iOS 16.2+)"]
    iOS --> LA["Dynamic Island & Lock Screen (ActivityKit)"]
    iOS <--> Cache[("Shared Offline Tile Cache")]
    iOS --> B1["1. Huawei Wear Engine iOS SDK"]
    iOS --> B2["2. Local HTTP Bridge (:8765) / HuaSideload"]
    iOS --> B3["3. Push Notification Relay (Huawei Health)"]
    B1 <--> Watch["Huawei Watch GT 5 (HarmonyOS 5.0 Lite JS, 466x466)"]
    B2 <--> Watch
    B3 -.-> Watch
```

---

## Struktur Proyek

```text
gt5-ios-nav/
├── PROTOCOL.md                     # Spesifikasi protokol JSON v2 & PNG map transfer
├── watch-gt5/                      # Aplikasi Huawei Watch GT 5 (HarmonyOS 5 FA mode, HML/CSS/JS)
│   └── entry/src/main/js/MainAbility/
│       ├── common/
│       │   ├── constants.js        # Bundle ID, fingerprint placeholder, tema AMOLED gelap/terang
│       │   ├── navUtils.js         # Formatter, kompas, barometer, alert getar (JerryScript-safe)
│       │   ├── arrowDrawer.js      # Canvas 2D panah belokan, rambu kecepatan, kompas & fallback map
│       │   └── bridge.js           # Wrapper Wear Engine P2P / HuaSideload-compatible
│       ├── wearengine/wearengine.js# Huawei Wear Engine Lite Wearable SDK (Apache-2.0)
│       └── pages/index/            # 3 halaman 466x466: Map HUD | Manuver+Kompas | Trip+Kontrol
├── ios-companion/                  # Aplikasi iPhone (SwiftUI + XcodeGen)
│   ├── project.yml                 # Generate .xcodeproj otomatis dengan XcodeGen
│   ├── GT5NavApp/                  # Router, Weather, TileCache, MapRenderer, TTS, GPX, WatchBridge
│   └── GT5NavWidgets/              # Dynamic Island & Lock Screen Live Activity (ActivityKit)
├── tools/
│   ├── generate_icons.py           # Generator ikon GT5 Nav (114x114, 80x80, 1024x1024 iOS)
│   ├── validate_project.py         # Validasi config.json, JSON5, aset, & protokol
│   └── test_watch_logic.js         # Unit test Node.js untuk logika navigasi jam
└── .github/workflows/
    ├── validate-watch-js.yml       # CI validasi proyek jam & unit test
    └── ios-unsigned-ipa.yml        # CI build unsigned IPA di macOS runner (XcodeGen)
```

---

## Cara Install & Menjalankan

### 1. Build Aplikasi iOS (Xcode di Mac atau GitHub Actions)
```bash
# Install XcodeGen (sekali saja di Mac)
brew install xcodegen

# Generate project Xcode
cd ios-companion
xcodegen generate
open GT5NavPro.xcodeproj
```
Pilih iPhone Anda di Xcode → atur **Signing & Capabilities** (Apple ID gratis bisa dipakai, perlu re-sign tiap 7 hari) → **Run ▶**.

> **Tanpa Mac:** Push repo ini ke GitHub Anda lalu jalankan workflow **Actions → Build iOS Unsigned IPA**, unduh artifact `.ipa`, lalu install dengan **Sideloadly / AltStore**.

### 2. Hubungkan ke Huawei Watch GT 5 (Pilih Salah Satu Mode)

#### Opsi A — Langsung Jalan Tanpa Install App di Jam (Paling Mudah!)
1. Pastikan Watch GT 5 terhubung ke **Huawei Health** di iPhone.
2. Di **GT5 Nav** → tab **Watch GT 5** → pilih **Notifikasi Huawei Health**.
3. Di Huawei Health: aktifkan notifikasi aplikasi untuk **GT5 Nav**.
4. Instruksi belokan, jarak, ETA, hujan, dan peringatan overspeed langsung muncul di Watch GT 5!

#### Opsi B — Full App 3 Halaman via Huawei Wear Engine SDK (Resmi)
1. Daftar gratis di [Huawei Developer](https://developer.huawei.com/) dan ajukan layanan **Wear Engine** untuk iOS + Lite Wearable.
2. Buka folder `watch-gt5/` di **DevEco Studio 5.1+**, isi signing config Anda, build `.hap` (`hvigorw assembleHap`), lalu install ke Watch GT 5 via **DevEco Assistant**.
3. Unduh `iOS_WearEngineSDK_1.0.0.305.zip`, masukkan `WearEngineSDK.xcframework` ke target `GT5NavApp`, tambahkan `HAS_HUAWEI_WEAR_ENGINE` (tanpa prefix `-D`) ke `SWIFT_ACTIVE_COMPILATION_CONDITIONS` di `project.yml`, dan isi App ID / Fingerprint di:
   - [`ios-companion/Shared/SharedConstants.swift`](ios-companion/Shared/SharedConstants.swift)
   - [`watch-gt5/entry/src/main/js/MainAbility/common/constants.js`](watch-gt5/entry/src/main/js/MainAbility/common/constants.js)

#### Opsi C — Sideload Langsung dari iPhone (Tanpa HP Android)
Karena `watch-gt5/entry/src/main/js/MainAbility/common/bridge.js` mengikuti kontrak standar Wear Engine Lite JS, Anda dapat mengemas & sideload aplikasi jam langsung dari iPhone melalui proyek open-source seperti **[HuaSideload](https://github.com/burak4arslan/huawei-watch-sideload-ios)** atau menggunakan endpoint lokal `http://127.0.0.1:8765` (`Local Bridge`) untuk pengujian simulator & pengembangan.

---

## Catatan Penting Watch GT 5 (HarmonyOS 5 Lite Wearable)
- Menggunakan model **FA (`liteWearable`)** berbasis **HML / CSS / JS**, bukan ArkTS Stage mode.
- Aplikasi tidak bisa berjalan di latar belakang pada LiteOS, sehingga `watch-gt5` memakai `@system.brightness` (`setKeepScreenOn`) berkala agar layar tetap menyala saat navigasi aktif.
- Hak akses `ohos.permission.VIBRATE` wajib ada di `config.json` untuk pola getar belokan & overspeed.

---

## Validasi & Unit Test Lokal
```bash
python3 tools/validate_project.py
node tools/test_watch_logic.js
```

## Lisensi & Kredit
Dirilis di bawah lisensi [MIT](LICENSE). File `wearengine.js` adalah SDK resmi Huawei Wear Engine (Apache-2.0, header lisensi tetap dipertahankan).
- Data peta, routing, pencarian, cuaca & elevasi 100% gratis dari **OpenStreetMap**, **Valhalla**, **OSRM**, **Photon**, **Nominatim**, dan **Open-Meteo**.

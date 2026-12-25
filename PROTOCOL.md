# GT5 Nav Pro — Protokol Komunikasi v2 (iOS ↔ Huawei Watch GT 5)

Protokol ini digunakan bersama oleh **Huawei Watch GT 5** (`watch-gt5/`) dan **iOS Companion App** (`ios-companion/`), baik melalui **Huawei Wear Engine SDK**, **HuaSideload BLE Bridge**, maupun **Local HTTP Bridge (`127.0.0.1:8765`)**.

---

## 1. Payload Navigasi (iPhone → Watch GT 5)

Dikirim sebagai JSON UTF-8 via P2P Message (`WESP2PClient.send`) atau `GET http://127.0.0.1:8765/nav`.

```json
{
  "v": 2,
  "active": true,
  "rerouting": false,
  "maneuver": "turn-right",
  "nextManeuver": "slight-left",
  "nextManeuverDist": 240,
  "distanceToTurn": 120,
  "totalDistance": 4350,
  "tripDistance": 2150,
  "etaSeconds": 540,
  "elapsedSeconds": 245,
  "arrivalTime": "14:28",
  "speedKmh": 46,
  "avgSpeedKmh": 34,
  "maxSpeedKmh": 61,
  "speedLimit": 50,
  "overspeed": false,
  "streetName": "Jl. M.H. Thamrin",
  "nextStreet": "Jl. Jenderal Sudirman",
  "destination": "GBK Senayan",
  "vehicle": "Motor",
  "laneHint": "Perhatikan lajur",
  "heading": 182.5,
  "altitude": 14,
  "slopePct": 1.2,
  "totalClimb": 38,
  "tempC": 29,
  "rainProb": 70,
  "rainAlert": true,
  "weatherCode": 61,
  "darkMode": true,
  "muted": false,
  "zoom": 16,
  "mapSeq": 12,
  "waypointsLeft": 1,
  "routePoints": [[0, 0], [4, -18], [10, -40], [26, -62]]
}
```

### Daftar Nilai `maneuver`
`idle` | `straight` | `turn-left` | `turn-right` | `sharp-left` | `sharp-right` | `slight-left` | `slight-right` | `keep-left` | `keep-right` | `uturn` | `roundabout` | `ferry` | `arrive`

---

## 2. Gambar Peta Live (iPhone → Watch GT 5)

- Resolusi render: **360×360 PNG** (hemat bandwidth BLE, otomatis *upscale* mulus ke AMOLED 466×466).
- Orientasi: **Heading-Up** (puck pengguna di `y = 58%` untuk area pandang depan lebih luas).
- Mekanisme di jam: **Double-buffered** (`mapImageUri` & `prevMapUri`) — file lama baru dihapus setelah file baru selesai diterima agar layar tidak berkedip hitam.
- Local Bridge endpoint: `GET /map.png`
- Shared Tile endpoint: `GET /tile/{z}/{x}/{y}.png`

---

## 3. Perintah 2 Arah (Watch GT 5 → iPhone)

Dikirim sebagai JSON UTF-8 via `bridge.sendCommand(cmd, extra)` atau `POST http://127.0.0.1:8765/command`.

| `cmd` | Parameter | Fungsi |
| :--- | :--- | :--- |
| `GET_NAV` | `{ zoom, mapSeq }` | Meminta sinkronisasi payload navigasi terbaru |
| `SET_ZOOM` | `{ zoom: 14..18 }` | Mengubah zoom peta yang di-render iPhone |
| `REROUTE` | `{}` | Memicu hitung ulang rute segera |
| `STOP_NAV` | `{}` | Menghentikan navigasi & menyimpan riwayat trip GPX |
| `START_HOME` | `{}` | Memulai rute 1-tap ke Rumah |
| `START_WORK` | `{}` | Memulai rute 1-tap ke Kantor |
| `TOGGLE_THEME` | `{ darkMode: bool }` | Sinkron tema AMOLED gelap / terang |
| `TOGGLE_MUTE` | `{ muted: bool }` | Bisukan / aktifkan suara TTS Indonesia di iPhone |
| `SOS` | `{}` | Memunculkan banner koordinat darurat & suara SOS di iPhone |
| `TELEMETRY` | `{ hr, alt }` | Mengirim detak jantung (BPM) & altimeter barometer jam ke trip log iPhone |

import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var appState: AppState
    @ObservedObject private var store = SavedPlacesStore.shared
    @State private var cacheStats: (count: Int, sizeMB: Double) = (0, 0)

    var body: some View {
        NavigationStack {
            Form {
                Section("Tampilan & Suara") {
                    Toggle("Tema AMOLED Gelap (HP & Jam)", isOn: $store.darkMode)
                        .onChange(of: appState.store.darkMode) { _ in appState.applyTransportSettings() }
                    Toggle("Bisukan Panduan Suara Indonesia", isOn: $store.voiceMuted)
                        .onChange(of: appState.store.voiceMuted) { _ in appState.applyTransportSettings() }
                    Toggle("Notifikasi Belokan ke Huawei Health", isOn: $store.healthNotifRelayEnabled)
                        .onChange(of: appState.store.healthNotifRelayEnabled) { _ in appState.applyTransportSettings() }
                }

                Section("Opsi Rute") {
                    Toggle("Hindari Jalan Tol (Mobil/Bus)", isOn: $store.avoidTolls)
                    Toggle("Hindari Penyeberangan Feri", isOn: $store.avoidFerries)
                    Toggle("Hindari Jalan Raya Besar", isOn: $store.avoidHighways)
                }

                Section("Peringatan Batas Kecepatan") {
                    Picker("Batas Kecepatan", selection: $store.speedLimitSetting) {
                        Text("Otomatis (OSM / Kendaraan)").tag(-1)
                        Text("Nonaktif").tag(0)
                        ForEach([40, 50, 60, 70, 80, 100], id: \.self) { v in
                            Text("\(v) km/j").tag(v)
                        }
                    }
                }

                Section("Peta Offline Bersama (HP & Watch GT 5)") {
                    HStack {
                        Text("Cache Tersimpan")
                        Spacer()
                        Text(String(format: "%d tile (%.1f MB)", cacheStats.count, cacheStats.sizeMB))
                            .foregroundColor(.secondary)
                    }
                    Button {
                        appState.downloadOfflineAroundMe(radiusKm: 3.5)
                    } label: {
                        Label("Unduh Area Sekitar (3.5 km)", systemImage: "arrow.down.circle")
                    }
                    Button {
                        appState.downloadOfflineAroundMe(radiusKm: 6.0)
                    } label: {
                        Label("Unduh Area Luas (6 km)", systemImage: "arrow.down.doc")
                    }
                    if let prog = appState.offlineProgressText {
                        Text(prog).font(.caption).foregroundColor(.cyan)
                    }
                    Button(role: .destructive) {
                        TileCacheService.shared.clearCache()
                        refreshStats()
                    } label: {
                        Label("Hapus Semua Cache Offline", systemImage: "trash")
                    }
                }

                Section("Tentang") {
                    LabeledContent("Versi", value: "GT5 Nav Pro 1.0.0")
                    LabeledContent("Routing", value: "Valhalla + OSRM (Rp 0)")
                    LabeledContent("Pencarian", value: "Photon + Nominatim")
                    LabeledContent("Cuaca & Elevasi", value: "Open-Meteo (Gratis)")
                    LabeledContent("Protokol Jam", value: "Wear Engine / Local v2")
                }
            }
            .navigationTitle("Pengaturan")
            .onAppear(perform: refreshStats)
        }
    }

    private func refreshStats() {
        cacheStats = TileCacheService.shared.cacheStats()
    }
}

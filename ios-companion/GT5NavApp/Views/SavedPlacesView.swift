import SwiftUI
import UniformTypeIdentifiers

struct SavedPlacesView: View {
    @EnvironmentObject var appState: AppState
    @State private var showGPXImporter = false
    @State private var exportURL: URL?
    var onSelectPlace: (SavedPlace) -> Void

    var body: some View {
        NavigationStack {
            List {
                Section("Pintasan Cepat") {
                    quickRow(label: "Rumah", icon: "house.fill", color: .green, place: appState.store.home) {
                        if let dest = appState.destinationPlace { appState.store.home = dest }
                    }
                    quickRow(label: "Kantor", icon: "building.2.fill", color: .blue, place: appState.store.work) {
                        if let dest = appState.destinationPlace { appState.store.work = dest }
                    }
                }

                Section("Favorit (\(appState.store.favorites.count))") {
                    if appState.store.favorites.isEmpty {
                        Text("Ketuk ikon ★ saat pratinjau rute untuk menyimpan lokasi favorit.")
                            .font(.caption).foregroundColor(.secondary)
                    } else {
                        ForEach(appState.store.favorites) { p in
                            Button { onSelectPlace(p) } label: {
                                VStack(alignment: .leading) {
                                    Text(p.name).font(.body.weight(.semibold)).foregroundColor(.primary)
                                    Text(p.subtitle).font(.caption).foregroundColor(.secondary).lineLimit(1)
                                }
                            }
                        }
                        .onDelete { offsets in
                            appState.store.favorites.remove(atOffsets: offsets)
                        }
                    }
                }

                Section("Rute GPX & Riwayat Perjalanan") {
                    Button {
                        showGPXImporter = true
                    } label: {
                        Label("Import File .GPX (Hiking / Touring)", systemImage: "square.and.arrow.down")
                    }

                    ForEach(appState.store.trips) { trip in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(trip.title).font(.subheadline.bold())
                                Spacer()
                                Text(String(format: "%.1f km", trip.distanceMeters / 1000))
                                    .font(.caption.bold()).foregroundColor(.cyan)
                            }
                            HStack(spacing: 10) {
                                Text(trip.mode.label)
                                Text("Rata2 \(Int(trip.avgSpeedKmh)) km/j")
                                Text("Maks \(Int(trip.maxSpeedKmh))")
                                if let hr = trip.avgHeartRate { Text("❤️ \(hr) BPM") }
                            }
                            .font(.caption2)
                            .foregroundColor(.secondary)

                            if let url = GpxService.exportGPX(trip: trip) {
                                ShareLink(item: url) {
                                    Label("Bagikan GPX", systemImage: "square.and.arrow.up")
                                        .font(.caption.bold())
                                }
                            }
                        }
                        .padding(.vertical, 3)
                    }
                }
            }
            .navigationTitle("Tersimpan & GPX")
            .fileImporter(isPresented: $showGPXImporter, allowedContentTypes: [.xml, UTType(filenameExtension: "gpx") ?? .data]) { result in
                if case .success(let url) = result {
                    appState.importGPX(url: url)
                }
            }
        }
    }

    private func quickRow(label: String, icon: String, color: Color, place: SavedPlace?, setCurrent: @escaping () -> Void) -> some View {
        HStack {
            Image(systemName: icon).foregroundColor(color)
            VStack(alignment: .leading) {
                Text(label).font(.subheadline.bold())
                Text(place?.name ?? "Belum diatur").font(.caption).foregroundColor(.secondary)
            }
            Spacer()
            if let place = place {
                Button("Pergi") { onSelectPlace(place) }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
            } else if appState.destinationPlace != nil {
                Button("Simpan Tujuan", action: setCurrent)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
        }
    }
}

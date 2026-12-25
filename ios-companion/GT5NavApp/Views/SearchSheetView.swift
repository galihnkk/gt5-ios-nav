import SwiftUI

struct SearchSheetView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss
    @State private var query = ""
    @State private var suggestions: [PlaceSuggestion] = []
    @State private var isSearching = false
    @State private var addingAsWaypoint = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Multi-waypoint manager
                if !appState.waypoints.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Titik Singgah (Waypoints)")
                            .font(.caption.bold())
                            .foregroundColor(.secondary)
                        ForEach(Array(appState.waypoints.enumerated()), id: \.element.id) { i, wp in
                            HStack {
                                Image(systemName: "mappin.circle.fill").foregroundColor(.orange)
                                Text("\(i + 1). \(wp.name)").font(.subheadline)
                                Spacer()
                                Button {
                                    appState.removeWaypoint(at: IndexSet(integer: i))
                                } label: {
                                    Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                                }
                            }
                        }
                    }
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground))
                }

                Toggle("Tambah sebagai titik singgah (via)", isOn: $addingAsWaypoint)
                    .font(.subheadline)
                    .padding(.horizontal)
                    .padding(.vertical, 8)

                List {
                    if isSearching {
                        HStack {
                            ProgressView()
                            Text("Mencari di Photon / OSM...").foregroundColor(.secondary)
                        }
                    }

                    ForEach(suggestions) { s in
                        Button {
                            let place = SavedPlace(name: s.name, subtitle: s.subtitle, coordinate: s.coordinate)
                            if addingAsWaypoint {
                                appState.addWaypoint(place)
                            } else {
                                appState.selectDestination(place)
                            }
                            dismiss()
                        } label: {
                            HStack {
                                Image(systemName: addingAsWaypoint ? "plus.circle.fill" : "mappin.and.ellipse")
                                    .foregroundColor(addingAsWaypoint ? .orange : .cyan)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(s.name).font(.body.weight(.semibold)).foregroundColor(.primary)
                                    Text(s.subtitle).font(.caption).foregroundColor(.secondary).lineLimit(2)
                                }
                                Spacer()
                                if let d = s.distanceMeters {
                                    Text(d >= 1000 ? String(format: "%.1f km", d / 1000) : "\(Int(d)) m")
                                        .font(.caption.monospacedDigit())
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                    }

                    if query.isEmpty && !appState.store.recents.isEmpty {
                        Section("Terakhir Dicari") {
                            ForEach(appState.store.recents.prefix(6)) { p in
                                Button {
                                    if addingAsWaypoint { appState.addWaypoint(p) }
                                    else { appState.selectDestination(p) }
                                    dismiss()
                                } label: {
                                    Label(p.name, systemImage: "clock.arrow.circlepath")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Cari Tujuan")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: "Ketik nama tempat, jalan, atau kota...")
            .onChange(of: query) { newValue in
                Task {
                    let q = newValue.trimmingCharacters(in: .whitespaces)
                    guard q.count >= 2 else { suggestions = []; return }
                    isSearching = true
                    try? await Task.sleep(nanoseconds: 250_000_000)
                    guard q == query.trimmingCharacters(in: .whitespaces) else { return }
                    suggestions = await OsmRouterService.searchSuggestions(query: q, bias: appState.userCoordinate)
                    isSearching = false
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Tutup") { dismiss() }
                }
            }
        }
    }
}

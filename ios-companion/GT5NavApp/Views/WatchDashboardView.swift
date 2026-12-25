import SwiftUI

struct WatchDashboardView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    // Live circular 466x466 Watch GT 5 mirror preview
                    ZStack {
                        Circle()
                            .fill(Color.black)
                            .frame(width: 266, height: 266)
                            .shadow(color: .cyan.opacity(0.22), radius: 18)

                        if let img = appState.watchMapPreview {
                            Image(uiImage: img)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: 248, height: 248)
                                .clipShape(Circle())
                        } else {
                            Circle()
                                .fill(Color(red: 0.04, green: 0.07, blue: 0.11))
                                .frame(width: 248, height: 248)
                        }

                        // Curved HUD simulation overlay
                        VStack {
                            VStack(spacing: 2) {
                                Text(appState.isNavigating ? formatDist(appState.currentPayload.distanceToTurn) : "Siap")
                                    .font(.headline.bold())
                                    .foregroundColor(.white)
                                Text(appState.currentPayload.nextStreet.isEmpty ? "Huawei Watch GT 5" : appState.currentPayload.nextStreet)
                                    .font(.caption2)
                                    .foregroundColor(Color(white: 0.8))
                                    .lineLimit(1)
                            }
                            .padding(.top, 18)
                            .padding(.horizontal, 40)

                            Spacer()

                            HStack(spacing: 12) {
                                Text(appState.isNavigating ? formatEta(appState.currentPayload.etaSeconds) : "--")
                                    .foregroundColor(.cyan)
                                Text("\(appState.currentPayload.speedKmh) km/j")
                                    .foregroundColor(appState.currentPayload.overspeed ? .red : .yellow)
                            }
                            .font(.caption.bold())
                            .padding(.bottom, 18)
                        }
                        .frame(width: 248, height: 248)
                        .clipShape(Circle())

                        Circle()
                            .stroke(appState.currentPayload.overspeed ? Color.red : Color(white: 0.3), lineWidth: 6)
                            .frame(width: 254, height: 254)
                    }

                    // Connection Status Card
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Circle()
                                .fill(appState.watchBridge.isConnected ? Color.green : Color.orange)
                                .frame(width: 10, height: 10)
                            Text(appState.watchBridge.statusText)
                                .font(.subheadline.bold())
                            Spacer()
                            Text("v2")
                                .font(.caption2.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(Color.cyan.opacity(0.2)))
                        }

                        Divider()

                        HStack {
                            statMini(title: "Zoom Jam", value: "\(appState.watchZoom)x")
                            statMini(title: "Map Seq", value: "#\(appState.watchBridge.lastMapSeqSent)")
                            statMini(title: "Detak Jantung", value: appState.watchBridge.lastWatchHeartRate.map { "\($0) BPM" } ?? "--")
                        }

                        if appState.store.transportKind == .localBridge {
                            Text("Endpoint lokal: http://127.0.0.1:8765/nav  •  /map.png  •  POST /command")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 18).fill(Color(.secondarySystemGroupedBackground)))

                    // Transport Mode Selector
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Mode Koneksi Watch GT 5").font(.headline)
                        ForEach(WatchTransportKind.allCases) { kind in
                            Button {
                                appState.store.transportKind = kind
                                appState.applyTransportSettings()
                            } label: {
                                HStack(alignment: .top, spacing: 12) {
                                    Image(systemName: appState.store.transportKind == kind ? "checkmark.circle.fill" : "circle")
                                        .foregroundColor(appState.store.transportKind == kind ? .cyan : .secondary)
                                        .font(.title3)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(kind.label).font(.subheadline.bold()).foregroundColor(.primary)
                                        Text(kind.detail).font(.caption).foregroundColor(.secondary)
                                    }
                                    Spacer()
                                }
                                .padding(12)
                                .background(RoundedRectangle(cornerRadius: 14).fill(Color(.tertiarySystemGroupedBackground)))
                            }
                        }
                    }
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 18).fill(Color(.secondarySystemGroupedBackground)))
                }
                .padding()
            }
            .navigationTitle("Huawei Watch GT 5")
        }
    }

    private func statMini(title: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.subheadline.bold())
            Text(title).font(.caption2).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func formatDist(_ m: Double) -> String {
        m >= 1000 ? String(format: "%.1f km", m / 1000) : "\(Int(m.rounded())) m"
    }

    private func formatEta(_ s: Double) -> String {
        let mins = max(1, Int((s / 60).rounded()))
        return mins >= 60 ? "\(mins / 60)j \(mins % 60)m" : "\(mins) mnt"
    }
}

import SwiftUI

struct RoutePreviewSheet: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Destination Header + Favorite toggle
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(appState.destinationPlace?.name ?? "Tujuan")
                        .font(.headline)
                        .lineLimit(1)
                    if let sub = appState.destinationPlace?.subtitle, !sub.isEmpty {
                        Text(sub)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer()
                if let dest = appState.destinationPlace {
                    Button {
                        appState.store.toggleFavorite(dest)
                    } label: {
                        Image(systemName: appState.store.isFavorite(dest.name) ? "star.fill" : "star")
                            .font(.title3)
                            .foregroundColor(.yellow)
                    }
                }
                Button {
                    appState.candidateRoutes = []
                    appState.destinationPlace = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .foregroundColor(.secondary)
                }
            }

            // Vehicle Mode Picker
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(VehicleMode.allCases) { mode in
                        Button {
                            appState.selectedMode = mode
                            Task { await appState.calculateRoutes() }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: mode.sfSymbol)
                                Text(mode.shortLabel)
                            }
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(
                                Capsule().fill(appState.selectedMode == mode ? Color.cyan : Color(.tertiarySystemFill))
                            )
                            .foregroundColor(appState.selectedMode == mode ? .black : .primary)
                        }
                    }
                }
            }

            // Alternate Routes Selector
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(appState.candidateRoutes.enumerated()), id: \.element.id) { idx, r in
                        Button {
                            appState.selectedRouteIndex = idx
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 4) {
                                    Text(r.summaryLabel).font(.caption.bold())
                                    if r.hasTolls {
                                        Text("TOL").font(.system(size: 9, weight: .black))
                                            .padding(.horizontal, 4)
                                            .background(Capsule().fill(Color.orange.opacity(0.3)))
                                    }
                                }
                                Text("\(formatEta(r.totalDurationSeconds)) • \(String(format: "%.1f km", r.totalDistanceMeters / 1000))")
                                    .font(.caption2)
                                if r.totalClimbMeters > 0 {
                                    Text("↗ +\(Int(r.totalClimbMeters)) m • \(r.engineUsed)")
                                        .font(.system(size: 10))
                                        .foregroundColor(.secondary)
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(idx == appState.selectedRouteIndex ? Color.cyan.opacity(0.2) : Color(.tertiarySystemFill))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(idx == appState.selectedRouteIndex ? Color.cyan : Color.clear, lineWidth: 1.5)
                            )
                        }
                        .foregroundColor(.primary)
                    }
                }
            }

            if let prog = appState.offlineProgressText {
                Text(prog).font(.caption2).foregroundColor(.cyan)
            }

            // Weather warning strip
            if let w = appState.weatherInfo, w.isRainAlert {
                HStack(spacing: 6) {
                    Image(systemName: "cloud.rain.fill").foregroundColor(.cyan)
                    Text("Potensi hujan \(w.rainProbPct)% di tujuan (\(Int(w.tempC.rounded()))°C, angin \(Int(w.windKmh)) km/j)")
                        .font(.caption)
                }
            }

            // Action buttons
            HStack(spacing: 10) {
                Button {
                    appState.downloadOfflineAlongRoute()
                } label: {
                    Label(appState.isDownloadingOffline ? "Unduh..." : "Offline", systemImage: "arrow.down.circle.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Color(.tertiarySystemFill)))
                }
                .foregroundColor(.primary)

                Button {
                    appState.startNavigation(simulate: true)
                } label: {
                    Label("Simulasi", systemImage: "play.fill")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Color.orange.opacity(0.25)))
                }
                .foregroundColor(.orange)

                Button {
                    appState.startNavigation(simulate: false)
                } label: {
                    Label("Mulai", systemImage: "location.north.fill")
                        .font(.subheadline.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Color(red: 0.0, green: 0.90, blue: 0.46)))
                }
                .foregroundColor(.black)
            }
        }
        .padding(14)
        .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: 22))
        .shadow(radius: 10)
    }

    private func formatEta(_ sec: Double) -> String {
        let mins = max(1, Int((sec / 60).rounded()))
        if mins >= 60 { return "\(mins / 60)j \(mins % 60)m" }
        return "\(mins) mnt"
    }
}

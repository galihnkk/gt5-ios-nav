import SwiftUI

struct ActiveNavHUDView: View {
    @EnvironmentObject var appState: AppState

    var p: WatchNavPayload { appState.currentPayload }

    var body: some View {
        VStack(spacing: 8) {
            // Top turn-by-turn banner
            HStack(spacing: 12) {
                Image(systemName: symbol(for: p.maneuver))
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(p.overspeed ? .red : Color(red: 0.0, green: 1.0, blue: 0.53))
                    .frame(width: 48, height: 48)

                VStack(alignment: .leading, spacing: 2) {
                    Text(formatDist(p.distanceToTurn))
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Text(p.nextStreet.isEmpty ? "Ikuti rute" : p.nextStreet)
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(Color(white: 0.85))
                        .lineLimit(1)
                    if !p.nextManeuver.isEmpty {
                        Text("Lalu: \(p.nextManeuver.replacingOccurrences(of: "-", with: " ").capitalized)")
                            .font(.caption2.bold())
                            .foregroundColor(.cyan)
                    }
                }
                Spacer()

                if p.speedLimit > 0 {
                    Text("\(p.speedLimit)")
                        .font(.system(size: 18, weight: .black))
                        .foregroundColor(p.overspeed ? .red : .black)
                        .frame(width: 46, height: 46)
                        .background(Circle().fill(p.overspeed ? Color.red.opacity(0.15) : Color.white))
                        .overlay(Circle().stroke(Color.red, lineWidth: 4.5))
                }
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(p.overspeed ? Color(red: 0.35, green: 0.05, blue: 0.05).opacity(0.95) : Color(red: 0.04, green: 0.07, blue: 0.11).opacity(0.94))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .stroke(p.overspeed ? Color.red : Color.cyan.opacity(0.4), lineWidth: 1.5)
            )

            // Bottom quick telemetry strip
            HStack(spacing: 10) {
                telemetryPill(val: formatEta(p.etaSeconds), lbl: "ETA", color: .cyan)
                telemetryPill(val: formatDist(p.totalDistance), lbl: "Sisa", color: .white)
                telemetryPill(val: "\(p.speedKmh) km/j", lbl: p.arrivalTime.isEmpty ? "Laju" : "Tiba \(p.arrivalTime)",
                              color: p.overspeed ? .red : .yellow)

                Button {
                    appState.triggerReroute()
                } label: {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.headline)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Color(.systemGray5)))
                }

                Button {
                    appState.stopNavigation(saveTrip: true)
                } label: {
                    Image(systemName: "xmark")
                        .font(.headline.bold())
                        .foregroundColor(.white)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Color.red))
                }
            }
            .padding(10)
            .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: 18))
        }
    }

    private func telemetryPill(val: String, lbl: String, color: Color) -> some View {
        VStack(spacing: 1) {
            Text(val).font(.subheadline.bold()).foregroundColor(color).lineLimit(1)
            Text(lbl).font(.caption2).foregroundColor(.secondary).lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }

    private func symbol(for maneuver: String) -> String {
        switch maneuver {
        case "turn-left", "keep-left": return "arrow.turn.up.left"
        case "turn-right", "keep-right": return "arrow.turn.up.right"
        case "sharp-left": return "arrow.uturn.left"
        case "sharp-right": return "arrow.uturn.right"
        case "slight-left": return "arrow.up.left"
        case "slight-right": return "arrow.up.right"
        case "uturn": return "arrow.uturn.down"
        case "roundabout": return "arrow.triangle.2.circlepath"
        case "arrive": return "flag.checkered"
        default: return "arrow.up"
        }
    }

    private func formatDist(_ m: Double) -> String {
        m >= 1000 ? String(format: "%.1f km", m / 1000) : "\(Int(m.rounded())) m"
    }

    private func formatEta(_ s: Double) -> String {
        let mins = max(1, Int((s / 60).rounded()))
        return mins >= 60 ? "\(mins / 60)j \(mins % 60)m" : "\(mins) mnt"
    }
}

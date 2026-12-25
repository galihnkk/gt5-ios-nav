import SwiftUI
import WidgetKit
import ActivityKit

@main
struct GT5NavWidgetBundle: WidgetBundle {
    var body: some Widget {
        GT5NavLiveActivity()
    }
}

struct GT5NavLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: GT5NavAttributes.self) { context in
            // Lock Screen / Notification Banner HUD
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14)
                        .fill(context.state.overspeed ? Color.red.opacity(0.25) : Color(red: 0.0, green: 0.9, blue: 1.0).opacity(0.18))
                        .frame(width: 54, height: 54)
                    Image(systemName: symbol(for: context.state.maneuver))
                        .font(.system(size: 26, weight: .bold))
                        .foregroundColor(context.state.overspeed ? .red : Color(red: 0.0, green: 1.0, blue: 0.53))
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(formatDist(context.state.distanceToTurnMeters))
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                        if context.state.speedLimitKmh > 0 {
                            Text("\(context.state.speedLimitKmh)")
                                .font(.system(size: 11, weight: .black))
                                .foregroundColor(context.state.overspeed ? .red : .black)
                                .frame(width: 24, height: 24)
                                .background(Circle().fill(Color.white))
                                .overlay(Circle().stroke(Color.red, lineWidth: 2.5))
                        }
                        Spacer()
                        Image(systemName: "applewatch")
                            .font(.caption)
                            .foregroundColor(context.state.watchConnected ? Color(red: 0.0, green: 1.0, blue: 0.53) : .gray)
                    }
                    Text(context.state.streetName.isEmpty ? context.attributes.destinationName : context.state.streetName)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(Color(white: 0.8))
                        .lineLimit(1)
                    HStack(spacing: 10) {
                        Text(context.state.etaText)
                            .foregroundColor(Color(red: 0.0, green: 0.9, blue: 1.0))
                        Text("•")
                            .foregroundColor(.gray)
                        Text(context.state.remainingDistText)
                            .foregroundColor(.white)
                        Text("•")
                            .foregroundColor(.gray)
                        Text("\(context.state.speedKmh) km/j")
                            .foregroundColor(context.state.overspeed ? .red : .yellow)
                        if context.state.rainAlert {
                            Image(systemName: "cloud.rain.fill")
                                .foregroundColor(.cyan)
                        }
                    }
                    .font(.system(size: 12, weight: .semibold))
                }
            }
            .padding(14)
            .activityBackgroundTint(Color(red: 0.04, green: 0.07, blue: 0.11))
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: symbol(for: context.state.maneuver))
                        .font(.title2.bold())
                        .foregroundColor(context.state.overspeed ? .red : Color(red: 0.0, green: 1.0, blue: 0.53))
                        .padding(.leading, 6)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(formatDist(context.state.distanceToTurnMeters))
                            .font(.headline.bold())
                            .foregroundColor(.white)
                        Text(context.state.streetName)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(context.state.etaText)
                            .font(.subheadline.bold())
                            .foregroundColor(.cyan)
                        Text("\(context.state.speedKmh) km/j")
                            .font(.caption2.bold())
                            .foregroundColor(context.state.overspeed ? .red : .yellow)
                    }
                    .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Label(context.state.vehicle, systemImage: "location.north.fill")
                        Spacer()
                        Text(context.state.remainingDistText)
                        if let t = context.state.tempC {
                            Spacer()
                            Label("\(t)°C", systemImage: context.state.rainAlert ? "cloud.rain.fill" : "sun.max.fill")
                                .foregroundColor(context.state.rainAlert ? .cyan : .secondary)
                        }
                        if !context.state.arrivalTime.isEmpty {
                            Spacer()
                            Text("Tiba \(context.state.arrivalTime)")
                        }
                    }
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 6)
                }
            } compactLeading: {
                Image(systemName: symbol(for: context.state.maneuver))
                    .foregroundColor(context.state.overspeed ? .red : Color(red: 0.0, green: 1.0, blue: 0.53))
            } compactTrailing: {
                Text(formatDist(context.state.distanceToTurnMeters))
                    .font(.caption2.bold())
                    .foregroundColor(context.state.overspeed ? .red : .white)
            } minimal: {
                Image(systemName: symbol(for: context.state.maneuver))
                    .foregroundColor(context.state.overspeed ? .red : .cyan)
            }
        }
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
        if m >= 1000 { return String(format: "%.1f km", m / 1000) }
        return "\(Int(m.rounded())) m"
    }
}

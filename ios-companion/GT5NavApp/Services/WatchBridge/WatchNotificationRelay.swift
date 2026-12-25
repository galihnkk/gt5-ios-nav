import Foundation
import UserNotifications

/// Zero-install fallback: pushes crisp turn-by-turn & overspeed alerts as high-priority iOS notifications
/// so Huawei Health forwards them directly to Watch GT 5 (works even without sideloading the watch app!).
public final class WatchNotificationRelay {
    private var authorized = false
    private var lastStepKey = ""
    private var lastOverspeedAt = Date.distantPast
    private let notifId = "gt5nav_turn_alert"

    public init() {}

    public func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] ok, _ in
            self?.authorized = ok
        }
    }

    public func sendTurnNotificationIfNeeded(payload: WatchNavPayload) {
        guard authorized, payload.active else { return }

        if payload.overspeed && payload.speedLimit > 0 &&
            Date().timeIntervalSince(lastOverspeedAt) > 20 {
            lastOverspeedAt = Date()
            post(
                title: "🚨 Melebihi Batas \(payload.speedLimit) km/j",
                body: "Kecepatan saat ini \(payload.speedKmh) km/j • Kurangi kecepatan!"
            )
            return
        }

        let stepKey = "\(payload.maneuver)|\(payload.nextStreet)"
        let distBucket: String
        if payload.maneuver == "arrive" && payload.distanceToTurn <= 40 {
            distBucket = "arrive"
        } else if payload.distanceToTurn <= 40 {
            distBucket = "now"
        } else if payload.distanceToTurn <= 160 {
            distBucket = "150"
        } else {
            return
        }

        let alertKey = "\(stepKey)|\(distBucket)"
        guard alertKey != lastStepKey else { return }
        lastStepKey = alertKey

        let arrow = arrowEmoji(payload.maneuver)
        let distStr = payload.distanceToTurn >= 1000
            ? String(format: "%.1f km", payload.distanceToTurn / 1000)
            : "\(Int(payload.distanceToTurn.rounded())) m"
        let action = OsmRouterService.buildIndonesianInstruction(maneuver: payload.maneuver, street: payload.nextStreet)
        let title = distBucket == "arrive" ? "🏁 Tiba di Tujuan" : "\(arrow) \(distStr) • \(action)"
        let body = "ETA \(formatEta(payload.etaSeconds)) • \(payload.speedKmh) km/j" + (payload.rainAlert ? " • 🌧 Hujan \(payload.rainProb)%" : "")
        post(title: title, body: body)
    }

    private func post(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.interruptionLevel = .timeSensitive
        let req = UNNotificationRequest(identifier: notifId, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(req)
    }

    private func arrowEmoji(_ m: String) -> String {
        switch m {
        case "turn-left", "sharp-left", "keep-left": return "⬅️"
        case "turn-right", "sharp-right", "keep-right": return "➡️"
        case "slight-left": return "↖️"
        case "slight-right": return "↗️"
        case "uturn": return "↩️"
        case "roundabout": return "🔄"
        case "arrive": return "🏁"
        default: return "⬆️"
        }
    }

    private func formatEta(_ sec: Double) -> String {
        let mins = max(1, Int((sec / 60).rounded()))
        if mins >= 60 { return "\(mins / 60)j \(mins % 60)m" }
        return "\(mins) mnt"
    }
}

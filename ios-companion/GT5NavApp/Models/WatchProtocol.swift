import Foundation

/// Exact v2 JSON payload exchanged between iPhone Companion and Huawei Watch GT 5 (watch-gt5).
/// See PROTOCOL.md for full specification.
public struct WatchNavPayload: Codable, Equatable {
    public var v: Int = 2
    public var active: Bool
    public var rerouting: Bool
    public var maneuver: String
    public var nextManeuver: String
    public var nextManeuverDist: Double
    public var distanceToTurn: Double
    public var totalDistance: Double
    public var tripDistance: Double
    public var etaSeconds: Double
    public var elapsedSeconds: Double
    public var arrivalTime: String
    public var speedKmh: Int
    public var avgSpeedKmh: Int
    public var maxSpeedKmh: Int
    public var speedLimit: Int
    public var overspeed: Bool
    public var streetName: String
    public var nextStreet: String
    public var destination: String
    public var vehicle: String
    public var laneHint: String
    public var heading: Double
    public var altitude: Double?
    public var slopePct: Double
    public var totalClimb: Double
    public var tempC: Int?
    public var rainProb: Int
    public var rainAlert: Bool
    public var weatherCode: Int
    public var darkMode: Bool
    public var muted: Bool
    public var zoom: Int
    public var mapSeq: Int
    public var waypointsLeft: Int
    public var routePoints: [[Int]]

    public static func idle(darkMode: Bool = true, muted: Bool = false, zoom: Int = 16, vehicle: String = "Motor") -> WatchNavPayload {
        WatchNavPayload(
            active: false,
            rerouting: false,
            maneuver: "idle",
            nextManeuver: "",
            nextManeuverDist: 0,
            distanceToTurn: 0,
            totalDistance: 0,
            tripDistance: 0,
            etaSeconds: 0,
            elapsedSeconds: 0,
            arrivalTime: "",
            speedKmh: 0,
            avgSpeedKmh: 0,
            maxSpeedKmh: 0,
            speedLimit: 0,
            overspeed: false,
            streetName: "",
            nextStreet: "",
            destination: "",
            vehicle: vehicle,
            laneHint: "",
            heading: 0,
            altitude: nil,
            slopePct: 0,
            totalClimb: 0,
            tempC: nil,
            rainProb: 0,
            rainAlert: false,
            weatherCode: 0,
            darkMode: darkMode,
            muted: muted,
            zoom: zoom,
            mapSeq: 0,
            waypointsLeft: 0,
            routePoints: []
        )
    }

    public func toJSONData() -> Data? {
        try? JSONEncoder().encode(self)
    }

    public func toJSONString() -> String {
        guard let data = toJSONData(), let str = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return str
    }
}

/// Incoming command sent from Huawei Watch GT 5 back to iPhone.
public struct WatchCommand: Codable {
    public var v: Int?
    public var cmd: String
    public var ts: Double?
    public var zoom: Int?
    public var mapSeq: Int?
    public var darkMode: Bool?
    public var muted: Bool?
    public var hr: Int?
    public var alt: Double?
}

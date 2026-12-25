import Foundation
import ActivityKit

public struct GT5NavAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public var maneuver: String
        public var distanceToTurnMeters: Double
        public var streetName: String
        public var etaText: String
        public var remainingDistText: String
        public var speedKmh: Int
        public var speedLimitKmh: Int
        public var overspeed: Bool
        public var arrivalTime: String
        public var vehicle: String
        public var rainAlert: Bool
        public var tempC: Int?
        public var watchConnected: Bool

        public init(
            maneuver: String,
            distanceToTurnMeters: Double,
            streetName: String,
            etaText: String,
            remainingDistText: String,
            speedKmh: Int,
            speedLimitKmh: Int,
            overspeed: Bool,
            arrivalTime: String,
            vehicle: String,
            rainAlert: Bool,
            tempC: Int?,
            watchConnected: Bool
        ) {
            self.maneuver = maneuver
            self.distanceToTurnMeters = distanceToTurnMeters
            self.streetName = streetName
            self.etaText = etaText
            self.remainingDistText = remainingDistText
            self.speedKmh = speedKmh
            self.speedLimitKmh = speedLimitKmh
            self.overspeed = overspeed
            self.arrivalTime = arrivalTime
            self.vehicle = vehicle
            self.rainAlert = rainAlert
            self.tempC = tempC
            self.watchConnected = watchConnected
        }
    }

    public var destinationName: String

    public init(destinationName: String) {
        self.destinationName = destinationName
    }
}

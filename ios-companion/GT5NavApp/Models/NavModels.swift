import Foundation
import CoreLocation

public enum VehicleMode: String, CaseIterable, Codable, Identifiable {
    case motorcycle
    case car
    case bicycle
    case walk
    case bus

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .motorcycle: return "Motor"
        case .car: return "Mobil"
        case .bicycle: return "Sepeda"
        case .walk: return "Jalan Kaki"
        case .bus: return "Bus"
        }
    }

    public var shortLabel: String {
        switch self {
        case .motorcycle: return "Motor"
        case .car: return "Mobil"
        case .bicycle: return "Sepeda"
        case .walk: return "Jalan"
        case .bus: return "Bus"
        }
    }

    public var sfSymbol: String {
        switch self {
        case .motorcycle: return "bicycle"
        case .car: return "car.fill"
        case .bicycle: return "figure.outdoor.cycle"
        case .walk: return "figure.walk"
        case .bus: return "bus.fill"
        }
    }

    public var valhallaCosting: String {
        switch self {
        case .motorcycle: return "motor_scooter"
        case .car: return "auto"
        case .bicycle: return "bicycle"
        case .walk: return "pedestrian"
        case .bus: return "bus"
        }
    }

    public var osrmProfile: String {
        switch self {
        case .motorcycle, .car, .bus: return "driving"
        case .bicycle: return "bike"
        case .walk: return "foot"
        }
    }

    public var defaultSpeedLimitKmh: Int {
        switch self {
        case .motorcycle: return 60
        case .car: return 80
        case .bicycle: return 30
        case .walk: return 10
        case .bus: return 60
        }
    }
}

public struct GeoCoordinate: Codable, Equatable, Hashable {
    public var latitude: Double
    public var longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }

    public init(_ cl: CLLocationCoordinate2D) {
        self.latitude = cl.latitude
        self.longitude = cl.longitude
    }

    public var clCoordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    public var clLocation: CLLocation {
        CLLocation(latitude: latitude, longitude: longitude)
    }

    public func distance(to other: GeoCoordinate) -> CLLocationDistance {
        clLocation.distance(from: other.clLocation)
    }
}

public struct SavedPlace: Codable, Identifiable, Equatable {
    public var id: UUID
    public var name: String
    public var subtitle: String
    public var coordinate: GeoCoordinate
    public var category: PlaceCategory
    public var savedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        subtitle: String,
        coordinate: GeoCoordinate,
        category: PlaceCategory = .favorite,
        savedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.coordinate = coordinate
        self.category = category
        self.savedAt = savedAt
    }

    public enum PlaceCategory: String, Codable {
        case home
        case work
        case favorite
        case recent
        case waypoint
    }
}

public struct PlaceSuggestion: Identifiable, Equatable {
    public let id = UUID()
    public let name: String
    public let subtitle: String
    public let coordinate: GeoCoordinate
    public let distanceMeters: Double?
}

public struct NavStep: Codable, Identifiable, Equatable {
    public var id: Int
    public var maneuver: String
    public var streetName: String
    public var instruction: String
    public var coordinate: GeoCoordinate
    public var shapeIndex: Int
    public var distanceMeters: Double
    public var durationSeconds: Double
    public var speedLimitKmh: Int?
    public var laneHint: String?
}

public struct RouteResult: Codable, Identifiable, Equatable {
    public var id: UUID = UUID()
    public var mode: VehicleMode
    public var geometry: [GeoCoordinate]
    public var elevations: [Double]
    public var cumulativeMeters: [Double]
    public var steps: [NavStep]
    public var totalDistanceMeters: Double
    public var totalDurationSeconds: Double
    public var totalClimbMeters: Double
    public var summaryLabel: String
    public var engineUsed: String
    public var hasTolls: Bool
}

public struct WeatherInfo: Codable, Equatable {
    public var tempC: Double
    public var rainProbPct: Int
    public var windKmh: Double
    public var weatherCode: Int
    public var updatedAt: Date

    public var isRainAlert: Bool { rainProbPct >= 50 }

    public var conditionLabel: String {
        switch weatherCode {
        case 0: return "Cerah"
        case 1, 2: return "Cerah Berawan"
        case 3: return "Berawan"
        case 45, 48: return "Berkabut"
        case 51, 53, 55: return "Gerimis"
        case 61, 63, 65: return "Hujan"
        case 80, 81, 82: return "Hujan Lokal"
        case 95, 96, 99: return "Badai Petir"
        default: return rainProbPct >= 50 ? "Potensi Hujan" : "Berawan"
        }
    }

    public var sfSymbol: String {
        switch weatherCode {
        case 0: return "sun.max.fill"
        case 1, 2: return "cloud.sun.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51...67, 80...82: return "cloud.rain.fill"
        case 95...99: return "cloud.bolt.rain.fill"
        default: return "cloud.fill"
        }
    }
}

public struct RecordedTrip: Codable, Identifiable {
    public var id: UUID = UUID()
    public var title: String
    public var mode: VehicleMode
    public var startedAt: Date
    public var endedAt: Date
    public var distanceMeters: Double
    public var durationSeconds: Double
    public var avgSpeedKmh: Double
    public var maxSpeedKmh: Double
    public var totalClimbMeters: Double
    public var avgHeartRate: Int?
    public var trackPoints: [TrackPoint]

    public struct TrackPoint: Codable {
        public var lat: Double
        public var lon: Double
        public var ele: Double?
        public var ts: TimeInterval
        public var hr: Int?
    }
}

public enum WatchTransportKind: String, CaseIterable, Codable, Identifiable {
    case wearEngine = "wearengine"
    case localBridge = "local_bridge"
    case notificationOnly = "notification_only"

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .wearEngine: return "Huawei Wear Engine SDK"
        case .localBridge: return "Local Bridge / HuaSideload"
        case .notificationOnly: return "Notifikasi Huawei Health"
        }
    }

    public var detail: String {
        switch self {
        case .wearEngine:
            return "Peta live + P2P 2 arah resmi via Huawei Wear Engine iOS SDK (membutuhkan approval AppGallery Connect)."
        case .localBridge:
            return "Server HTTP lokal (127.0.0.1:8765) untuk Simulator HTML5, DevEco, atau bridge BLE HuaSideload tanpa Android."
        case .notificationOnly:
            return "Langsung jalan tanpa install aplikasi di jam — kirim instruksi belokan & batas kecepatan lewat notifikasi Huawei Health."
        }
    }
}

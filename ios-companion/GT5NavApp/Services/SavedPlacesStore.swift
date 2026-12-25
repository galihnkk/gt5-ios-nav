import Foundation

/// Persists Home, Work, Favorites, Recent searches, Recorded Trips, and user preferences.
public final class SavedPlacesStore: ObservableObject {
    public static let shared = SavedPlacesStore()

    @Published public var home: SavedPlace? { didSet { save(home, key: Keys.home) } }
    @Published public var work: SavedPlace? { didSet { save(work, key: Keys.work) } }
    @Published public var favorites: [SavedPlace] = [] { didSet { save(favorites, key: Keys.favorites) } }
    @Published public var recents: [SavedPlace] = [] { didSet { save(recents, key: Keys.recents) } }
    @Published public var trips: [RecordedTrip] = [] { didSet { save(trips, key: Keys.trips) } }

    // Settings
    @Published public var darkMode: Bool { didSet { defaults.set(darkMode, forKey: Keys.darkMode) } }
    @Published public var voiceMuted: Bool { didSet { defaults.set(voiceMuted, forKey: Keys.voiceMuted) } }
    /// -1 = Auto OSM/vehicle default, 0 = Off, >0 = manual fixed km/h
    @Published public var speedLimitSetting: Int { didSet { defaults.set(speedLimitSetting, forKey: Keys.speedLimit) } }
    @Published public var avoidTolls: Bool { didSet { defaults.set(avoidTolls, forKey: Keys.avoidTolls) } }
    @Published public var avoidFerries: Bool { didSet { defaults.set(avoidFerries, forKey: Keys.avoidFerries) } }
    @Published public var avoidHighways: Bool { didSet { defaults.set(avoidHighways, forKey: Keys.avoidHighways) } }
    @Published public var transportKind: WatchTransportKind { didSet { defaults.set(transportKind.rawValue, forKey: Keys.transport) } }
    @Published public var healthNotifRelayEnabled: Bool { didSet { defaults.set(healthNotifRelayEnabled, forKey: Keys.notifRelay) } }

    private let defaults = UserDefaults.standard

    private enum Keys {
        static let home = "gt5_home"
        static let work = "gt5_work"
        static let favorites = "gt5_favorites"
        static let recents = "gt5_recents"
        static let trips = "gt5_trips"
        static let darkMode = "gt5_dark_mode"
        static let voiceMuted = "gt5_voice_muted"
        static let speedLimit = "gt5_speed_limit"
        static let avoidTolls = "gt5_avoid_tolls"
        static let avoidFerries = "gt5_avoid_ferries"
        static let avoidHighways = "gt5_avoid_highways"
        static let transport = "gt5_transport"
        static let notifRelay = "gt5_notif_relay"
    }

    private init() {
        darkMode = defaults.object(forKey: Keys.darkMode) as? Bool ?? true
        voiceMuted = defaults.bool(forKey: Keys.voiceMuted)
        speedLimitSetting = defaults.object(forKey: Keys.speedLimit) as? Int ?? -1
        avoidTolls = defaults.object(forKey: Keys.avoidTolls) as? Bool ?? true
        avoidFerries = defaults.bool(forKey: Keys.avoidFerries)
        avoidHighways = defaults.bool(forKey: Keys.avoidHighways)
        let tRaw = defaults.string(forKey: Keys.transport) ?? WatchTransportKind.localBridge.rawValue
        transportKind = WatchTransportKind(rawValue: tRaw) ?? .localBridge
        healthNotifRelayEnabled = defaults.object(forKey: Keys.notifRelay) as? Bool ?? true

        home = load(SavedPlace.self, key: Keys.home)
        work = load(SavedPlace.self, key: Keys.work)
        favorites = load([SavedPlace].self, key: Keys.favorites) ?? []
        recents = load([SavedPlace].self, key: Keys.recents) ?? []
        trips = load([RecordedTrip].self, key: Keys.trips) ?? []
    }

    public func isFavorite(_ name: String) -> Bool {
        favorites.contains { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }

    public func toggleFavorite(_ place: SavedPlace) {
        if let idx = favorites.firstIndex(where: { $0.name.caseInsensitiveCompare(place.name) == .orderedSame }) {
            favorites.remove(at: idx)
        } else {
            var p = place
            p.category = .favorite
            p.savedAt = Date()
            favorites.insert(p, at: 0)
            if favorites.count > 50 { favorites = Array(favorites.prefix(50)) }
        }
    }

    public func addRecent(_ place: SavedPlace) {
        recents.removeAll { $0.name.caseInsensitiveCompare(place.name) == .orderedSame }
        var p = place
        p.category = .recent
        p.savedAt = Date()
        recents.insert(p, at: 0)
        if recents.count > 20 { recents = Array(recents.prefix(20)) }
    }

    public func addTrip(_ trip: RecordedTrip) {
        trips.insert(trip, at: 0)
        if trips.count > 40 { trips = Array(trips.prefix(40)) }
    }

    private func save<T: Encodable>(_ value: T?, key: String) {
        guard let value = value else {
            defaults.removeObject(forKey: key)
            return
        }
        if let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: key)
        }
    }

    private func load<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}

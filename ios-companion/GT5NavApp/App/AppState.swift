import Foundation
import CoreLocation
import SwiftUI
import Combine

@MainActor
public final class AppState: NSObject, ObservableObject, CLLocationManagerDelegate {
    // Location & Navigation
    @Published public var userCoordinate: GeoCoordinate = GeoCoordinate(latitude: -6.175392, longitude: 106.827153) // Monas Jakarta default
    @Published public var headingDeg: Double = 0
    @Published public var speedKmh: Int = 0
    @Published public var altitudeMeters: Double = 8
    @Published public var gpsAuthorized: Bool = false

    // Routing & Search
    @Published public var selectedMode: VehicleMode = .motorcycle
    @Published public var destinationPlace: SavedPlace?
    @Published public var waypoints: [SavedPlace] = []
    @Published public var candidateRoutes: [RouteResult] = []
    @Published public var selectedRouteIndex: Int = 0
    @Published public var isCalculatingRoute: Bool = false
    @Published public var routeError: String?

    // Active Navigation Telemetry
    @Published public var isNavigating: Bool = false
    @Published public var isDemoSimulating: Bool = false
    @Published public var isRerouting: Bool = false
    @Published public var currentPayload: WatchNavPayload = .idle()
    @Published public var watchMapPreview: UIImage?
    @Published public var weatherInfo: WeatherInfo?
    @Published public var watchZoom: Int = SharedConstants.defaultZoom
    @Published public var offlineProgressText: String?
    @Published public var isDownloadingOffline: Bool = false
    @Published public var sosBannerText: String?

    // Sub-services
    public let store = SavedPlacesStore.shared
    public let watchBridge = WatchBridgeCoordinator()
    private let locationManager = CLLocationManager()
    private let voice = VoiceGuidanceService.shared
    private let tileCache = TileCacheService.shared

    // Internal tracking
    private var navStartDate: Date?
    private var tripDistanceMeters: Double = 0
    private var maxSpeedKmh: Int = 0
    private var lastFixCoord: GeoCoordinate?
    private var offRouteCount: Int = 0
    private var mapSeq: Int = 0
    private var lastMapRenderAt: Date = .distantPast
    private var demoTimer: Timer?
    private var demoShapeIndex: Int = 0
    private var recordedPoints: [RecordedTrip.TrackPoint] = []
    private var hrSamples: [Int] = []
    private var lastWeatherFetchAt: Date = .distantPast
    private var cancellables = Set<AnyCancellable>()

    public var activeRoute: RouteResult? {
        guard candidateRoutes.indices.contains(selectedRouteIndex) else { return nil }
        return candidateRoutes[selectedRouteIndex]
    }

    public override init() {
        super.init()
        // Nested ObservableObjects do not refresh SwiftUI on their own; forward their changes.
        store.objectWillChange
            .merge(with: watchBridge.objectWillChange)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        locationManager.distanceFilter = 2
        locationManager.activityType = .automotiveNavigation
        locationManager.allowsBackgroundLocationUpdates = true
        locationManager.pausesLocationUpdatesAutomatically = false

        voice.isMuted = store.voiceMuted
        watchBridge.configure(kind: store.transportKind, notifRelayEnabled: store.healthNotifRelayEnabled)
        watchBridge.onCommand = { [weak self] cmd in
            Task { @MainActor in
                self?.handleWatchCommand(cmd)
            }
        }
        locationManager.requestWhenInUseAuthorization()
        locationManager.startUpdatingLocation()
        locationManager.startUpdatingHeading()

        refreshWeatherIfNeeded(force: true)
    }

    // MARK: - CLLocationManagerDelegate

    nonisolated public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            let status = manager.authorizationStatus
            self.gpsAuthorized = (status == .authorizedWhenInUse || status == .authorizedAlways)
            if self.gpsAuthorized {
                manager.startUpdatingLocation()
            }
        }
    }

    nonisolated public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        Task { @MainActor in
            guard !self.isDemoSimulating else { return }
            let coord = GeoCoordinate(loc.coordinate)
            if let prev = self.lastFixCoord, self.isNavigating {
                let delta = prev.distance(to: coord)
                if delta >= 1.5 && delta < 300 {
                    self.tripDistanceMeters += delta
                }
            }
            self.lastFixCoord = coord
            self.userCoordinate = coord
            if loc.course >= 0 { self.headingDeg = loc.course }
            let kmh = loc.speed >= 0 ? Int((loc.speed * 3.6).rounded()) : 0
            self.speedKmh = kmh
            if kmh > self.maxSpeedKmh && self.isNavigating { self.maxSpeedKmh = kmh }
            self.altitudeMeters = loc.altitude

            if self.isNavigating {
                self.recordedPoints.append(RecordedTrip.TrackPoint(
                    lat: coord.latitude,
                    lon: coord.longitude,
                    ele: loc.altitude,
                    ts: loc.timestamp.timeIntervalSince1970,
                    hr: self.watchBridge.lastWatchHeartRate
                ))
                self.tickNavigation()
            } else {
                self.pushIdleTelemetry()
            }
            self.refreshWeatherIfNeeded(force: false)
        }
    }

    nonisolated public func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        guard newHeading.trueHeading >= 0 else { return }
        Task { @MainActor in
            if !self.isDemoSimulating && self.speedKmh < 4 {
                self.headingDeg = newHeading.trueHeading
            }
        }
    }

    // MARK: - Search & Route Calculation

    public func selectDestination(_ place: SavedPlace) {
        destinationPlace = place
        store.addRecent(place)
        Task {
            await calculateRoutes()
        }
    }

    public func addWaypoint(_ place: SavedPlace) {
        waypoints.append(place)
        if destinationPlace != nil {
            Task { await calculateRoutes() }
        }
    }

    public func removeWaypoint(at offsets: IndexSet) {
        waypoints.remove(atOffsets: offsets)
        if destinationPlace != nil {
            Task { await calculateRoutes() }
        }
    }

    public func calculateRoutes() async {
        guard let dest = destinationPlace else { return }
        isCalculatingRoute = true
        routeError = nil

        var allStops: [GeoCoordinate] = [userCoordinate]
        allStops.append(contentsOf: waypoints.map(\.coordinate))
        allStops.append(dest.coordinate)

        let avoidTolls = selectedMode == .motorcycle ? true : store.avoidTolls
        let routes = await OsmRouterService.fetchRoutes(
            points: allStops,
            mode: selectedMode,
            avoidTolls: avoidTolls,
            avoidFerries: store.avoidFerries,
            avoidHighways: store.avoidHighways
        )

        if routes.isEmpty {
            routeError = "Gagal menghitung rute. Cek koneksi internet atau coba titik lain."
            isCalculatingRoute = false
            return
        }

        candidateRoutes = routes
        selectedRouteIndex = 0
        isCalculatingRoute = false

        // Enrich primary route elevation asynchronously
        Task {
            let enriched = await OsmRouterService.enrichElevation(route: routes[0])
            if !self.candidateRoutes.isEmpty {
                self.candidateRoutes[0] = enriched
            }
        }
        refreshWeatherIfNeeded(force: true)
        renderWatchMapIfNeeded(force: true)
    }

    // MARK: - Start / Stop Navigation & GPX

    public func startNavigation(simulate: Bool = false) {
        guard let route = activeRoute else { return }
        isNavigating = true
        isDemoSimulating = simulate
        navStartDate = Date()
        tripDistanceMeters = 0
        maxSpeedKmh = 0
        offRouteCount = 0
        recordedPoints = []
        hrSamples = []
        voice.reset()
        voice.isMuted = store.voiceMuted
        voice.speak("Navigasi dimulai menuju \(destinationPlace?.name ?? "tujuan").")

        if simulate {
            startDemoSimulation(route: route)
        } else {
            tickNavigation()
        }

        let initState = makeLiveActivityState(from: currentPayload)
        LiveActivityManager.shared.start(destination: destinationPlace?.name ?? "Tujuan", initialState: initState)
    }

    public func stopNavigation(saveTrip: Bool = true) {
        demoTimer?.invalidate()
        demoTimer = nil
        isDemoSimulating = false

        if saveTrip, isNavigating, let started = navStartDate, tripDistanceMeters >= 50 {
            let dur = Date().timeIntervalSince(started)
            let avgSpd = dur > 0 ? (tripDistanceMeters / dur) * 3.6 : 0
            let avgHr = hrSamples.isEmpty ? nil : (hrSamples.reduce(0, +) / hrSamples.count)
            let trip = RecordedTrip(
                title: destinationPlace?.name ?? "Perjalanan GT5",
                mode: selectedMode,
                startedAt: started,
                endedAt: Date(),
                distanceMeters: tripDistanceMeters,
                durationSeconds: dur,
                avgSpeedKmh: avgSpd,
                maxSpeedKmh: Double(maxSpeedKmh),
                totalClimbMeters: activeRoute?.totalClimbMeters ?? 0,
                avgHeartRate: avgHr,
                trackPoints: recordedPoints
            )
            store.addTrip(trip)
        }

        isNavigating = false
        isRerouting = false
        LiveActivityManager.shared.end()
        pushIdleTelemetry()
    }

    public func importGPX(url: URL) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url),
              let route = GpxService.parseGPX(data: data, defaultName: url.deletingPathExtension().lastPathComponent) else {
            routeError = "File GPX tidak valid atau kosong."
            return
        }
        candidateRoutes = [route]
        selectedRouteIndex = 0
        if let end = route.geometry.last {
            destinationPlace = SavedPlace(name: route.summaryLabel, subtitle: "GPX Track", coordinate: end, category: .favorite)
        }
        routeError = nil
        renderWatchMapIfNeeded(force: true)
    }

    public func loadJakartaDemoRoute() {
        let start = GeoCoordinate(latitude: -6.175392, longitude: 106.827153) // Monas
        let mid = GeoCoordinate(latitude: -6.194997, longitude: 106.823045)   // Bundaran HI
        let end = GeoCoordinate(latitude: -6.218574, longitude: 106.802546)   // GBK Senayan
        userCoordinate = start
        waypoints = [SavedPlace(name: "Bundaran HI", subtitle: "Jakarta Pusat", coordinate: mid, category: .waypoint)]
        destinationPlace = SavedPlace(name: "GBK Senayan", subtitle: "Jakarta Selatan", coordinate: end, category: .favorite)
        Task {
            await calculateRoutes()
            if !self.candidateRoutes.isEmpty {
                self.startNavigation(simulate: true)
            }
        }
    }

    // MARK: - Demo Simulation along real route

    private func startDemoSimulation(route: RouteResult) {
        demoTimer?.invalidate()
        demoShapeIndex = 0
        demoTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self = self, self.isDemoSimulating, let r = self.activeRoute else { return }
                let stepJump = max(1, r.geometry.count / 90)
                self.demoShapeIndex = min(r.geometry.count - 1, self.demoShapeIndex + stepJump)
                let newCoord = r.geometry[self.demoShapeIndex]
                if let prev = self.lastFixCoord {
                    let dist = prev.distance(to: newCoord)
                    self.tripDistanceMeters += dist
                    self.headingDeg = OsmRouterService.bearingDegrees(from: prev, to: newCoord)
                }
                self.lastFixCoord = newCoord
                self.userCoordinate = newCoord
                self.speedKmh = self.selectedMode == .walk ? 5 : (self.selectedMode == .bicycle ? 24 : (42 + Int.random(in: -6...18)))
                if self.speedKmh > self.maxSpeedKmh { self.maxSpeedKmh = self.speedKmh }
                if !r.elevations.isEmpty {
                    let eIdx = min(r.elevations.count - 1, Int(Double(self.demoShapeIndex) / Double(max(1, r.geometry.count - 1)) * Double(r.elevations.count - 1)))
                    self.altitudeMeters = r.elevations[eIdx]
                }
                self.tickNavigation()
                if self.demoShapeIndex >= r.geometry.count - 1 {
                    self.demoTimer?.invalidate()
                    self.demoTimer = nil
                    self.isDemoSimulating = false
                }
            }
        }
    }

    // MARK: - Core Navigation Tick

    private func tickNavigation() {
        guard let route = activeRoute else { return }
        let (closestIdx, offRouteDist) = OsmRouterService.findClosestPoint(to: userCoordinate, in: route.geometry)

        // Auto-reroute if off-route > 45m for 3 consecutive GPS fixes (skip in GPX/demo)
        if !isDemoSimulating && route.engineUsed != "GPX Track" && offRouteDist > 45 {
            offRouteCount += 1
            if offRouteCount >= 3 && !isRerouting {
                offRouteCount = 0
                triggerReroute()
            }
        } else {
            offRouteCount = 0
        }

        let totalDist = route.totalDistanceMeters
        let traveledOnRoute = route.cumulativeMeters.indices.contains(closestIdx) ? route.cumulativeMeters[closestIdx] : 0
        let remainingDist = max(0, totalDist - traveledOnRoute)
        let ratio = totalDist > 0 ? remainingDist / totalDist : 0
        let etaSec = max(0, route.totalDurationSeconds * ratio)

        // Find current & next maneuver steps ahead of user
        let upcomingSteps = route.steps.filter { $0.shapeIndex >= max(0, closestIdx - 1) }
        let currentStep = upcomingSteps.first ?? route.steps.last
        let nextStep = upcomingSteps.count > 1 ? upcomingSteps[1] : nil
        let distToTurn = currentStep.map { userCoordinate.distance(to: $0.coordinate) } ?? 0
        let nextTurnDist = (currentStep != nil && nextStep != nil) ? currentStep!.coordinate.distance(to: nextStep!.coordinate) : 0

        // Speed limit resolution
        let effectiveLimit: Int
        if store.speedLimitSetting == 0 {
            effectiveLimit = 0
        } else if store.speedLimitSetting > 0 {
            effectiveLimit = store.speedLimitSetting
        } else {
            effectiveLimit = currentStep?.speedLimitKmh ?? selectedMode.defaultSpeedLimitKmh
        }
        let overspeed = effectiveLimit > 0 && speedKmh > effectiveLimit + 3

        let elapsed = navStartDate.map { Date().timeIntervalSince($0) } ?? 0
        let avgSpeed = elapsed > 1 ? Int(((tripDistanceMeters / elapsed) * 3.6).rounded()) : speedKmh

        let arrFormatter = DateFormatter()
        arrFormatter.dateFormat = "HH:mm"
        let arrivalStr = arrFormatter.string(from: Date().addingTimeInterval(etaSec))

        let slopePct: Double
        if route.elevations.count >= 2 {
            let eIdx = min(route.elevations.count - 2, Int(Double(closestIdx) / Double(max(1, route.geometry.count - 1)) * Double(route.elevations.count - 1)))
            let dE = route.elevations[eIdx + 1] - route.elevations[eIdx]
            slopePct = max(-20, min(20, dE / 15.0 * 100.0))
        } else {
            slopePct = 0
        }

        let projected = OsmRouterService.projectNearbyRoutePoints(
            userPos: userCoordinate,
            headingDeg: headingDeg,
            route: route.geometry
        )

        let payload = WatchNavPayload(
            active: true,
            rerouting: isRerouting,
            maneuver: currentStep?.maneuver ?? "straight",
            nextManeuver: nextStep?.maneuver ?? "",
            nextManeuverDist: nextTurnDist,
            distanceToTurn: distToTurn,
            totalDistance: remainingDist,
            tripDistance: tripDistanceMeters,
            etaSeconds: etaSec,
            elapsedSeconds: elapsed,
            arrivalTime: arrivalStr,
            speedKmh: speedKmh,
            avgSpeedKmh: avgSpeed,
            maxSpeedKmh: maxSpeedKmh,
            speedLimit: effectiveLimit,
            overspeed: overspeed,
            streetName: currentStep?.streetName ?? "",
            nextStreet: currentStep?.streetName ?? destinationPlace?.name ?? "",
            destination: destinationPlace?.name ?? "",
            vehicle: selectedMode.shortLabel,
            laneHint: currentStep?.laneHint ?? "",
            heading: headingDeg,
            altitude: altitudeMeters,
            slopePct: slopePct,
            totalClimb: route.totalClimbMeters,
            tempC: weatherInfo.map { Int($0.tempC.rounded()) },
            rainProb: weatherInfo?.rainProbPct ?? 0,
            rainAlert: weatherInfo?.isRainAlert ?? false,
            weatherCode: weatherInfo?.weatherCode ?? 0,
            darkMode: store.darkMode,
            muted: store.voiceMuted,
            zoom: watchZoom,
            mapSeq: mapSeq,
            waypointsLeft: waypoints.count,
            routePoints: projected
        )

        currentPayload = payload
        watchBridge.pushNav(payload, allowNotificationRelay: store.healthNotifRelayEnabled)
        LiveActivityManager.shared.update(state: makeLiveActivityState(from: payload))

        // Voice prompts
        if let step = currentStep {
            voice.checkTurnAnnouncement(maneuver: step.maneuver, street: step.streetName, distanceMeters: distToTurn)
        }
        if overspeed {
            voice.announceOverspeed(limitKmh: effectiveLimit)
        }
        if let w = weatherInfo, w.rainProbPct >= 65 {
            voice.announceRainAlert(probPct: w.rainProbPct)
        }

        renderWatchMapIfNeeded(force: false)
    }

    private func pushIdleTelemetry() {
        var idle = WatchNavPayload.idle(
            darkMode: store.darkMode,
            muted: store.voiceMuted,
            zoom: watchZoom,
            vehicle: selectedMode.shortLabel
        )
        idle.speedKmh = speedKmh
        idle.heading = headingDeg
        idle.altitude = altitudeMeters
        idle.destination = destinationPlace?.name ?? ""
        idle.tempC = weatherInfo.map { Int($0.tempC.rounded()) }
        idle.rainProb = weatherInfo?.rainProbPct ?? 0
        idle.rainAlert = weatherInfo?.isRainAlert ?? false
        idle.mapSeq = mapSeq
        currentPayload = idle
        watchBridge.pushNav(idle, allowNotificationRelay: false)
    }

    public func triggerReroute() {
        guard destinationPlace != nil else { return }
        isRerouting = true
        voice.announceReroute()
        Task {
            await calculateRoutes()
            isRerouting = false
            if isNavigating { tickNavigation() }
        }
    }

    private func renderWatchMapIfNeeded(force: Bool) {
        guard force || Date().timeIntervalSince(lastMapRenderAt) >= 2.2 else { return }
        lastMapRenderAt = Date()
        let coord = userCoordinate
        let hdg = headingDeg
        let geom = activeRoute?.geometry
        let wps = waypoints.map(\.coordinate)
        let zoom = watchZoom
        let dark = store.darkMode

        Task.detached(priority: .utility) {
            if let png = await WatchMapRenderer.renderMapPNG(
                userPos: coord,
                headingDeg: hdg,
                route: geom,
                waypoints: wps,
                zoom: zoom,
                darkMode: dark
            ) {
                await MainActor.run {
                    self.mapSeq += 1
                    self.watchMapPreview = UIImage(data: png)
                    self.watchBridge.pushMapPNG(png, seq: self.mapSeq)
                }
            }
        }
    }

    // MARK: - Two-Way Watch Commands

    private func handleWatchCommand(_ cmd: WatchCommand) {
        switch cmd.cmd {
        case "GET_NAV":
            if let z = cmd.zoom, z != watchZoom, (SharedConstants.minZoom...SharedConstants.maxZoom).contains(z) {
                watchZoom = z
                renderWatchMapIfNeeded(force: true)
            }
            watchBridge.pushNav(currentPayload, allowNotificationRelay: false)
        case "SET_ZOOM":
            if let z = cmd.zoom, (SharedConstants.minZoom...SharedConstants.maxZoom).contains(z) {
                watchZoom = z
                renderWatchMapIfNeeded(force: true)
            }
        case "REROUTE":
            triggerReroute()
        case "STOP_NAV":
            stopNavigation(saveTrip: true)
        case "START_HOME":
            if let home = store.home {
                selectDestination(home)
                Task { try? await Task.sleep(nanoseconds: 1_500_000_000); self.startNavigation() }
            }
        case "START_WORK":
            if let work = store.work {
                selectDestination(work)
                Task { try? await Task.sleep(nanoseconds: 1_500_000_000); self.startNavigation() }
            }
        case "TOGGLE_THEME":
            store.darkMode = cmd.darkMode ?? !store.darkMode
            renderWatchMapIfNeeded(force: true)
        case "TOGGLE_MUTE":
            store.voiceMuted = cmd.muted ?? !store.voiceMuted
            voice.isMuted = store.voiceMuted
        case "SOS":
            sosBannerText = String(format: "SOS Lokasi: %.5f, %.5f", userCoordinate.latitude, userCoordinate.longitude)
            voice.speak("Sinyal darurat SOS dikirim dari jam tangan.", force: true)
        case "TELEMETRY":
            if let hr = cmd.hr, hr > 0 { hrSamples.append(hr) }
        default:
            break
        }
    }

    // MARK: - Weather & Offline Tiles

    private func refreshWeatherIfNeeded(force: Bool) {
        guard force || Date().timeIntervalSince(lastWeatherFetchAt) > 600 else { return }
        lastWeatherFetchAt = Date()
        let target = destinationPlace?.coordinate ?? userCoordinate
        Task {
            if let w = await WeatherService.fetchWeather(at: target) {
                self.weatherInfo = w
            }
        }
    }

    public func downloadOfflineAlongRoute() {
        guard let route = activeRoute, !isDownloadingOffline else { return }
        isDownloadingOffline = true
        Task {
            let (ok, total) = await tileCache.downloadOfflineRoute(route: route.geometry) { done, all in
                Task { @MainActor in
                    self.offlineProgressText = "Mengunduh peta rute \(done)/\(all)..."
                }
            }
            self.isDownloadingOffline = false
            self.offlineProgressText = "Selesai: \(ok)/\(total) tile tersimpan offline"
        }
    }

    public func downloadOfflineAroundMe(radiusKm: Double = 3.5) {
        guard !isDownloadingOffline else { return }
        isDownloadingOffline = true
        Task {
            let (ok, total) = await tileCache.downloadOfflineArea(center: userCoordinate, radiusKm: radiusKm) { done, all in
                Task { @MainActor in
                    self.offlineProgressText = "Mengunduh area \(done)/\(all)..."
                }
            }
            self.isDownloadingOffline = false
            self.offlineProgressText = "Selesai: \(ok)/\(total) tile tersimpan offline"
        }
    }

    public func applyTransportSettings() {
        voice.isMuted = store.voiceMuted
        watchBridge.configure(kind: store.transportKind, notifRelayEnabled: store.healthNotifRelayEnabled)
        renderWatchMapIfNeeded(force: true)
    }

    private func makeLiveActivityState(from p: WatchNavPayload) -> GT5NavAttributes.ContentState {
        let mins = max(1, Int((p.etaSeconds / 60).rounded()))
        let etaStr = p.etaSeconds <= 0 ? "--" : (mins >= 60 ? "\(mins / 60)j \(mins % 60)m" : "\(mins) mnt")
        let distStr = p.totalDistance >= 1000 ? String(format: "%.1f km", p.totalDistance / 1000) : "\(Int(p.totalDistance.rounded())) m"
        return GT5NavAttributes.ContentState(
            maneuver: p.maneuver,
            distanceToTurnMeters: p.distanceToTurn,
            streetName: p.nextStreet,
            etaText: etaStr,
            remainingDistText: distStr,
            speedKmh: p.speedKmh,
            speedLimitKmh: p.speedLimit,
            overspeed: p.overspeed,
            arrivalTime: p.arrivalTime,
            vehicle: p.vehicle,
            rainAlert: p.rainAlert,
            tempC: p.tempC,
            watchConnected: watchBridge.isConnected
        )
    }
}

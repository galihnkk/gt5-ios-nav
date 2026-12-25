import Foundation
import CoreLocation

public enum OsmRouterService {

    // MARK: - Live Autocomplete (Photon -> Nominatim fallback)

    public static func searchSuggestions(
        query: String,
        bias: GeoCoordinate? = nil,
        limit: Int = 7
    ) async -> [PlaceSuggestion] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
            return []
        }

        // 1. Photon (fast fuzzy autocomplete)
        var photonUrl = "https://photon.komoot.io/api/?q=\(encoded)&limit=\(limit)"
        if let bias = bias {
            photonUrl += "&lat=\(bias.latitude)&lon=\(bias.longitude)"
        }
        if let url = URL(string: photonUrl),
           let data = await fetchData(url: url, timeout: 6),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let features = json["features"] as? [[String: Any]] {
            let results: [PlaceSuggestion] = features.compactMap { f in
                guard let geom = f["geometry"] as? [String: Any],
                      let coords = geom["coordinates"] as? [Double], coords.count >= 2 else { return nil }
                let coord = GeoCoordinate(latitude: coords[1], longitude: coords[0])
                let props = f["properties"] as? [String: Any] ?? [:]
                let name = nonEmpty(props["name"] as? String)
                    ?? nonEmpty(props["street"] as? String)
                    ?? trimmed
                var subParts: [String] = []
                for key in ["street", "district", "city", "county", "state", "country"] {
                    if let val = nonEmpty(props[key] as? String), val != name, !subParts.contains(val) {
                        subParts.append(val)
                    }
                }
                let subtitle = subParts.isEmpty
                    ? String(format: "%.5f, %.5f", coord.latitude, coord.longitude)
                    : subParts.joined(separator: ", ")
                return PlaceSuggestion(
                    name: name,
                    subtitle: subtitle,
                    coordinate: coord,
                    distanceMeters: bias?.distance(to: coord)
                )
            }
            if !results.isEmpty { return results }
        }

        // 2. Fallback to Nominatim
        let nomStr = "https://nominatim.openstreetmap.org/search?format=json&limit=\(limit)&countrycodes=id&q=\(encoded)"
        if let url = URL(string: nomStr),
           let data = await fetchData(url: url, timeout: 8),
           let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
            return arr.compactMap { item in
                guard let latS = item["lat"] as? String,
                      let lonS = item["lon"] as? String,
                      let lat = Double(latS),
                      let lon = Double(lonS) else { return nil }
                let full = item["display_name"] as? String ?? trimmed
                let parts = full.split(separator: ",", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
                let coord = GeoCoordinate(latitude: lat, longitude: lon)
                return PlaceSuggestion(
                    name: parts.first ?? trimmed,
                    subtitle: parts.count > 1 ? parts[1] : "",
                    coordinate: coord,
                    distanceMeters: bias?.distance(to: coord)
                )
            }
        }
        return []
    }

    // MARK: - Multi-Waypoint Routing (Valhalla -> OSRM fallback)

    public static func fetchRoutes(
        points: [GeoCoordinate],
        mode: VehicleMode,
        avoidTolls: Bool,
        avoidFerries: Bool = false,
        avoidHighways: Bool = false
    ) async -> [RouteResult] {
        guard points.count >= 2 else { return [] }

        let valhallaRoutes = await fetchValhalla(
            points: points,
            mode: mode,
            avoidTolls: avoidTolls,
            avoidFerries: avoidFerries,
            avoidHighways: avoidHighways
        )
        if !valhallaRoutes.isEmpty {
            return valhallaRoutes
        }

        if let osrm = await fetchOsrm(points: points, mode: mode) {
            return [osrm]
        }
        return []
    }

    private static func fetchValhalla(
        points: [GeoCoordinate],
        mode: VehicleMode,
        avoidTolls: Bool,
        avoidFerries: Bool,
        avoidHighways: Bool
    ) async -> [RouteResult] {
        guard let url = URL(string: "https://valhalla1.openstreetmap.de/route") else { return [] }

        var opts: [String: Any] = [:]
        switch mode {
        case .car:
            opts["use_tolls"] = avoidTolls ? 0.0 : 0.85
            if avoidTolls { opts["toll_booth_penalty"] = 3600.0 }
            opts["use_highways"] = avoidHighways ? 0.2 : 1.0
            opts["use_ferry"] = avoidFerries ? 0.0 : 0.5
        case .motorcycle:
            // Motor in Indonesia MUST avoid toll roads & expressways
            opts["use_tolls"] = 0.0
            opts["use_highways"] = 0.0
            opts["use_primary"] = 0.75
            opts["use_ferry"] = avoidFerries ? 0.0 : 0.3
            opts["top_speed"] = 75
        case .bicycle:
            opts["bicycle_type"] = "Hybrid"
            opts["use_roads"] = 0.5
            opts["use_ferry"] = avoidFerries ? 0.0 : 0.2
        case .walk:
            opts["walking_speed"] = 5.1
            opts["use_ferry"] = 0.0
        case .bus:
            opts["use_tolls"] = avoidTolls ? 0.0 : 0.35
            opts["use_highways"] = avoidHighways ? 0.25 : 0.7
            opts["use_ferry"] = avoidFerries ? 0.0 : 0.2
        }

        let body: [String: Any] = [
            "locations": points.map { ["lat": $0.latitude, "lon": $0.longitude] },
            "costing": mode.valhallaCosting,
            "costing_options": [mode.valhallaCosting: opts],
            "alternates": points.count == 2 ? 2 : 0,
            "directions_options": [
                "units": "kilometers",
                "language": "id-ID"
            ]
        ]

        guard let httpBody = try? JSONSerialization.data(withJSONObject: body) else { return [] }
        var req = URLRequest(url: url, timeoutInterval: 12)
        req.httpMethod = "POST"
        req.httpBody = httpBody
        req.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
        req.setValue(SharedConstants.userAgent, forHTTPHeaderField: "User-Agent")

        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return []
        }

        var results: [RouteResult] = []
        let primaryLabel = (avoidTolls || mode == .motorcycle) ? "Tanpa Tol" : "Rute Utama"
        if let trip = root["trip"] as? [String: Any],
           let route = parseValhallaTrip(trip, mode: mode, label: primaryLabel) {
            results.append(route)
        }
        if let alts = root["alternates"] as? [[String: Any]] {
            for (idx, alt) in alts.enumerated() {
                if let altTrip = alt["trip"] as? [String: Any],
                   let route = parseValhallaTrip(altTrip, mode: mode, label: "Alternatif \(idx + 1)") {
                    results.append(route)
                }
            }
        }
        return results
    }

    private static func parseValhallaTrip(_ trip: [String: Any], mode: VehicleMode, label: String) -> RouteResult? {
        guard let legs = trip["legs"] as? [[String: Any]], !legs.isEmpty else { return nil }

        var allGeometry: [GeoCoordinate] = []
        var allSteps: [NavStep] = []
        var stepId = 0

        for leg in legs {
            guard let shape = leg["shape"] as? String, !shape.isEmpty else { continue }
            let legGeom = decodePolyline6(shape)
            let baseOffset = allGeometry.count
            if baseOffset > 0 && legGeom.first == allGeometry.last {
                allGeometry.append(contentsOf: legGeom.dropFirst())
            } else {
                allGeometry.append(contentsOf: legGeom)
            }

            if let maneuvers = leg["maneuvers"] as? [[String: Any]] {
                for m in maneuvers {
                    let typeCode = m["type"] as? Int ?? 8
                    let beginIdx = max(0, min(allGeometry.count - 1, baseOffset + (m["begin_shape_index"] as? Int ?? 0)))
                    let streetArr = m["street_names"] as? [String] ?? []
                    let street = streetArr.first ?? ""
                    let maneuver = mapValhallaManeuver(typeCode)
                    let instruction = nonEmpty(m["instruction"] as? String)
                        ?? buildIndonesianInstruction(maneuver: maneuver, street: street)
                    let distMeters = (m["length"] as? Double ?? 0) * 1000.0
                    let durSec = m["time"] as? Double ?? 0
                    allSteps.append(NavStep(
                        id: stepId,
                        maneuver: maneuver,
                        streetName: street,
                        instruction: instruction,
                        coordinate: allGeometry[beginIdx],
                        shapeIndex: beginIdx,
                        distanceMeters: distMeters,
                        durationSeconds: durSec,
                        speedLimitKmh: nil,
                        laneHint: (m["verbal_pre_transition_instruction"] as? String)?.contains("lajur") == true ? "Perhatikan lajur" : nil
                    ))
                    stepId += 1
                }
            }
        }

        guard allGeometry.count >= 2 else { return nil }
        let cumulative = buildCumulativeMeters(allGeometry)
        let summary = trip["summary"] as? [String: Any]
        let totalDist = ((summary?["length"] as? Double) ?? 0) * 1000.0
        let totalDur = (summary?["time"] as? Double) ?? 0
        let hasTolls = (summary?["has_toll"] as? Bool) ?? false

        return RouteResult(
            mode: mode,
            geometry: allGeometry,
            elevations: [],
            cumulativeMeters: cumulative,
            steps: allSteps,
            totalDistanceMeters: totalDist > 0 ? totalDist : (cumulative.last ?? 0),
            totalDurationSeconds: totalDur,
            totalClimbMeters: 0,
            summaryLabel: label,
            engineUsed: "Valhalla",
            hasTolls: hasTolls
        )
    }

    private static func fetchOsrm(points: [GeoCoordinate], mode: VehicleMode) async -> RouteResult? {
        let coordsPath = points.map { "\($0.longitude),\($0.latitude)" }.joined(separator: ";")
        let urlStr = "https://router.project-osrm.org/route/v1/\(mode.osrmProfile)/\(coordsPath)?steps=true&geometries=geojson&overview=full"
        guard let url = URL(string: urlStr),
              let data = await fetchData(url: url, timeout: 10),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              (root["code"] as? String) == "Ok",
              let routes = root["routes"] as? [[String: Any]],
              let route = routes.first,
              let geomObj = route["geometry"] as? [String: Any],
              let coordsArr = geomObj["coordinates"] as? [[Double]] else {
            return nil
        }

        let geometry = coordsArr.compactMap { pt -> GeoCoordinate? in
            pt.count >= 2 ? GeoCoordinate(latitude: pt[1], longitude: pt[0]) : nil
        }
        guard geometry.count >= 2 else { return nil }
        let cumulative = buildCumulativeMeters(geometry)

        var steps: [NavStep] = []
        var stepId = 0
        if let legs = route["legs"] as? [[String: Any]] {
            for leg in legs {
                guard let stepArr = leg["steps"] as? [[String: Any]] else { continue }
                for s in stepArr {
                    guard let man = s["maneuver"] as? [String: Any],
                          let loc = man["location"] as? [Double], loc.count >= 2 else { continue }
                    let pt = GeoCoordinate(latitude: loc[1], longitude: loc[0])
                    let maneuver = mapOsrmManeuver(
                        type: man["type"] as? String ?? "turn",
                        modifier: man["modifier"] as? String ?? "straight"
                    )
                    let street = s["name"] as? String ?? ""
                    let (idx, _) = findClosestPoint(to: pt, in: geometry)
                    steps.append(NavStep(
                        id: stepId,
                        maneuver: maneuver,
                        streetName: street,
                        instruction: buildIndonesianInstruction(maneuver: maneuver, street: street),
                        coordinate: pt,
                        shapeIndex: idx,
                        distanceMeters: s["distance"] as? Double ?? 0,
                        durationSeconds: s["duration"] as? Double ?? 0,
                        speedLimitKmh: nil,
                        laneHint: nil
                    ))
                    stepId += 1
                }
            }
        }

        return RouteResult(
            mode: mode,
            geometry: geometry,
            elevations: [],
            cumulativeMeters: cumulative,
            steps: steps,
            totalDistanceMeters: route["distance"] as? Double ?? (cumulative.last ?? 0),
            totalDurationSeconds: route["duration"] as? Double ?? 0,
            totalClimbMeters: 0,
            summaryLabel: "Rute OSRM",
            engineUsed: "OSRM",
            hasTolls: false
        )
    }

    // MARK: - Free Elevation Enrichment (Open-Meteo)

    public static func enrichElevation(route: RouteResult) async -> RouteResult {
        guard route.geometry.count >= 2 else { return route }
        let maxSamples = min(40, route.geometry.count)
        let step = max(1, route.geometry.count / maxSamples)
        var sampledIndices: [Int] = []
        var i = 0
        while i < route.geometry.count {
            sampledIndices.append(i)
            i += step
        }
        if sampledIndices.last != route.geometry.count - 1 {
            sampledIndices.append(route.geometry.count - 1)
        }

        let lats = sampledIndices.map { String(format: "%.5f", route.geometry[$0].latitude) }.joined(separator: ",")
        let lons = sampledIndices.map { String(format: "%.5f", route.geometry[$0].longitude) }.joined(separator: ",")
        guard let url = URL(string: "https://api.open-meteo.com/v1/elevation?latitude=\(lats)&longitude=\(lons)"),
              let data = await fetchData(url: url, timeout: 6),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let eles = json["elevation"] as? [Double], !eles.isEmpty else {
            return route
        }

        var climb = 0.0
        for k in 1..<eles.count {
            let diff = eles[k] - eles[k - 1]
            if diff > 1.5 { climb += diff }
        }

        var updated = route
        updated.elevations = eles
        updated.totalClimbMeters = climb
        return updated
    }

    // MARK: - Geometry & Polyline Helpers

    public static func decodePolyline6(_ encoded: String) -> [GeoCoordinate] {
        var coords: [GeoCoordinate] = []
        let scalars = Array(encoded.unicodeScalars)
        var index = 0
        var lat = 0
        var lon = 0

        while index < scalars.count {
            var b = 0
            var shift = 0
            var result = 0
            repeat {
                b = Int(scalars[index].value) - 63
                index += 1
                result |= (b & 0x1F) << shift
                shift += 5
            } while b >= 0x20 && index < scalars.count
            lat += ((result & 1) != 0 ? ~(result >> 1) : (result >> 1))

            shift = 0
            result = 0
            repeat {
                if index >= scalars.count { break }
                b = Int(scalars[index].value) - 63
                index += 1
                result |= (b & 0x1F) << shift
                shift += 5
            } while b >= 0x20 && index < scalars.count
            lon += ((result & 1) != 0 ? ~(result >> 1) : (result >> 1))

            coords.append(GeoCoordinate(latitude: Double(lat) / 1e6, longitude: Double(lon) / 1e6))
        }
        return coords
    }

    public static func buildCumulativeMeters(_ geometry: [GeoCoordinate]) -> [Double] {
        var arr = Array(repeating: 0.0, count: geometry.count)
        guard geometry.count > 1 else { return arr }
        var acc = 0.0
        for i in 1..<geometry.count {
            acc += geometry[i - 1].distance(to: geometry[i])
            arr[i] = acc
        }
        return arr
    }

    public static func findClosestPoint(to user: GeoCoordinate, in route: [GeoCoordinate]) -> (index: Int, distance: Double) {
        var bestIdx = 0
        var bestDist = Double.greatestFiniteMagnitude
        for (i, pt) in route.enumerated() {
            let d = user.distance(to: pt)
            if d < bestDist {
                bestDist = d
                bestIdx = i
            }
        }
        return (bestIdx, bestDist)
    }

    public static func bearingDegrees(from a: GeoCoordinate, to b: GeoCoordinate) -> Double {
        let lat1 = a.latitude * .pi / 180
        let lat2 = b.latitude * .pi / 180
        let dLon = (b.longitude - a.longitude) * .pi / 180
        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        let deg = atan2(y, x) * 180 / .pi
        return (deg + 360).truncatingRemainder(dividingBy: 360)
    }

    public static func projectNearbyRoutePoints(
        userPos: GeoCoordinate,
        headingDeg: Double,
        route: [GeoCoordinate],
        metersRadius: Double = 280,
        scalePxPerMeter: Double = 0.45,
        maxPoints: Int = 20
    ) -> [[Int]] {
        guard !route.isEmpty else { return [] }
        let (closestIdx, _) = findClosestPoint(to: userPos, in: route)
        let rad = headingDeg * .pi / 180
        let cosH = cos(rad)
        let sinH = sin(rad)
        let mPerLat = 111320.0
        let mPerLon = 111320.0 * cos(userPos.latitude * .pi / 180)

        var out: [[Int]] = []
        var acc = 0.0
        var prev = route[closestIdx]
        var lastPx = Int.min
        var lastPy = Int.min

        for i in closestIdx..<route.count {
            let pt = route[i]
            acc += prev.distance(to: pt)
            prev = pt
            let east = (pt.longitude - userPos.longitude) * mPerLon
            let north = (pt.latitude - userPos.latitude) * mPerLat
            let rx = east * cosH - north * sinH
            let ry = east * sinH + north * cosH
            let px = max(-150, min(150, Int((rx * scalePxPerMeter).rounded())))
            let py = max(-130, min(65, Int((-ry * scalePxPerMeter).rounded())))

            let mustKeep = (i == closestIdx || i == route.count - 1)
            let moved = lastPx == Int.min || (abs(px - lastPx) + abs(py - lastPy) >= 6)
            if mustKeep || moved {
                out.append([px, py])
                lastPx = px
                lastPy = py
            }
            if out.count >= maxPoints || (acc > metersRadius && out.count >= 2) {
                break
            }
        }
        return out
    }

    public static func buildIndonesianInstruction(maneuver: String, street: String) -> String {
        let action: String
        switch maneuver {
        case "turn-left": action = "Belok kiri"
        case "turn-right": action = "Belok kanan"
        case "sharp-left": action = "Belok tajam ke kiri"
        case "sharp-right": action = "Belok tajam ke kanan"
        case "slight-left": action = "Ambil serong kiri"
        case "slight-right": action = "Ambil serong kanan"
        case "keep-left": action = "Tetap di jalur kiri"
        case "keep-right": action = "Tetap di jalur kanan"
        case "uturn": action = "Putar balik"
        case "roundabout": action = "Masuk bundaran"
        case "ferry": action = "Naik feri"
        case "arrive": action = "Anda telah tiba di tujuan"
        default: action = "Lurus terus"
        }
        return (!street.isEmpty && maneuver != "arrive") ? "\(action) ke \(street)" : action
    }

    private static func mapValhallaManeuver(_ type: Int) -> String {
        switch type {
        case 4, 5, 6: return "arrive"
        case 9, 18, 20: return "slight-right"
        case 23: return "keep-right"
        case 10: return "turn-right"
        case 11: return "sharp-right"
        case 12, 13: return "uturn"
        case 14: return "sharp-left"
        case 15: return "turn-left"
        case 16, 19, 21: return "slight-left"
        case 24: return "keep-left"
        case 26, 27: return "roundabout"
        case 28, 29: return "ferry"
        default: return "straight"
        }
    }

    private static func mapOsrmManeuver(type: String, modifier: String) -> String {
        if type == "arrive" { return "arrive" }
        if type == "roundabout" || type == "rotary" { return "roundabout" }
        switch modifier {
        case "left": return "turn-left"
        case "right": return "turn-right"
        case "sharp left": return "sharp-left"
        case "sharp right": return "sharp-right"
        case "slight left": return "slight-left"
        case "slight right": return "slight-right"
        case "uturn": return "uturn"
        default: return "straight"
        }
    }

    private static func nonEmpty(_ s: String?) -> String? {
        guard let s = s?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty else { return nil }
        return s
    }

    private static func fetchData(url: URL, timeout: TimeInterval) async -> Data? {
        var req = URLRequest(url: url, timeoutInterval: timeout)
        req.setValue(SharedConstants.userAgent, forHTTPHeaderField: "User-Agent")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            return nil
        }
        return data
    }
}

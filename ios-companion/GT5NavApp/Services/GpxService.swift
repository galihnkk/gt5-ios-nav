import Foundation

/// Imports `.gpx` routes/tracks (hiking, cycling, touring) and exports recorded trips back to standard GPX 1.1.
public enum GpxService {

    public static func parseGPX(data: Data, defaultName: String = "Rute GPX") -> RouteResult? {
        let parser = GPXParser()
        let xml = XMLParser(data: data)
        xml.delegate = parser
        guard xml.parse(), parser.points.count >= 2 else {
            return nil
        }

        let geometry = parser.points
        let cumulative = OsmRouterService.buildCumulativeMeters(geometry)
        let elevations = parser.elevations.count == geometry.count ? parser.elevations : []

        var climb = 0.0
        if elevations.count > 1 {
            for i in 1..<elevations.count {
                let d = elevations[i] - elevations[i - 1]
                if d > 1.5 { climb += d }
            }
        }

        // Synthesize simple turn steps at significant heading changes
        var steps: [NavStep] = []
        var stepId = 0
        steps.append(NavStep(
            id: stepId,
            maneuver: "straight",
            streetName: parser.name.isEmpty ? defaultName : parser.name,
            instruction: "Mulai mengikuti trek GPX",
            coordinate: geometry[0],
            shapeIndex: 0,
            distanceMeters: 0,
            durationSeconds: 0
        ))
        stepId += 1

        var lastStepIdx = 0
        for i in 3..<(geometry.count - 3) {
            let b1 = OsmRouterService.bearingDegrees(from: geometry[i - 3], to: geometry[i])
            let b2 = OsmRouterService.bearingDegrees(from: geometry[i], to: geometry[i + 3])
            var delta = b2 - b1
            while delta > 180 { delta -= 360 }
            while delta < -180 { delta += 360 }
            let distSinceLast = cumulative[i] - cumulative[lastStepIdx]
            if abs(delta) >= 48 && distSinceLast >= 80 {
                let maneuver = delta > 0 ? (delta > 110 ? "sharp-right" : "turn-right") : (delta < -110 ? "sharp-left" : "turn-left")
                steps.append(NavStep(
                    id: stepId,
                    maneuver: maneuver,
                    streetName: "Jalur GPX",
                    instruction: OsmRouterService.buildIndonesianInstruction(maneuver: maneuver, street: ""),
                    coordinate: geometry[i],
                    shapeIndex: i,
                    distanceMeters: distSinceLast,
                    durationSeconds: distSinceLast / 8.0
                ))
                stepId += 1
                lastStepIdx = i
            }
        }

        let lastIdx = geometry.count - 1
        steps.append(NavStep(
            id: stepId,
            maneuver: "arrive",
            streetName: parser.name.isEmpty ? defaultName : parser.name,
            instruction: "Anda telah tiba di akhir trek GPX",
            coordinate: geometry[lastIdx],
            shapeIndex: lastIdx,
            distanceMeters: cumulative[lastIdx] - cumulative[lastStepIdx],
            durationSeconds: 0
        ))

        let totalDist = cumulative.last ?? 0
        let estDur = totalDist / 10.0 // ~36 km/h touring estimate
        return RouteResult(
            mode: .motorcycle,
            geometry: geometry,
            elevations: elevations,
            cumulativeMeters: cumulative,
            steps: steps,
            totalDistanceMeters: totalDist,
            totalDurationSeconds: estDur,
            totalClimbMeters: climb,
            summaryLabel: parser.name.isEmpty ? defaultName : parser.name,
            engineUsed: "GPX Track",
            hasTolls: false
        )
    }

    public static func exportGPX(trip: RecordedTrip) -> URL? {
        let iso = ISO8601DateFormatter()
        var xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <gpx version="1.1" creator="GT5 Nav Pro iOS" xmlns="http://www.topografix.com/GPX/1/1">
          <metadata>
            <name>\(escapeXML(trip.title))</name>
            <time>\(iso.string(from: trip.startedAt))</time>
          </metadata>
          <trk>
            <name>\(escapeXML(trip.title))</name>
            <type>\(trip.mode.rawValue)</type>
            <trkseg>
        """
        for pt in trip.trackPoints {
            xml += "\n      <trkpt lat=\"\(pt.lat)\" lon=\"\(pt.lon)\">"
            if let ele = pt.ele { xml += "<ele>\(String(format: "%.1f", ele))</ele>" }
            xml += "<time>\(iso.string(from: Date(timeIntervalSince1970: pt.ts)))</time></trkpt>"
        }
        xml += """

            </trkseg>
          </trk>
        </gpx>
        """

        let safeTitle = trip.title.replacingOccurrences(of: "[^a-zA-Z0-9_-]", with: "_", options: .regularExpression)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("gt5nav_\(safeTitle).gpx")
        do {
            try xml.data(using: .utf8)?.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    private static func escapeXML(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }

    private final class GPXParser: NSObject, XMLParserDelegate {
        var name: String = ""
        var points: [GeoCoordinate] = []
        var elevations: [Double] = []
        private var currentElement = ""
        private var currentText = ""
        private var inTrackOrRoute = false
        private var pendingCoord: GeoCoordinate?
        private var pendingEle: Double?

        func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String : String] = [:]) {
            currentElement = elementName
            currentText = ""
            if elementName == "trk" || elementName == "rte" {
                inTrackOrRoute = true
            }
            if elementName == "trkpt" || elementName == "rtept" {
                if let latS = attributeDict["lat"], let lonS = attributeDict["lon"],
                   let lat = Double(latS), let lon = Double(lonS) {
                    pendingCoord = GeoCoordinate(latitude: lat, longitude: lon)
                    pendingEle = nil
                }
            }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            currentText += string
        }

        func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
            let trimmed = currentText.trimmingCharacters(in: .whitespacesAndNewlines)
            if elementName == "name" && name.isEmpty && !trimmed.isEmpty {
                name = trimmed
            } else if elementName == "ele", let e = Double(trimmed), pendingCoord != nil {
                pendingEle = e
            } else if (elementName == "trkpt" || elementName == "rtept"), let c = pendingCoord {
                points.append(c)
                if let e = pendingEle { elevations.append(e) }
                pendingCoord = nil
                pendingEle = nil
            } else if elementName == "trk" || elementName == "rte" {
                inTrackOrRoute = false
            }
            currentText = ""
        }
    }
}

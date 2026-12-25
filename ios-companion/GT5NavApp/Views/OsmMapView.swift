import SwiftUI
import MapKit

/// MKMapView backed by the shared offline-capable OSM tile cache (`TileCacheService`).
struct OsmMapView: UIViewRepresentable {
    @EnvironmentObject var appState: AppState
    var onLongPress: ((GeoCoordinate) -> Void)?

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.showsUserLocation = true
        map.showsCompass = true
        map.userTrackingMode = .follow
        map.delegate = context.coordinator

        let overlay = CachedOSMTileOverlay()
        overlay.canReplaceMapContent = true
        map.addOverlay(overlay, level: .aboveLabels)

        let press = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleLongPress(_:)))
        press.minimumPressDuration = 0.55
        map.addGestureRecognizer(press)

        let region = MKCoordinateRegion(
            center: appState.userCoordinate.clCoordinate,
            latitudinalMeters: 1600,
            longitudinalMeters: 1600
        )
        map.setRegion(region, animated: false)
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        // Refresh route polyline & pins
        let existingPolylines = map.overlays.compactMap { $0 as? MKPolyline }
        map.removeOverlays(existingPolylines)

        let existingPins = map.annotations.filter { !($0 is MKUserLocation) }
        map.removeAnnotations(existingPins)

        for (idx, route) in appState.candidateRoutes.enumerated() {
            let coords = route.geometry.map(\.clCoordinate)
            guard coords.count >= 2 else { continue }
            let poly = MKPolyline(coordinates: coords, count: coords.count)
            poly.title = idx == appState.selectedRouteIndex ? "primary" : "alt"
            // Same level as the opaque OSM tiles, otherwise the route is hidden beneath them
            map.addOverlay(poly, level: .aboveLabels)
        }

        for (i, wp) in appState.waypoints.enumerated() {
            let ann = MKPointAnnotation()
            ann.coordinate = wp.coordinate.clCoordinate
            ann.title = "Stop \(i + 1): \(wp.name)"
            map.addAnnotation(ann)
        }

        if let dest = appState.destinationPlace {
            let ann = MKPointAnnotation()
            ann.coordinate = dest.coordinate.clCoordinate
            ann.title = dest.name
            map.addAnnotation(ann)
        }

        if appState.isNavigating || appState.isDemoSimulating {
            let cam = MKMapCamera(
                lookingAtCenter: appState.userCoordinate.clCoordinate,
                fromDistance: 650,
                pitch: 42,
                heading: appState.headingDeg
            )
            map.setCamera(cam, animated: true)
        }
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        let parent: OsmMapView
        init(_ parent: OsmMapView) { self.parent = parent }

        @objc func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
            guard gesture.state == .began, let map = gesture.view as? MKMapView else { return }
            let pt = gesture.location(in: map)
            let coord = map.convert(pt, toCoordinateFrom: map)
            parent.onLongPress?(GeoCoordinate(coord))
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let tileOverlay = overlay as? MKTileOverlay {
                return MKTileOverlayRenderer(tileOverlay: tileOverlay)
            }
            if let polyline = overlay as? MKPolyline {
                let r = MKPolylineRenderer(polyline: polyline)
                if polyline.title == "primary" {
                    r.strokeColor = UIColor(red: 0.0, green: 0.90, blue: 1.0, alpha: 1.0)
                    r.lineWidth = 6
                } else {
                    r.strokeColor = UIColor.systemGray.withAlphaComponent(0.6)
                    r.lineWidth = 4
                }
                r.lineCap = .round
                r.lineJoin = .round
                return r
            }
            return MKOverlayRenderer(overlay: overlay)
        }
    }
}

final class CachedOSMTileOverlay: MKTileOverlay {
    override func loadTile(at path: MKTileOverlayPath, result: @escaping (Data?, Error?) -> Void) {
        Task {
            let bytes = await TileCacheService.shared.getOrFetchTileBytes(z: path.z, x: path.x, y: path.y, allowNetwork: true)
            result(bytes, nil)
        }
    }
}

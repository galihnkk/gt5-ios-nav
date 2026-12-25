import UIKit
import CoreImage

/// Renders a crisp 360x360 heading-up OSM map PNG for Huawei Watch GT 5 (scaled to 466x466 AMOLED).
public enum WatchMapRenderer {
    private static let size = SharedConstants.mapRenderSize
    private static let tileSize: CGFloat = 256
    private static let ciContext = CIContext(options: nil)

    public static func renderMapPNG(
        userPos: GeoCoordinate,
        headingDeg: Double,
        route: [GeoCoordinate]?,
        waypoints: [GeoCoordinate] = [],
        zoom: Int = 16,
        darkMode: Bool = true
    ) async -> Data? {
        let z = max(SharedConstants.minZoom, min(SharedConstants.maxZoom, zoom))
        let cache = TileCacheService.shared
        let (userWorldX, userWorldY) = cache.latLonToWorldPx(lat: userPos.latitude, lon: userPos.longitude, zoom: z)
        let centerTileX = Int(floor(userWorldX / Double(tileSize)))
        let centerTileY = Int(floor(userWorldY / Double(tileSize)))

        var fetchedTiles: [(dx: Int, dy: Int, img: UIImage)] = []
        for dx in -1...1 {
            for dy in -1...1 {
                if let img = await cache.getOrFetchTileImage(z: z, x: centerTileX + dx, y: centerTileY + dy) {
                    let finalImg = darkMode ? (applyDarkFilter(to: img) ?? img) : img
                    fetchedTiles.append((dx, dy, finalImg))
                }
            }
        }

        let rendererFormat = UIGraphicsImageRendererFormat()
        rendererFormat.scale = 1.0
        rendererFormat.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size), format: rendererFormat)

        let image = renderer.image { ctx in
            let cg = ctx.cgContext
            let bgColor = darkMode
                ? UIColor(red: 0.03, green: 0.05, blue: 0.08, alpha: 1.0)
                : UIColor(red: 0.91, green: 0.93, blue: 0.96, alpha: 1.0)
            cg.setFillColor(bgColor.cgColor)
            cg.fill(CGRect(x: 0, y: 0, width: size, height: size))

            let cx = CGFloat(size) / 2.0
            let cy = CGFloat(size) * 0.58

            cg.saveGState()
            cg.translateBy(x: cx, y: cy)
            cg.rotate(by: CGFloat(-headingDeg * .pi / 180.0))
            cg.translateBy(x: -cx, y: -cy)

            // Draw OSM tiles
            for item in fetchedTiles {
                let tx = centerTileX + item.dx
                let ty = centerTileY + item.dy
                let drawX = CGFloat(Double(tx) * Double(tileSize) - userWorldX) + cx
                let drawY = CGFloat(Double(ty) * Double(tileSize) - userWorldY) + cy
                item.img.draw(in: CGRect(x: drawX, y: drawY, width: tileSize, height: tileSize))
            }

            // Draw route polyline with dark casing + bright core
            if let route = route, route.count >= 2 {
                let path = UIBezierPath()
                var started = false
                for pt in route {
                    let (wx, wy) = cache.latLonToWorldPx(lat: pt.latitude, lon: pt.longitude, zoom: z)
                    let sx = CGFloat(wx - userWorldX) + cx
                    let sy = CGFloat(wy - userWorldY) + cy
                    if abs(sx - cx) > 760 || abs(sy - cy) > 760 {
                        if started {
                            path.addLine(to: CGPoint(x: sx, y: sy))
                            started = false
                        }
                        continue
                    }
                    if !started {
                        path.move(to: CGPoint(x: sx, y: sy))
                        started = true
                    } else {
                        path.addLine(to: CGPoint(x: sx, y: sy))
                    }
                }
                path.lineCapStyle = .round
                path.lineJoinStyle = .round

                let casingColor = darkMode
                    ? UIColor(red: 0.0, green: 0.23, blue: 0.36, alpha: 1.0)
                    : UIColor(red: 0.04, green: 0.15, blue: 0.27, alpha: 1.0)
                cg.setStrokeColor(casingColor.cgColor)
                cg.setLineWidth(13)
                cg.addPath(path.cgPath)
                cg.strokePath()

                let coreColor = darkMode
                    ? UIColor(red: 0.0, green: 0.90, blue: 1.0, alpha: 1.0)
                    : UIColor(red: 0.10, green: 0.45, blue: 0.91, alpha: 1.0)
                cg.setStrokeColor(coreColor.cgColor)
                cg.setLineWidth(8)
                cg.addPath(path.cgPath)
                cg.strokePath()
            }

            // Draw waypoint dots
            for wp in waypoints {
                let (wx, wy) = cache.latLonToWorldPx(lat: wp.latitude, lon: wp.longitude, zoom: z)
                let sx = CGFloat(wx - userWorldX) + cx
                let sy = CGFloat(wy - userWorldY) + cy
                cg.setFillColor(UIColor.systemOrange.cgColor)
                cg.fillEllipse(in: CGRect(x: sx - 7, y: sy - 7, width: 14, height: 14))
                cg.setStrokeColor(UIColor.white.cgColor)
                cg.setLineWidth(2)
                cg.strokeEllipse(in: CGRect(x: sx - 7, y: sy - 7, width: 14, height: 14))
            }

            cg.restoreGState()

            // Center directional navigation puck
            let haloColor = darkMode
                ? UIColor(red: 0.0, green: 0.90, blue: 1.0, alpha: 0.32)
                : UIColor(red: 0.10, green: 0.45, blue: 0.91, alpha: 0.25)
            cg.setFillColor(haloColor.cgColor)
            cg.fillEllipse(in: CGRect(x: cx - 19, y: cy - 19, width: 38, height: 38))

            let arrow = UIBezierPath()
            arrow.move(to: CGPoint(x: cx, y: cy - 15))
            arrow.addLine(to: CGPoint(x: cx + 11, y: cy + 11))
            arrow.addLine(to: CGPoint(x: cx, y: cy + 5))
            arrow.addLine(to: CGPoint(x: cx - 11, y: cy + 11))
            arrow.close()
            cg.setFillColor(UIColor(red: 0.0, green: 1.0, blue: 0.53, alpha: 1.0).cgColor)
            cg.addPath(arrow.cgPath)
            cg.fillPath()
            cg.setStrokeColor(UIColor.white.cgColor)
            cg.setLineWidth(2.5)
            cg.addPath(arrow.cgPath)
            cg.strokePath()
        }

        return image.pngData()
    }

    private static func applyDarkFilter(to image: UIImage) -> UIImage? {
        guard let input = CIImage(image: image) else { return nil }
        let matrix = CIFilter(name: "CIColorMatrix")
        matrix?.setValue(input, forKey: kCIInputImageKey)
        matrix?.setValue(CIVector(x: -0.78, y: 0, z: 0, w: 0), forKey: "inputRVector")
        matrix?.setValue(CIVector(x: 0, y: -0.82, z: 0, w: 0), forKey: "inputGVector")
        matrix?.setValue(CIVector(x: 0, y: 0, z: -0.80, w: 0), forKey: "inputBVector")
        matrix?.setValue(CIVector(x: 0.80, y: 0.86, z: 0.92, w: 0), forKey: "inputBiasVector")
        guard let output = matrix?.outputImage,
              let cgImage = ciContext.createCGImage(output, from: input.extent) else {
            return nil
        }
        return UIImage(cgImage: cgImage)
    }
}

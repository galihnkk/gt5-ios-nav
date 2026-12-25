import Foundation
import UIKit

/// Shared disk + memory OpenStreetMap tile cache used by BOTH the iPhone MapView and Watch GT 5 PNG renderer.
public final class TileCacheService {
    public static let shared = TileCacheService()

    private let tileSize = 256.0
    private let memoryCache = NSCache<NSString, UIImage>()
    private let cacheRoot: URL
    private let lock = NSLock()
    private var cancelled = false

    private init() {
        memoryCache.countLimit = 120
        let docs = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        cacheRoot = docs.appendingPathComponent("offline_tiles", isDirectory: true)
        try? FileManager.default.createDirectory(at: cacheRoot, withIntermediateDirectories: true)
    }

    public func latLonToWorldPx(lat: Double, lon: Double, zoom: Int) -> (Double, Double) {
        let n = pow(2.0, Double(zoom))
        let x = (lon + 180.0) / 360.0 * n * tileSize
        let clampedLat = max(-85.0511, min(85.0511, lat))
        let rad = clampedLat * .pi / 180.0
        let y = (1.0 - log(tan(rad) + 1.0 / cos(rad)) / .pi) / 2.0 * n * tileSize
        return (x, y)
    }

    public func latLonToTile(lat: Double, lon: Double, zoom: Int) -> (x: Int, y: Int) {
        let (wx, wy) = latLonToWorldPx(lat: lat, lon: lon, zoom: zoom)
        return (Int(floor(wx / tileSize)), Int(floor(wy / tileSize)))
    }

    private func tileFileURL(z: Int, x: Int, y: Int) -> URL {
        cacheRoot
            .appendingPathComponent("\(z)", isDirectory: true)
            .appendingPathComponent("\(x)", isDirectory: true)
            .appendingPathComponent("\(y).png")
    }

    public func cachedTileBytes(z: Int, x: Int, y: Int) -> Data? {
        let maxTile = 1 << z
        guard y >= 0 && y < maxTile else { return nil }
        let wx = ((x % maxTile) + maxTile) % maxTile
        let url = tileFileURL(z: z, x: wx, y: y)
        if let data = try? Data(contentsOf: url), data.count > 100 {
            return data
        }
        return nil
    }

    public func getOrFetchTileBytes(z: Int, x: Int, y: Int, allowNetwork: Bool = true) async -> Data? {
        let maxTile = 1 << z
        guard y >= 0 && y < maxTile else { return nil }
        let wx = ((x % maxTile) + maxTile) % maxTile

        if let disk = cachedTileBytes(z: z, x: wx, y: y) {
            return disk
        }
        guard allowNetwork,
              let url = URL(string: "https://tile.openstreetmap.org/\(z)/\(wx)/\(y).png") else {
            return nil
        }
        var req = URLRequest(url: url, timeoutInterval: 6)
        req.setValue(SharedConstants.userAgent, forHTTPHeaderField: "User-Agent")

        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode),
              data.count > 100 else {
            return nil
        }
        let fileUrl = tileFileURL(z: z, x: wx, y: y)
        try? FileManager.default.createDirectory(at: fileUrl.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: fileUrl, options: .atomic)
        return data
    }

    public func getOrFetchTileImage(z: Int, x: Int, y: Int, allowNetwork: Bool = true) async -> UIImage? {
        let key = "\(z)/\(x)/\(y)" as NSString
        if let cached = memoryCache.object(forKey: key) {
            return cached
        }
        guard let bytes = await getOrFetchTileBytes(z: z, x: x, y: y, allowNetwork: allowNetwork),
              let img = UIImage(data: bytes) else {
            return nil
        }
        memoryCache.setObject(img, forKey: key)
        return img
    }

    public func downloadOfflineArea(
        center: GeoCoordinate,
        radiusKm: Double = 3.5,
        zooms: [Int] = [14, 15, 16],
        onProgress: @escaping (Int, Int) -> Void
    ) async -> (ok: Int, total: Int) {
        lock.lock(); cancelled = false; lock.unlock()
        let latDelta = radiusKm / 111.0
        let lonDelta = radiusKm / max(22.0, 111.0 * cos(center.latitude * .pi / 180.0))

        var set = Set<TileCoord>()
        for z in zooms {
            let (xMin, yMax) = latLonToTile(lat: center.latitude - latDelta, lon: center.longitude - lonDelta, zoom: z)
            let (xMax, yMin) = latLonToTile(lat: center.latitude + latDelta, lon: center.longitude + lonDelta, zoom: z)
            for tx in min(xMin, xMax)...max(xMin, xMax) {
                for ty in min(yMin, yMax)...max(yMin, yMax) {
                    set.insert(TileCoord(z: z, x: tx, y: ty))
                }
            }
        }
        return await downloadSet(Array(set), onProgress: onProgress)
    }

    public func downloadOfflineRoute(
        route: [GeoCoordinate],
        zooms: [Int] = [15, 16],
        onProgress: @escaping (Int, Int) -> Void
    ) async -> (ok: Int, total: Int) {
        lock.lock(); cancelled = false; lock.unlock()
        var set = Set<TileCoord>()
        let step = max(1, route.count / 120)
        var i = 0
        while i < route.count {
            let pt = route[i]
            for z in zooms {
                let (cx, cy) = latLonToTile(lat: pt.latitude, lon: pt.longitude, zoom: z)
                for dx in -1...1 {
                    for dy in -1...1 {
                        set.insert(TileCoord(z: z, x: cx + dx, y: cy + dy))
                    }
                }
            }
            i += step
        }
        return await downloadSet(Array(set.prefix(360)), onProgress: onProgress)
    }

    private func downloadSet(_ tiles: [TileCoord], onProgress: @escaping (Int, Int) -> Void) async -> (Int, Int) {
        let total = tiles.count
        var done = 0
        var ok = 0
        onProgress(0, total)
        for t in tiles {
            lock.lock(); let stop = cancelled; lock.unlock()
            if stop { break }
            let existed = cachedTileBytes(z: t.z, x: t.x, y: t.y) != nil
            if await getOrFetchTileBytes(z: t.z, x: t.x, y: t.y, allowNetwork: true) != nil {
                ok += 1
            }
            done += 1
            onProgress(done, total)
            if !existed {
                try? await Task.sleep(nanoseconds: 65_000_000)
            }
        }
        return (ok, total)
    }

    public func cancelDownload() {
        lock.lock(); cancelled = true; lock.unlock()
    }

    public func cacheStats() -> (count: Int, sizeMB: Double) {
        let fm = FileManager.default
        guard let en = fm.enumerator(at: cacheRoot, includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey]) else {
            return (0, 0)
        }
        var count = 0
        var bytes: Int64 = 0
        for case let url as URL in en {
            if url.pathExtension == "png",
               let values = try? url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
               values.isRegularFile == true {
                count += 1
                bytes += Int64(values.fileSize ?? 0)
            }
        }
        return (count, Double(bytes) / (1024.0 * 1024.0))
    }

    public func clearCache() {
        memoryCache.removeAllObjects()
        try? FileManager.default.removeItem(at: cacheRoot)
        try? FileManager.default.createDirectory(at: cacheRoot, withIntermediateDirectories: true)
    }

    private struct TileCoord: Hashable {
        let z: Int
        let x: Int
        let y: Int
    }
}

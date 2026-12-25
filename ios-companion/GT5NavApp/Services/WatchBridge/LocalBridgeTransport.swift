import Foundation
import Network

/// Built-in zero-dependency HTTP bridge on 127.0.0.1:8765 using Apple Network.framework.
/// Endpoints:
/// - GET  /health
/// - GET  /nav
/// - GET  /map.png
/// - GET  /tile/{z}/{x}/{y}.png   (shared offline tile cache!)
/// - POST /command                (JSON WatchCommand from watch/simulator/HuaSideload)
public final class LocalBridgeTransport: WatchTransportProtocol {
    public let kind: WatchTransportKind = .localBridge
    public private(set) var isConnected: Bool = false
    public private(set) var statusMessage: String = "Bridge :8765 mati"
    public var onCommandReceived: ((WatchCommand) -> Void)?

    private var listener: NWListener?
    private let queue = DispatchQueue(label: "id.gt5nav.localbridge", qos: .userInitiated)
    private let lock = NSLock()
    private var latestNavJSON: Data = WatchNavPayload.idle().toJSONData() ?? Data("{}".utf8)
    private var latestMapPNG: Data?
    private var latestMapSeq: Int = 0
    private var lastClientRequest: Date = .distantPast

    public init() {}

    public func start() {
        stop()
        do {
            let params = NWParameters.tcp
            params.allowLocalEndpointReuse = true
            let port = NWEndpoint.Port(rawValue: SharedConstants.localServerPort)!
            let listener = try NWListener(using: params, on: port)
            listener.stateUpdateHandler = { [weak self] state in
                guard let self = self else { return }
                switch state {
                case .ready:
                    self.statusMessage = "Bridge aktif di :\(SharedConstants.localServerPort)"
                case .failed(let err):
                    self.statusMessage = "Bridge gagal: \(err.localizedDescription)"
                    self.isConnected = false
                default:
                    break
                }
            }
            listener.newConnectionHandler = { [weak self] conn in
                self?.handle(conn)
            }
            listener.start(queue: queue)
            self.listener = listener
        } catch {
            statusMessage = "Gagal start bridge: \(error.localizedDescription)"
        }
    }

    public func stop() {
        listener?.cancel()
        listener = nil
        isConnected = false
        statusMessage = "Bridge :8765 mati"
    }

    public func sendNavPayload(_ payload: WatchNavPayload) {
        if let data = payload.toJSONData() {
            lock.lock()
            latestNavJSON = data
            lock.unlock()
        }
        isConnected = Date().timeIntervalSince(lastClientRequest) <= 6.0
        if isConnected {
            statusMessage = "Watch / Bridge terhubung (:\(SharedConstants.localServerPort))"
        }
    }

    public func sendMapPNG(_ pngData: Data, seq: Int) {
        lock.lock()
        latestMapPNG = pngData
        latestMapSeq = seq
        lock.unlock()
    }

    private func handle(_ conn: NWConnection) {
        conn.start(queue: queue)
        receiveRequest(conn, buffer: Data()) { [weak self] data in
            guard let self = self, let data = data, let raw = String(data: data, encoding: .utf8) else {
                conn.cancel()
                return
            }
            let lines = raw.components(separatedBy: "\r\n")
            let requestParts = (lines.first ?? "").split(separator: " ")
            let method = requestParts.count > 0 ? String(requestParts[0]) : "GET"
            let path = requestParts.count > 1 ? String(requestParts[1]) : "/nav"
            let bodyString = raw.components(separatedBy: "\r\n\r\n").dropFirst().joined(separator: "\r\n\r\n")

            if method == "OPTIONS" {
                self.sendResponse(conn: conn, status: "204 No Content", contentType: "text/plain", body: Data())
                return
            }

            self.lock.lock()
            self.lastClientRequest = Date()
            self.isConnected = true
            let navCopy = self.latestNavJSON
            let mapCopy = self.latestMapPNG
            let seqCopy = self.latestMapSeq
            self.lock.unlock()

            if path.hasPrefix("/health") {
                let health = Data("{\"ok\":true,\"version\":2,\"mapSeq\":\(seqCopy)}".utf8)
                self.sendResponse(conn: conn, status: "200 OK", contentType: "application/json", body: health)
            } else if path.hasPrefix("/command") && method == "POST" {
                if let bodyData = bodyString.data(using: .utf8),
                   let cmd = try? JSONDecoder().decode(WatchCommand.self, from: bodyData) {
                    self.onCommandReceived?(cmd)
                    self.sendResponse(conn: conn, status: "200 OK", contentType: "application/json", body: Data("{\"ok\":true}".utf8))
                } else {
                    self.sendResponse(conn: conn, status: "400 Bad Request", contentType: "application/json", body: Data("{\"ok\":false}".utf8))
                }
            } else if path.hasPrefix("/map.png") {
                if let mapCopy = mapCopy {
                    self.sendResponse(conn: conn, status: "200 OK", contentType: "image/png", body: mapCopy)
                } else {
                    self.sendResponse(conn: conn, status: "404 Not Found", contentType: "text/plain", body: Data())
                }
            } else if path.hasPrefix("/tile/") {
                let clean = path
                    .replacingOccurrences(of: "/tile/", with: "")
                    .components(separatedBy: "?").first ?? ""
                let parts = clean.replacingOccurrences(of: ".png", with: "").split(separator: "/")
                if parts.count == 3,
                   let z = Int(parts[0]), let x = Int(parts[1]), let y = Int(parts[2]) {
                    Task {
                        let bytes = await TileCacheService.shared.getOrFetchTileBytes(z: z, x: x, y: y, allowNetwork: true)
                        if let bytes = bytes {
                            self.sendResponse(conn: conn, status: "200 OK", contentType: "image/png", body: bytes)
                        } else {
                            self.sendResponse(conn: conn, status: "404 Not Found", contentType: "text/plain", body: Data())
                        }
                    }
                } else {
                    self.sendResponse(conn: conn, status: "400 Bad Request", contentType: "text/plain", body: Data())
                }
            } else {
                self.sendResponse(conn: conn, status: "200 OK", contentType: "application/json; charset=utf-8", body: navCopy)
            }
        }
    }

    /// Accumulates TCP chunks until the headers and the full Content-Length body have arrived.
    private func receiveRequest(_ conn: NWConnection, buffer: Data, completion: @escaping (Data?) -> Void) {
        conn.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] chunk, _, isComplete, error in
            guard let self = self else {
                conn.cancel()
                return
            }
            let received = buffer + (chunk ?? Data())
            if Self.isRequestComplete(received) {
                completion(received)
            } else if isComplete || error != nil || received.count > 65536 {
                completion(nil)
            } else {
                self.receiveRequest(conn, buffer: received, completion: completion)
            }
        }
    }

    private static func isRequestComplete(_ data: Data) -> Bool {
        guard let headerEnd = data.range(of: Data("\r\n\r\n".utf8)) else { return false }
        let headers = String(decoding: data[..<headerEnd.lowerBound], as: UTF8.self).lowercased()
        let contentLength = headers.components(separatedBy: "\r\n")
            .first { $0.hasPrefix("content-length:") }
            .flatMap { Int($0.dropFirst("content-length:".count).trimmingCharacters(in: .whitespaces)) } ?? 0
        return data.count - headerEnd.upperBound >= contentLength
    }

    private func sendResponse(conn: NWConnection, status: String, contentType: String, body: Data) {
        let header = """
        HTTP/1.1 \(status)\r
        Content-Type: \(contentType)\r
        Access-Control-Allow-Origin: *\r
        Access-Control-Allow-Methods: GET, POST, OPTIONS\r
        Access-Control-Allow-Headers: Content-Type\r
        Cache-Control: no-store\r
        Content-Length: \(body.count)\r
        Connection: close\r
        \r

        """
        var packet = Data(header.utf8)
        packet.append(body)
        conn.send(content: packet, completion: .contentProcessed { _ in
            conn.cancel()
        })
    }
}

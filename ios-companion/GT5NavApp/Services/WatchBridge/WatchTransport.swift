import Foundation

public protocol WatchTransportProtocol: AnyObject {
    var kind: WatchTransportKind { get }
    var isConnected: Bool { get }
    var statusMessage: String { get }
    var onCommandReceived: ((WatchCommand) -> Void)? { get set }

    func start()
    func stop()
    func sendNavPayload(_ payload: WatchNavPayload)
    func sendMapPNG(_ pngData: Data, seq: Int)
}

public final class WatchBridgeCoordinator: ObservableObject {
    @Published public private(set) var isConnected: Bool = false
    @Published public private(set) var statusText: String = "Menunggu koneksi..."
    @Published public private(set) var lastWatchHeartRate: Int?
    @Published public private(set) var lastSyncDate: Date?
    @Published public private(set) var lastMapSeqSent: Int = 0

    public var onCommand: ((WatchCommand) -> Void)?

    private let wearEngine = WearEngineTransport()
    private let localBridge = LocalBridgeTransport()
    private let notifRelay = WatchNotificationRelay()
    private var activeKind: WatchTransportKind = .localBridge
    private var heartbeatTimer: Timer?

    public init() {
        wireCallbacks(wearEngine)
        wireCallbacks(localBridge)
    }

    private func wireCallbacks(_ transport: WatchTransportProtocol) {
        transport.onCommandReceived = { [weak self] cmd in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.lastSyncDate = Date()
                if cmd.cmd == "TELEMETRY", let hr = cmd.hr, hr > 0 {
                    self.lastWatchHeartRate = hr
                }
                self.onCommand?(cmd)
            }
        }
    }

    public func configure(kind: WatchTransportKind, notifRelayEnabled: Bool) {
        activeKind = kind
        wearEngine.stop()
        localBridge.stop()

        switch kind {
        case .wearEngine:
            wearEngine.start()
        case .localBridge:
            localBridge.start()
        case .notificationOnly:
            notifRelay.requestAuthorization()
        }
        if notifRelayEnabled {
            notifRelay.requestAuthorization()
        }

        heartbeatTimer?.invalidate()
        heartbeatTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            self?.refreshStatus()
        }
        refreshStatus()
    }

    public func stop() {
        heartbeatTimer?.invalidate()
        heartbeatTimer = nil
        wearEngine.stop()
        localBridge.stop()
        isConnected = false
        statusText = "Berhenti"
    }

    public func pushNav(_ payload: WatchNavPayload, allowNotificationRelay: Bool) {
        // Always keep local HTTP server updated for simulator/debugging
        localBridge.sendNavPayload(payload)

        if activeKind == .wearEngine {
            wearEngine.sendNavPayload(payload)
        }
        if allowNotificationRelay || activeKind == .notificationOnly {
            notifRelay.sendTurnNotificationIfNeeded(payload: payload)
        }
        refreshStatus()
    }

    public func pushMapPNG(_ data: Data, seq: Int) {
        lastMapSeqSent = seq
        localBridge.sendMapPNG(data, seq: seq)
        if activeKind == .wearEngine {
            wearEngine.sendMapPNG(data, seq: seq)
        }
    }

    private func refreshStatus() {
        let connected: Bool
        let status: String
        switch activeKind {
        case .wearEngine:
            connected = wearEngine.isConnected
            status = wearEngine.statusMessage
        case .localBridge:
            connected = localBridge.isConnected
            status = localBridge.statusMessage
        case .notificationOnly:
            connected = true
            status = "Mode Notifikasi Huawei Health Aktif"
        }
        // Publish only real changes: this runs on every tick and would redraw the whole UI
        if isConnected != connected { isConnected = connected }
        if statusText != status { statusText = status }
    }
}

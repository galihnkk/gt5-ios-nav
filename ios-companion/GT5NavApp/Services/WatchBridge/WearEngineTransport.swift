import Foundation

#if HAS_HUAWEI_WEAR_ENGINE
import WearEngineSDK
#endif

/// Official Huawei Wear Engine iOS SDK (v1.0.0.305) transport adapter.
///
/// Setup:
/// 1. Download `iOS_WearEngineSDK_1.0.0.305.zip` from Huawei Developer Docs.
/// 2. Add `WearEngineSDK.xcframework` into Xcode Frameworks & Embed.
/// 3. Add `HAS_HUAWEI_WEAR_ENGINE` (no `-D` prefix) to `SWIFT_ACTIVE_COMPILATION_CONDITIONS` in `project.yml`.
/// 4. Fill `SharedConstants.huaweiAppId`, `huaweiSchemeSecret`, and `watchAppFingerprint`.
public final class WearEngineTransport: WatchTransportProtocol {
    public let kind: WatchTransportKind = .wearEngine
    public private(set) var isConnected: Bool = false
    public private(set) var statusMessage: String = "Wear Engine belum aktif"
    public var onCommandReceived: ((WatchCommand) -> Void)?

    #if HAS_HUAWEI_WEAR_ENGINE
    private var pairedDevice: WESDevice?
    private let p2pClient = WESP2PClient()
    private let deviceClient = WESDeviceClient()
    private let authClient = WESAuthClient()
    #endif

    public init() {}

    public func start() {
        #if HAS_HUAWEI_WEAR_ENGINE
        statusMessage = "Meminta izin Wear Engine..."
        authClient.checkPermission(.deviceManager) { [weak self] granted, err in
            guard let self = self else { return }
            if !granted {
                self.statusMessage = "Izin Wear Engine ditolak: \(err?.localizedDescription ?? "-")"
                return
            }
            self.discoverWatch()
        }
        #else
        isConnected = false
        statusMessage = "WearEngineSDK.xcframework belum di-link (gunakan Local Bridge / Notifikasi)"
        #endif
    }

    public func stop() {
        #if HAS_HUAWEI_WEAR_ENGINE
        if let dev = pairedDevice {
            p2pClient.unRegisterReceiver(dev, srcInfo: makeSrcInfo(), destInfo: makeDestInfo()) { _ in }
        }
        pairedDevice = nil
        #endif
        isConnected = false
        statusMessage = "Wear Engine dihentikan"
    }

    public func sendNavPayload(_ payload: WatchNavPayload) {
        #if HAS_HUAWEI_WEAR_ENGINE
        guard let dev = pairedDevice, let data = payload.toJSONData() else { return }
        let msg = WESMessage()
        msg.data = data
        msg.type = .message
        p2pClient.send(dev, message: msg, srcInfo: makeSrcInfo(), destInfo: makeDestInfo()) { [weak self] code, _ in
            self?.isConnected = (code == .commSuccess)
        }
        #endif
    }

    public func sendMapPNG(_ pngData: Data, seq: Int) {
        #if HAS_HUAWEI_WEAR_ENGINE
        guard let dev = pairedDevice else { return }
        let slot = seq % 2
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("gt5_map_\(slot).png")
        try? pngData.write(to: url, options: .atomic)
        let msg = WESMessage()
        msg.type = .file
        msg.filePath = url.path
        msg.fileName = "gt5_map_\(slot).png"
        p2pClient.send(dev, message: msg, srcInfo: makeSrcInfo(), destInfo: makeDestInfo()) { _, _ in }
        #endif
    }

    #if HAS_HUAWEI_WEAR_ENGINE
    private func discoverWatch() {
        deviceClient.getBondedDevices { [weak self] devices, err in
            guard let self = self else { return }
            guard let list = devices as? [WESDevice], let watch = list.first(where: { $0.isConnected }) ?? list.first else {
                self.isConnected = false
                self.statusMessage = "Watch GT 5 tidak ditemukan di Huawei Health"
                return
            }
            self.pairedDevice = watch
            self.isConnected = watch.isConnected
            self.statusMessage = watch.isConnected ? "Terhubung: \(watch.name ?? "Watch GT 5")" : "Terputus: \(watch.name ?? "Watch GT 5")"
            self.registerReceiver(for: watch)
        }
    }

    private func registerReceiver(for device: WESDevice) {
        p2pClient.registerReceiver(device, srcInfo: makeSrcInfo(), destInfo: makeDestInfo()) { [weak self] code, message in
            guard let self = self, code == .commSuccess, let data = message?.data else { return }
            if let cmd = try? JSONDecoder().decode(WatchCommand.self, from: data) {
                self.onCommandReceived?(cmd)
            }
        }
    }

    private func makeSrcInfo() -> WESPeerInfo {
        let info = WESPeerInfo()
        info.pkgName = SharedConstants.appBundleId
        info.fingerprint = SharedConstants.huaweiSchemeSecret
        return info
    }

    private func makeDestInfo() -> WESPeerInfo {
        let info = WESPeerInfo()
        info.pkgName = SharedConstants.watchBundleId
        info.fingerprint = SharedConstants.watchAppFingerprint
        return info
    }
    #endif
}

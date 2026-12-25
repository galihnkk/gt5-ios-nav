import Foundation

public enum SharedConstants {
    public static let appBundleId = "id.gt5nav.ios"
    public static let watchBundleId = "id.gt5nav.watch"
    /// Replace with your Huawei Wear Engine watch app certificate fingerprint
    public static let watchAppFingerprint = "REPLACE_WITH_WATCH_APP_FINGERPRINT"
    /// Replace with your Huawei AppGallery Connect iOS App ID & Scheme Secret (for Wear Engine SDK)
    public static let huaweiAppId = "REPLACE_WITH_HUAWEI_APP_ID"
    public static let huaweiSchemeUrl = "gt5nav://wearengine"
    public static let huaweiSchemeSecret = "REPLACE_WITH_SCHEME_SECRET"

    public static let localServerPort: UInt16 = 8765
    public static let protocolVersion = 2
    public static let watchScreenSize = 466
    public static let mapRenderSize = 360
    public static let minZoom = 14
    public static let maxZoom = 18
    public static let defaultZoom = 16
    public static let userAgent = "GT5NavPro/1.0 (iOS; id.gt5nav.ios)"
}

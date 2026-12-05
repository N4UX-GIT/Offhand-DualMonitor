import Foundation

public enum TitleBarHeight {
    public static func sdkMajorVersion(from sdkName: String?) -> Int? {
        guard var trimmed = sdkName?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              !trimmed.isEmpty else { return nil }
        if trimmed.hasPrefix("macosx") {
            trimmed = String(trimmed.dropFirst("macosx".count))
        }
        let digits = trimmed.prefix { $0.isASCII && $0.isNumber }
        guard !digits.isEmpty else { return nil }
        return Int(digits)
    }

    public static func points(sdkName: String?, systemStandard: Double,
                              assumeCompatibilityWhenUnknown: Bool = false) -> Double {
        guard systemStandard.isFinite, systemStandard > 0 else { return 0 }
        if systemStandard <= 28 { return systemStandard }
        if let major = sdkMajorVersion(from: sdkName) {
            return major < 26 ? 28 : systemStandard
        }
        return assumeCompatibilityWhenUnknown ? 28 : systemStandard
    }

    public static func forBundle(_ bundleURL: URL?, systemStandard: Double,
                                 assumeCompatibilityWhenUnknown: Bool = true) -> Double {
        let sdkName: String?
        if let plistURL = bundleURL?.appendingPathComponent("Contents/Info.plist"),
           let info = NSDictionary(contentsOf: plistURL) {
            sdkName = info["DTSDKName"] as? String
        } else {
            sdkName = nil
        }
        return points(sdkName: sdkName, systemStandard: systemStandard,
                      assumeCompatibilityWhenUnknown: assumeCompatibilityWhenUnknown)
    }
}

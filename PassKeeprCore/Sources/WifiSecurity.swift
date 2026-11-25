import Foundation

public enum WifiSecurity: String, Codable, CaseIterable, Hashable {
    case none = "nopass"
    case wep = "WEP"
    case wpa = "WPA"

    public var displayName: String {
        switch self {
        case .none: return "None"
        case .wep: return "WEP"
        case .wpa: return "WPA/WPA2"
        }
    }
}

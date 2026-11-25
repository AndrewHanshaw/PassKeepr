import Foundation

public enum QrCodeType: Codable, CustomStringConvertible, CaseIterable {
    case standard
    case wifi
    case vcard

    public var description: String {
        switch self {
        case .standard: return "Standard"
        case .wifi: return "Wi-Fi"
        case .vcard: return "vCard"
        }
    }
}

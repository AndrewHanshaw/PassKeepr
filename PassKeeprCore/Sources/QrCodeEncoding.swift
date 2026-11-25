import Foundation

public enum QrCodeEncoding: Codable, CustomStringConvertible, CaseIterable {
    case ascii
    case utf8
    case unicode

    public func toStringEncoding() -> String.Encoding {
        switch self {
        case .ascii: return .ascii
        case .utf8: return .utf8
        case .unicode: return .unicode
        }
    }

    public var ianaEncodingName: String {
        switch self {
        case .ascii: return "us-ascii"
        case .utf8: return "utf-8"
        case .unicode: return "utf-16"
        }
    }

    public func isCompatible(with string: String) -> Bool {
        string.data(using: toStringEncoding()) != nil
    }

    public static func minimumEncoding(for string: String) -> QrCodeEncoding {
        if string.data(using: .ascii) != nil { return .ascii }
        if string.data(using: .utf8) != nil { return .utf8 }
        return .unicode
    }

    public var description: String {
        switch self {
        case .ascii: return "ASCII"
        case .utf8: return "UTF-8"
        case .unicode: return "Unicode"
        }
    }
}

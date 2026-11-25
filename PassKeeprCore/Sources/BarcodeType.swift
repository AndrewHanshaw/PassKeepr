import Foundation

public enum BarcodeType: Codable, CustomStringConvertible, Identifiable, CaseIterable {
    case none
    case code128 // natively supported by PassKit
    case code93
    case code39
    case upce
    case upca
    case ean13
    case ean8
    case itf
    case pdf417 // natively supported by PassKit
    case qr

    public var description: String {
        switch self {
        case .none: return "None"
        case .code128: return "Code 128"
        case .code93: return "Code 93"
        case .code39: return "Code 39"
        case .upce: return "UPC-E"
        case .upca: return "UPC-A"
        case .ean13: return "EAN-13"
        case .ean8: return "EAN-8"
        case .itf: return "ITF (or I2of5)"
        case .pdf417: return "PDF417"
        case .qr: return "QR Code"
        }
    }

    public var id: Self { self }
}

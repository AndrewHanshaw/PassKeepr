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

    public func isEnteredBarcodeValueValid(string: String) -> Bool {
        switch self {
        case BarcodeType.none:
            return false
        case BarcodeType.code128:
            let regex = /^[ -~]+$/
            return string.firstMatch(of: regex) != nil
        case BarcodeType.code39, BarcodeType.code93:
            let regex = /^[0-9a-zA-Z \-$%.\/+]+$/
            return string.firstMatch(of: regex) != nil
        case BarcodeType.upce:
            let regex = /^[0-9]{6}$/
            return string.firstMatch(of: regex) != nil
        case BarcodeType.upca:
            let regex = /^[0-9]{12}$/
            return string.firstMatch(of: regex) != nil
        case BarcodeType.ean13:
            let regex = /^[0-9]{13}$/
            return string.firstMatch(of: regex) != nil
        case BarcodeType.ean8:
            let regex = /^[0-9]{8}$/
            return string.firstMatch(of: regex) != nil
        case BarcodeType.itf:
            let regex = /^([0-9]{2}){1,13}$/
            return string.firstMatch(of: regex) != nil
        case BarcodeType.pdf417:
            let regex = /^[ -~]+$/
            return string.firstMatch(of: regex) != nil
        case BarcodeType.qr:
            let regex = /^.+$/
            return string.firstMatch(of: regex) != nil
        }
    }

    // True for every symbology that can only encode ASCII. QR (and `none`) accept arbitrary text.
    public var acceptsOnlyASCII: Bool {
        switch self {
        case BarcodeType.qr, BarcodeType.none:
            return false
        default:
            return true
        }
    }

    public func doesBarcodeUseStripImage() -> Bool {
        switch self {
        case BarcodeType.code128, BarcodeType.qr, BarcodeType.pdf417, BarcodeType.none:
            return false
        default:
            return true
        }
    }

    public func toBarcodeCategory() -> BarcodeCategory {
        switch self {
        case .none: return BarcodeCategory.none
        case .code128: return BarcodeCategory.oneDimensional
        case .code93: return BarcodeCategory.oneDimensional
        case .code39: return BarcodeCategory.oneDimensional
        case .upce: return BarcodeCategory.oneDimensional
        case .upca: return BarcodeCategory.oneDimensional
        case .ean13: return BarcodeCategory.oneDimensional
        case .ean8: return BarcodeCategory.oneDimensional
        case .itf: return BarcodeCategory.oneDimensional
        case .pdf417: return BarcodeCategory.oneDimensional
        case .qr: return BarcodeCategory.twoDimensional
        }
    }
}

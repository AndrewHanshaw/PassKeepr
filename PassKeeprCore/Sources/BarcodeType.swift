import Foundation

public enum BarcodeType: Codable, Identifiable, CaseIterable {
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
}

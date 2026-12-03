import PassKeeprCore

// User-facing names for PassKeeprCore enums. Kept in the app so they're extracted into Localizable.xcstrings.
// Technical names (ASCII, WEP, Code 128, ...) are intentionally not localized.

extension BarcodeType {
    var localizedName: String {
        switch self {
        case .none: String(localized: "None")
        case .code128: "Code 128"
        case .code93: "Code 93"
        case .code39: "Code 39"
        case .upce: "UPC-E"
        case .upca: "UPC-A"
        case .ean13: "EAN-13"
        case .ean8: "EAN-8"
        case .itf: "ITF (or I2of5)"
        case .pdf417: "PDF417"
        case .qr: String(localized: "QR Code")
        }
    }
}

extension ImageType {
    var localizedName: String {
        switch self {
        case .photo: String(localized: "Photo")
        case .emoji: String(localized: "Emoji")
        case .symbol: String(localized: "Symbol")
        case .none: String(localized: "None")
        }
    }
}

extension QrCodeType {
    var localizedName: String {
        switch self {
        case .standard: String(localized: "Standard")
        case .wifi: "Wi-Fi"
        case .vcard: "vCard"
        }
    }
}

extension QrCodeEncoding {
    var localizedName: String {
        switch self {
        case .ascii: "ASCII"
        case .utf8: "UTF-8"
        case .unicode: String(localized: "Unicode")
        }
    }
}

extension WifiSecurity {
    var localizedName: String {
        switch self {
        case .none: String(localized: "None")
        case .wep: "WEP"
        case .wpa: "WPA/WPA2"
        }
    }
}

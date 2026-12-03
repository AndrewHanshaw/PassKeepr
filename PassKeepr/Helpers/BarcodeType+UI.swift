import PassKeeprCore
import SwiftUI

extension BarcodeType {
    func info() -> String {
        switch self {
        case .code128:
            String(localized: "Code 128 barcodes may contain any standard ASCII character")
        case .code93:
            String(localized: "Code 93 barcodes may contain 0-9, A-Z, spaces, and the following special characters: - . $ / + %")
        case .code39:
            String(localized: "Code 39 barcodes may contain 0-9, A-Z, spaces, and the following special characters: - . $ / + %")
        case .upce:
            String(localized: "UPC-E barcodes must contain exactly 6 digits")
        case .upca:
            String(localized: "UPC-A barcodes must contain exactly 12 digits")
        case .pdf417:
            String(localized: "PDF-417 barcodes may contain any standard ASCII character")
        case .ean13:
            String(localized: "EAN-13 barcodes must contain exactly 13 digits")
        case .ean8:
            String(localized: "EAN-8 barcodes must contain exactly 8 digits")
        case .itf:
            String(localized: "ITF (Interleaved 2 of 5, including ITF-14) barcodes must contain an even number of digits, from 2 to 26")
        case .qr, .none:
            "default text"
        }
    }

    func keyboardType() -> UIKeyboardType {
        switch self {
        case .qr, .none:
            // Any text is allowed
            return .default
        case .code128, .code39, .code93, .pdf417:
            return .asciiCapable
        case .upce, .upca, .ean13, .ean8, .itf:
            // Not .numberPad: in some locales that shows non-ASCII numerals (e.g. Arabic-Indic), which can't be encoded.
            return .asciiCapableNumberPad
        }
    }
}

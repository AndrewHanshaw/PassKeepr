import Foundation

public extension String {
    // Replaces decimal digits from other scripts (Arabic-Indic, fullwidth, ...) with ASCII 0-9.
    // Every other character is left unchanged.
    func normalizingDigitsToASCII() -> String {
        var scalars = String.UnicodeScalarView()
        for scalar in unicodeScalars {
            if !scalar.isASCII,
               scalar.properties.generalCategory == .decimalNumber,
               let value = scalar.properties.numericValue,
               (0 ... 9).contains(value)
            {
                scalars.append(Unicode.Scalar(UInt8(48 + Int(value))))
            } else {
                scalars.append(scalar)
            }
        }
        return String(scalars)
    }
}

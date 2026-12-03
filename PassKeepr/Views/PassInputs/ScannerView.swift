import PassKeeprCore
import SwiftUI
import Vision
import VisionKit

struct ScannerView: View {
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    @Binding var scannedData: String
    @Binding var scannedBarcodeType: BarcodeType?
    @Binding var showScanner: Bool

    @State private var tempScanData = ""
    @State private var tempScanBarcodeType: BarcodeType?

    private var isLandscape: Bool {
        verticalSizeClass == .compact
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            if DataScannerViewController.isSupported && DataScannerViewController.isAvailable {
                CodeScanner(
                    shouldStartScanning: $showScanner,
                    scannedText: $tempScanData,
                    scannedBarcodeType: $tempScanBarcodeType,
                    dataToScanFor: [.barcode(symbologies: [.qr, .code128, .upce, .ean13, .code39, .code93, .ean8, .itf14, .i2of5, .pdf417])]
                )
            } else if !DataScannerViewController.isSupported {
                VStack(alignment: .center) {
                    Text("This device doesn't support the DataScannerViewController")
                }
                .background(Color(UIColor.secondarySystemBackground))
            } else {
                VStack(alignment: .center) {
                    Text("Camera is not available")
                }
                .background(Color(UIColor.secondarySystemBackground))
            }

            VStack(spacing: 20) {
                var displayedString: String {
                    if tempScanData.isEmpty || (tempScanBarcodeType == nil) {
                        return "Tap a highlighted barcode to select it"
                    } else {
                        if let symbologyDescription = tempScanBarcodeType?.localizedName {
                            return "\(tempScanData)\n\(symbologyDescription)"
                        } else {
                            return "-"
                        }
                    }
                }

                if #available(iOS 26.0, *) {
                    Text(displayedString)
                        .font(.system(size: 18))
                        .multilineTextAlignment(.center)
                        .padding()
                        .glassEffect()
                        .id(displayedString)
                        .transition(.opacity)
                        .animation(.smooth, value: displayedString)
                } else {
                    Text(displayedString)
                        .font(.system(size: 18))
                        .multilineTextAlignment(.center)
                        .padding()
                        .background(Color(UIColor.tertiarySystemBackground))
                        .cornerRadius(10)
                        .transition(.opacity)
                }

                Button("Insert") {
                    scannedData = tempScanData
                    scannedBarcodeType = tempScanBarcodeType
                    showScanner.toggle()
                }
                .font(.system(size: 18))
                .controlSize(.large)
                .padding(16)
                .accentColorProminentButtonStyleIfAvailable()
            }
            .padding(.bottom, isLandscape ? 10 : 100)
        }
    }
}

#Preview {
    ScannerView(scannedData: .constant("asdfasdfasdfasdfasdfasdfasdfasdfasdfasdfasdfasdfasdfasdfasdfasdfasdfasdf"), scannedBarcodeType: .constant(BarcodeType.code39), showScanner: .constant(true))
}

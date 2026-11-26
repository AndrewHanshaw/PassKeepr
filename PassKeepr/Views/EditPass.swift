import PassKeeprCore
import PassKit
import SwiftUI

struct EditPass: View {
    @EnvironmentObject var modelData: ModelData
    @EnvironmentObject var passSigner: pkPassSigner
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    // Pass object passed into this view.
    // We want to update this object when the save button is pressed
    @Binding var objectToEdit: PassObject

    // Pass object created by this view.
    // This is @State because this view owns this PassObject
    // Changes are committed to objectToEdit (and modelData) automatically via auto-save.
    @State private var tempObject: PassObject = .init()
    @State private var shouldShowSheet: Bool = false
    @State private var showAlert: Bool = false
    @State private var alertMessage: String = ""
    @State private var isEditingTitle = false
    @State private var renameText = ""

    let isNewPass: Bool
    let shouldProvideOwnNavigation: Bool

    @State private var hasEditPassButtonBeenPressed = false
    @State private var textSize: CGSize = CGSizeZero

    @FocusState private var isTextFieldFocused: Bool

    @State private var isWalletSupported = false
    // Tracks the pass group at the time of last successful sign, to detect group changes for Wallet cleanup.
    @State private var previouslySignedGroup: Int = -1
    @State private var isCustomizeLogoImagePresented = false
    @State private var isCustomizePassBackgroundPresented = false
    @State private var isCustomizeStripImagePresented = false
    @State private var isCustomizeThumbnailImagePresented = false
    @State private var isCustomizeBarcodePresented = false
    @State private var isCustomizeQrCodePresented = false
    @State private var isCustomizeIconImagePresented = false

    // Track if the full toolbar menu fits in the available space
    @State private var toolbarFits = true

    // On init, set the temp object owned by this view equal to the
    // one passed in via @Binding
    init(objectToEdit: Binding<PassObject>, isNewPass: Bool, shouldProvideOwnNavigation: Bool = true) {
        _objectToEdit = objectToEdit
        self.isNewPass = isNewPass
        self.shouldProvideOwnNavigation = shouldProvideOwnNavigation
        _tempObject = State(initialValue: objectToEdit.wrappedValue)
    }

    @Environment(\.presentationMode) var presentationMode: Binding<PresentationMode>

    var body: some View {
        if shouldProvideOwnNavigation {
            NavigationStack { content }
        } else {
            content
        }
    }

    // On iPhone, verticalSizeClass reflects interface orientation and is available
    // synchronously from the first render, unlike onGeometryChange-based measurement
    // (which starts with a wrong guess and corrects a frame later, causing the pass
    // card's own size-dependent layout to sometimes latch onto the wrong initial width).
    private var isLandscape: Bool {
        verticalSizeClass == .compact
    }

    @ViewBuilder
    private var content: some View {
        Group {
            if isLandscape {
                landscapeLayout
            } else {
                portraitLayout
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle("")
        .toolbar {
            if toolbarFits {
                ToolbarItem(placement: .principal) {
                    if isEditingTitle {
                        HStack(spacing: 4) {
                            if tempObject.passIcon != Data(), let uiImage = UIImage(data: tempObject.passIcon) {
                                Image(uiImage: uiImage)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 24, height: 24)
                                    .clipShape(RoundedRectangle(cornerRadius: 4))
                            }
                            InlineTitleTextField(text: $renameText, onCommit: commitRename)
                                .frame(minWidth: 150)
                        }
                    } else {
                        Menu {
                            Button("Rename", systemImage: "pencil") {
                                renameText = tempObject.description == PassObject.defaultDescription ? "" : tempObject.description
                                isEditingTitle = true
                            }
                            Button("Change Icon Image", systemImage: "square.dashed") {
                                isCustomizeIconImagePresented = true
                            }
                        } label: {
                            HStack(spacing: 4) {
                                if tempObject.passIcon != Data(), let uiImage = UIImage(data: tempObject.passIcon) {
                                    Image(uiImage: uiImage)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 24, height: 24)
                                        .clipShape(RoundedRectangle(cornerRadius: 4))
                                }
                                Text(displayedTitle)
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                    .frame(maxWidth: 200)
                                Image(systemName: "chevron.down")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            if #available(iOS 27.0, *) { // okay to wrap this behind iOS27 as it is specific to the iPhone Duo which launched with iOS27
                if !toolbarFits {
                    ToolbarOverflowMenu {
                        Button("Rename", systemImage: "pencil") {
                            renameText = tempObject.description == PassObject.defaultDescription ? "" : tempObject.description
                            isEditingTitle = true
                        }
                        Button("Change Icon Image", systemImage: "square.dashed") {
                            isCustomizeIconImagePresented = true
                        }
                    }
                }
            }

            ToolbarItem(placement: .confirmationAction) {
                Button(action: {
                    let result = prepareForSigning()
                    if !result.success {
                        hasEditPassButtonBeenPressed = false
                        showAlert = true
                        alertMessage = result.errorMessage ?? ""
                    } else if let pkpassDir = generatePass(passObject: tempObject) {
                        Task {
                            passSigner.uploadPKPassFile(fileURL: pkpassDir, passUuid: tempObject.id)
                        }
                    } else {
                        hasEditPassButtonBeenPressed = false
                        showAlert = true
                        alertMessage = "Failed to generate pass file"
                    }
                }) {
                    Label("Sign Pass", image: ImageResource(name: "custom.wallet.pass.badge.plus", bundle: .main))
                }
                .toolbarConfirmButtonModifier()
            }

            if shouldProvideOwnNavigation {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") {
                        presentationMode.wrappedValue.dismiss()
                    }
                    .toolbarCancelButtonModifier()
                }
            }
        }
        .onGeometryChange(for: CGRect.self) { proxy in
            proxy.frame(in: .global)
        } action: { frame in
            // This size is unique to iPhone Duo inner screen portrait orientation
            // This affects some iPad window sizes, but there isn't a great way to detect the Duo specifically
            // TODO: Use uname to detect iPhone Duo specifically eventually?
            toolbarFits = frame.width > 327
        }
        .background(colorScheme == .light ? Color(UIColor.secondarySystemBackground) : Color(UIColor.systemBackground))
        .sheet(isPresented: $isCustomizeLogoImagePresented) {
            CustomizeLogoImage(passObject: $tempObject)
                .edgesIgnoringSafeArea(.bottom)
        }
        .sheet(isPresented: $isCustomizePassBackgroundPresented) {
            CustomizePassBackground(passObject: $tempObject)
                .edgesIgnoringSafeArea(.bottom)
        }
        .sheet(isPresented: $isCustomizeThumbnailImagePresented) {
            CustomizeThumbnailImage(passObject: $tempObject)
                .edgesIgnoringSafeArea(.bottom)
        }
        .sheet(isPresented: $isCustomizeStripImagePresented) {
            CustomizeStripImage(passObject: $tempObject)
                .edgesIgnoringSafeArea(.bottom)
        }
        .sheet(isPresented: $isCustomizeBarcodePresented) {
            CustomizeBarcode(passObject: $tempObject)
                .edgesIgnoringSafeArea(.bottom)
        }
        .sheet(isPresented: $isCustomizeQrCodePresented) {
            CustomizeQrCode(passObject: $tempObject)
                .edgesIgnoringSafeArea(.bottom)
        }
        .sheet(isPresented: $isCustomizeIconImagePresented) {
            CustomizeIconImage(passObject: $tempObject)
                .edgesIgnoringSafeArea(.bottom)
        }
        .sheet(isPresented: $shouldShowSheet) {
            if isWalletSupported {
                AddToWalletView(pass: getPkPass(fileURL: passSigner.fileURL!)) { wasAdded in
                    if wasAdded {
                        print("Pass was successfully added to wallet")
                        presentationMode.wrappedValue.dismiss()
                    } else {
                        print("Pass was not added to wallet")
                    }

                    hasEditPassButtonBeenPressed = false // Disable loading circle
                }
            } else {
                let fileManager = FileManager.default
                let appSupportDirectory = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
                let destinationURL = appSupportDirectory.appendingPathComponent("\(tempObject.id).pkpass")

                ActivityView(activityItems: [destinationURL]) {
                    presentationMode.wrappedValue.dismiss()
                    hasEditPassButtonBeenPressed = false // Disable loading circle
                }
            }
        }
        .scrollDismissesKeyboard(.immediately)
        .onAppear {
            passSigner.isDataLoaded = false
            isWalletSupported = PKAddPassesViewController.canAddPasses()
            previouslySignedGroup = objectToEdit.group
        }
        .onDisappear {
            // Make sure the last debounced change actually lands on disk even if the view
            // disappears before the debounce timer fires (e.g. user taps Cancel/back quickly).
            modelData.flushPendingEncode()
        }
        .onChange(of: objectToEdit) { _, newValue in
            // Update tempObject when the binding changes (e.g., from import)
            if tempObject.id != newValue.id {
                tempObject = newValue
            }
        }
        .onChange(of: tempObject) { _, newValue in
            objectToEdit = newValue
            if isNewPass {
                // In the add flow objectToEdit is a local copy, not an element of modelData.passObjects,
                // so the stored pass has to be appended on the first change and updated on later ones.
                if let index = modelData.passObjects.firstIndex(where: { $0.id == newValue.id }) {
                    modelData.passObjects[index] = newValue
                } else {
                    modelData.passObjects.append(newValue)
                }
            }
            modelData.scheduleEncodePassObjects()
        }
        .onChange(of: passSigner.isDataLoaded) {
            if passSigner.isDataLoaded {
                shouldShowSheet = true
                previouslySignedGroup = tempObject.group
                hasEditPassButtonBeenPressed = false
                print("hasEditPassButtonBeenPressed = false")
                print(passSigner.isDataLoaded)
            }
        }
        .onChange(of: passSigner.uploadError) {
            if let error = passSigner.uploadError {
                alertMessage = error.localizedMessage
                showAlert = true
                hasEditPassButtonBeenPressed = false
                passSigner.uploadError = nil
            }
        }
        .alert(isPresented: $showAlert) {
            Alert(title: Text("Failed to Update Pass"),
                  message: Text(alertMessage),
                  dismissButton: .default(Text("OK")))
        }
    }

    private func commitRename() {
        tempObject.description = renameText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? PassObject.defaultDescription : renameText
        isEditingTitle = false
    }

    // `PassObject.defaultDescription` is an English sentinel that's stored with the pass (and written to pass.json)
    // so it is only localized for display here.
    private var displayedTitle: String {
        guard tempObject.description == PassObject.defaultDescription else { return tempObject.description }
        return isNewPass ? String(localized: "New Pass") : String(localized: "PassKeepr Pass")
    }

    @ViewBuilder
    private var portraitLayout: some View {
        ScrollView {
            ScrollViewReader { proxy in
                VStack(spacing: 20) {
                    passCardView
                        .frame(maxWidth: 350)
                    formFields(proxy: proxy)
                }
                .padding()
                .id("editPassTop")
                // On iPad, the detail pane of the NavigationSplitView reuses this same
                // ScrollView instance when a different pass is tapped in the sidebar (the
                // navigation path is replaced rather than pushed), so the scroll offset from
                // the previously viewed pass otherwise persists. Force it back to the top
                // whenever the pass being edited changes.
                .onChange(of: tempObject.id) { _, _ in
                    proxy.scrollTo("editPassTop", anchor: .top)
                }
            }
        }
    }

    @ViewBuilder
    private var landscapeLayout: some View {
        HStack(spacing: 0) {
            ScrollView {
                passCardView
                    .padding(.horizontal)
            }
            .frame(maxWidth: .infinity)

            Divider()

            ScrollView {
                ScrollViewReader { proxy in
                    formFields(proxy: proxy)
                        .padding(.horizontal)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private var passCardView: some View {
        EditablePassCard(
            passObject: $tempObject,
            isSigningPass: hasEditPassButtonBeenPressed,
            isCustomizeLogoImagePresented: $isCustomizeLogoImagePresented,
            isCustomizePassBackgroundPresented: $isCustomizePassBackgroundPresented,
            isCustomizeStripImagePresented: $isCustomizeStripImagePresented,
            isCustomizeThumbnailImagePresented: $isCustomizeThumbnailImagePresented,
            isCustomizeBarcodePresented: $isCustomizeBarcodePresented,
            isCustomizeQrCodePresented: $isCustomizeQrCodePresented
        )
        .padding(.horizontal, 6)
    }

    @ViewBuilder
    private func formFields(proxy: ScrollViewProxy) -> some View {
        VStack(spacing: 20) {
            BarcodeTypePicker(pass: $tempObject, disableControl: hasEditPassButtonBeenPressed)

            ColorInput(pass: $tempObject, disableControl: hasEditPassButtonBeenPressed)

            SecondaryFieldSelection(passObject: $tempObject, disableControl: hasEditPassButtonBeenPressed)
            AuxiliaryFieldSelection(passObject: $tempObject, disableControl: hasEditPassButtonBeenPressed)
            HeaderFieldSelection(passObject: $tempObject, disableControl: hasEditPassButtonBeenPressed)

            if tempObject.isNativeBarcodeType {
                StripImageSelection(passObject: $tempObject, disableControl: hasEditPassButtonBeenPressed)
            }

            PassGroupPicker(pass: $tempObject, disableControl: hasEditPassButtonBeenPressed)

            CurrencyFieldSelection(passObject: $tempObject, disableControl: hasEditPassButtonBeenPressed)
                .id("currencyFieldSelection")

            ExpirationDatePicker(pass: $tempObject, disableControl: hasEditPassButtonBeenPressed)
                .id("expirationDatePicker")

            LocationSelection(passObject: $tempObject, disableControl: hasEditPassButtonBeenPressed)
                .id("locationSelection")
        }
        .onChange(of: tempObject) { oldValue, newValue in
            // Only auto-scroll when a toggle/field was actually expanded by the user on the
            // same pass. When switching to a different pass whose object already has these
            // fields enabled, oldValue.id != newValue.id, so skip scrolling entirely - otherwise
            // every pass with currency fields, an expiration date, or a saved location already
            // enabled would immediately scroll the newly loaded pass away from the top.
            guard oldValue.id == newValue.id else { return }

            if !oldValue.isCurrencyFieldsOn, newValue.isCurrencyFieldsOn {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    withAnimation { proxy.scrollTo("currencyFieldSelection", anchor: .bottom) }
                }
            }
            if !oldValue.hasExpirationDate, newValue.hasExpirationDate {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    withAnimation { proxy.scrollTo("expirationDatePicker", anchor: .bottom) }
                }
            }
            if newValue.locations.count > oldValue.locations.count {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    withAnimation { proxy.scrollTo("locationSelection", anchor: .bottom) }
                }
            }
        }
    }

    private func prepareForSigning() -> (success: Bool, errorMessage: String?) {
        hasEditPassButtonBeenPressed = true

        // If the group changed since the last sign, remove the stale Wallet pass
        let newGroup = tempObject.group
        if previouslySignedGroup != -1 && newGroup != previouslySignedGroup {
            let passLibrary = PKPassLibrary()
            if PKPassLibrary.isPassLibraryAvailable() {
                let oldPassTypeIdentifier = "pass.com.hanshaw.passKeepr.\(previouslySignedGroup)"
                let serialNumber = tempObject.id.uuidString
                if let oldPass = passLibrary.pass(withPassTypeIdentifier: oldPassTypeIdentifier, serialNumber: serialNumber) {
                    passLibrary.removePass(oldPass)
                }
            }
        }

        do {
            // Delete existing pass files so we can regenerate from scratch.
            // This must happen regardless of isNewPass — if the user declines the wallet
            // prompt and tries again, the .pkpass from the previous attempt still exists.
            let passDirectory = URL.applicationSupportDirectory.appending(path: "\(tempObject.id.uuidString).pass")
            let pkPassDirectory = URL.applicationSupportDirectory.appending(path: "\(tempObject.id.uuidString).pkpass")

            if FileManager.default.fileExists(atPath: passDirectory.path) {
                try FileManager.default.removeItem(at: passDirectory)
            }
            if FileManager.default.fileExists(atPath: pkPassDirectory.path) {
                try FileManager.default.removeItem(at: pkPassDirectory)
            }
        } catch {
            return (false, "Deleting existing pass data was unsuccessful: \(error.localizedDescription)")
        }

        return (true, nil)
    }

    struct ActivityView: UIViewControllerRepresentable {
        let activityItems: [Any]
        let applicationActivities: [UIActivity]? = nil
        var completion: (() -> Void)? // Completion handler to notify dismissal

        func makeUIViewController(context _: Context) -> UIActivityViewController {
            let controller = UIActivityViewController(activityItems: activityItems, applicationActivities: applicationActivities)
            controller.completionWithItemsHandler = { _, _, _, _ in
                completion?() // Call the completion handler when the share sheet is dismissed
            }
            return controller
        }

        func updateUIViewController(_: UIActivityViewController, context _: Context) {
            // No updates needed
        }
    }
}

// A UIKit-backed text field used for the in-place navigation title rename.
// Driving this with raw UIKit (rather than SwiftUI's TextField + @FocusState) guarantees the
// keyboard reliably appears with all text selected as soon as it's shown, and that the edit is
// committed whenever the field resigns first responder for any reason (Return key, tapping
// elsewhere, or the keyboard being dismissed by a scroll) — SwiftUI's FocusState does not reliably
// track resignation caused by scroll-to-dismiss when hosted in a toolbar's principal item.
private struct InlineTitleTextField: UIViewRepresentable {
    @Binding var text: String
    var onCommit: () -> Void

    func makeUIView(context: Context) -> UITextField {
        let textField = UITextField()
        textField.delegate = context.coordinator
        textField.font = UIFont.preferredFont(forTextStyle: .headline)
        textField.textAlignment = .center
        textField.returnKeyType = .done
        textField.adjustsFontForContentSizeCategory = true
        textField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        textField.addTarget(context.coordinator, action: #selector(Coordinator.textChanged), for: .editingChanged)
        return textField
    }

    func updateUIView(_ uiView: UITextField, context: Context) {
        if uiView.text != text {
            uiView.text = text
        }

        guard !context.coordinator.hasFocused else { return }
        context.coordinator.hasFocused = true
        DispatchQueue.main.async {
            uiView.becomeFirstResponder()
            uiView.selectAll(nil)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text, onCommit: onCommit)
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var text: Binding<String>
        var onCommit: () -> Void
        var hasFocused = false

        init(text: Binding<String>, onCommit: @escaping () -> Void) {
            self.text = text
            self.onCommit = onCommit
        }

        @objc func textChanged(_ textField: UITextField) {
            text.wrappedValue = textField.text ?? ""
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            textField.resignFirstResponder()
            return true
        }

        func textFieldDidEndEditing(_: UITextField) {
            onCommit()
        }
    }
}

extension SigningError {
    var localizedMessage: String {
        switch self {
        case let .network(description):
            String(localized: "Could not reach the signing server: \(description)")
        case .emptyResponse:
            String(localized: "The signing server returned an empty response.")
        case .writeFailed:
            String(localized: "The signed pass could not be saved.")
        case let .rateLimited(seconds?) where seconds > 0:
            String(localized: "Signing unavailable. Try again in \(seconds) seconds.")
        case .rateLimited:
            String(localized: "Signing unavailable. Try again in a moment.")
        case let .rejected(code?):
            String(localized: "The signing server rejected the request (Status code \(code)).")
        case .rejected(nil):
            String(localized: "The signing server rejected the request (Unknown error).")
        }
    }
}

#Preview {
    EditPass(objectToEdit: .constant(MockModelData().passObjects[0]), isNewPass: true)
}

import PassKeeprCore
import SwiftUI

let PASS_GRID_PADDING: CGFloat = 14
let PASS_GRID_FIXED_CARD_WIDTH: CGFloat = 150 // Adjust this to your desired card width
private let PADDING = PASS_GRID_PADDING
private let FIXED_CARD_WIDTH = PASS_GRID_FIXED_CARD_WIDTH

// The minimum container width needed to guarantee `columnCount` columns fit in `passGrid`'s layout.
// Mirrors the column-count math in `passGrid` so callers (e.g. `ContentView`'s split view) can
// reserve enough space for a desired number of columns instead of guessing a width.
func passGridMinWidth(forColumns columnCount: Int) -> CGFloat {
    CGFloat(columnCount) * PASS_GRID_FIXED_CARD_WIDTH + CGFloat(columnCount + 1) * PASS_GRID_PADDING
}

class DragProperties {
    var draggedID: UUID?
}

class DragState: ObservableObject {
    @Published var orderIDs: [UUID] = []
}

struct PassGridView: View {
    @EnvironmentObject var modelData: ModelData
    @EnvironmentObject var passSigner: pkPassSigner

    @Binding var importedPassURL: URL?
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Binding var addButtonCenter: CGPoint?

    // Measured via a read-only .onGeometryChange on the outer (non-scrolling) ZStack below —
    // NOT via a GeometryReader wrapping passGrid's content. A GeometryReader used as content
    // greedily fills whatever space is *proposed* to it; inside a ScrollView that proposal is
    // just the viewport height, which clamps the grid's height to one screen and breaks scrolling.
    @State private var gridWidth: CGFloat = 0

    @Namespace private var zoomNamespace

    @State private var isLandscape: Bool = false

    @StateObject private var dragState = DragState()
    @State private var dragProperties = DragProperties()
    @State private var lastDraggedID: UUID?
    @State private var lastDragEnded: Date?

    @State private var shouldPresentAddPass = false
    @State private var shouldPresentInfo = false
    @State private var shouldPresentDeleteConfirmation = false
    @State private var importedPassObject: PassObject?
    @State private var shouldShowNFCAlert = false
    @State private var shouldShowImportErrorAlert = false
    @State private var importErrorMessage = ""

    // Share/duplicate/delete (context menu actions). Owned here, once for the whole grid instead per-card
    @State private var signingPassID: UUID?
    @State private var shareURL: URL?
    @State private var showShareSheet = false
    @State private var shareErrorMessage = ""
    @State private var showShareError = false
    @State private var cardActions = PassCardActions()

    private var columnCount: Int {
        if horizontalSizeClass == .regular {
            // iPad sidebar width varies, so fit as many fixed-width cards as will cleanly fit rather than guessing a column count.
            max(1, Int((gridWidth - PADDING) / (FIXED_CARD_WIDTH + PADDING)))
        } else {
            // iPhone always gets the full screen width, so pick a column count and let the cards stretch
            isLandscape ? 4 : 2
        }
    }

    private var sidePadding: CGFloat {
        guard horizontalSizeClass == .regular else { return PADDING }
        let totalCardWidth = CGFloat(columnCount) * FIXED_CARD_WIDTH
        let interCardSpacing = CGFloat(max(columnCount - 1, 0)) * PADDING
        let remainingSpace = gridWidth - totalCardWidth - interCardSpacing
        return max(PADDING, remainingSpace / 2)
    }

    // The size of one pass card, computed once here from the measured grid width
    // iPad cards are a fixed width
    // iPhone cards stretch to fill the flexible columns.
    // Height follows the pass aspect ratio, matching the .aspectRatio applied to each cell
    private var cardWidth: CGFloat {
        if horizontalSizeClass == .regular {
            return FIXED_CARD_WIDTH
        }
        guard gridWidth > 0 else { return 0 }
        let totalSpacing = sidePadding * 2 + CGFloat(max(columnCount - 1, 0)) * PADDING
        return max(0, (gridWidth - totalSpacing) / CGFloat(columnCount))
    }

    private var cardSize: CGSize {
        CGSize(width: cardWidth, height: cardWidth / PassKitConstants.passAspectRatio)
    }

    private var columns: [GridItem] {
        if horizontalSizeClass == .regular {
            // `.adaptive` has SwiftUI's own layout engine compute how many fixed-width cards
            // actually fit on every real layout pass, instead of trusting our own measured
            // `gridWidth` state. `gridWidth` can lag behind during interactive sidebar/window
            // resizing, which was causing the grid to request more columns than truly fit,
            // clipping cards off the edge. `columnCount`/`sidePadding` above are still used
            // (as a best-effort estimate) purely to center the grid horizontally.
            [GridItem(.adaptive(minimum: FIXED_CARD_WIDTH, maximum: FIXED_CARD_WIDTH), spacing: PADDING)]
        } else {
            Array(repeating: .init(.flexible(), spacing: PADDING), count: columnCount)
        }
    }

    private var orderedPassIDs: [UUID] {
        let modelIDs = Set(modelData.passObjects.map(\.id))
        return dragState.orderIDs.filter { modelIDs.contains($0) }
    }

    var body: some View {
        ZStack {
            Group {
                if isLandscape {
                    // In landscape there isn't enough vertical space for the large scrolling
                    // title treatment, so just use the standard inline nav bar title.
                    ScrollView {
                        passGrid
                    }
                    .navigationTitle("My Passes")
                    .navigationBarTitleDisplayMode(.inline)
                } else {
                    ScrollView {
                        passGrid
                    }
                    .navigationTitle("My Passes")
                }
            }
            .scrollDisabled(modelData.passObjects.isEmpty)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button("Delete All Passes", systemImage: "trash", role: .destructive) {
                            shouldPresentDeleteConfirmation = true
                        }
                        .simultaneousGesture(
                            LongPressGesture(minimumDuration: 2.0)
                                .onEnded { _ in
                                    modelData.deleteAllItems()
                                    modelData.deleteDataFile()
                                }
                        )

                        Button("About PassKeepr", systemImage: "info.circle") {
                            shouldPresentInfo.toggle()
                        }
                    } label: {
                        Image(systemName: "gearshape.fill")
                    }
                }
            }
            .alert("Delete All Passes?",
                   isPresented: $shouldPresentDeleteConfirmation)
            {
                Button("Delete", role: .destructive) { modelData.deleteAllItems() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This action cannot be undone.")
            }
            .toolbar {
                if #available(iOS 26.0, *) {
                    ToolbarSpacer(.flexible, placement: .bottomBar)

                    ToolbarItem(placement: .bottomBar) {
                        // Have to do this instead of something like the commented out below because it will throw a UIViewAlertForUnsatisfiableConstraints warning.
                        // It doesn't like the systemImage initializer for some reason. Doing something like `
                        Button(action: { shouldPresentAddPass.toggle() }) {
                            Image(systemName: "plus")
                                .foregroundStyle(Color(hex: 0xD5FED6))
                            // Label("Add Pass", systemImage: "plus").labelStyle(.iconOnly) // This throws a warning too for some reason
                        }
                        .accessibilityLabel("Add Pass")
                        // Ideally we'd do it this way
//                        Button("Add", systemImage: "plus") {
//                            shouldPresentAddPass.toggle()
//                        }
                        .buttonStyle(GlassProminentButtonStyle())
                        .onGeometryChange(for: CGRect.self) { proxy in
                            proxy.frame(in: .global)
                        } action: { frame in
                            addButtonCenter = CGPoint(x: frame.midX, y: frame.midY)
                        }
                    }
                }
            }
            .sheet(isPresented: $shouldPresentInfo, content: {
                About()
                    .presentationDragIndicator(.visible)
            })
            .sheet(isPresented: $shouldPresentAddPass) {
                AddPass()
            }
            .onChange(of: importedPassURL) { _, newURL in
                if let url = newURL {
                    // Import the .pkpass file and parse it
                    let result = importPass(from: url)
                    if let importedPass = result.pass {
                        if result.hasNFC { shouldShowNFCAlert = true }

                        // Add the imported pass to modelData first
                        modelData.passObjects.append(importedPass)
                        modelData.encodePassObjects()

                        // Set importedPassObject to trigger the sheet with a proper binding
                        importedPassObject = importedPass
                    } else {
                        shouldShowImportErrorAlert = true
                        importErrorMessage = "Failed to import pass file."
                    }

                    // Clean up the imported file
                    try? FileManager.default.removeItem(at: url)
                    importedPassURL = nil
                }
            }
            .sheet(item: $importedPassObject) { passObject in
                if let index = modelData.passObjects.firstIndex(where: { $0.id == passObject.id }) {
                    EditPass(objectToEdit: $modelData.passObjects[index], isNewPass: false)
                        .alert("NFC Pass Imported", isPresented: $shouldShowNFCAlert) {
                            Button("OK", role: .cancel) {}
                        } message: {
                            Text("The imported pass contained NFC data. NFC functionality will not be included for this PassKeepr pass.")
                        }
                }
            }
            .alert("Import Failed", isPresented: $shouldShowImportErrorAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(importErrorMessage)
            }
            .sheet(isPresented: $showShareSheet) {
                if let shareURL {
                    ActivityView(activityItems: [shareURL])
                }
            }
            .alert("Error", isPresented: $showShareError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(shareErrorMessage)
            }
            .onChange(of: passSigner.isDataLoaded) { _, newValue in
                if newValue, signingPassID != nil {
                    shareURL = passSigner.fileURL
                    showShareSheet = true
                    signingPassID = nil
                    passSigner.isDataLoaded = false // Reset for next share
                }
            }
            .onChange(of: passSigner.uploadError) { _, newValue in
                // passSigner is shared with EditPass, so only consume errors from a share started here
                if let error = newValue, signingPassID != nil {
                    presentShareError(error.localizedMessage)
                    passSigner.uploadError = nil
                }
            }
        } // ZStack
        .onGeometryChange(for: CGSize.self) { proxy in
            proxy.size
        } action: { newSize in
            isLandscape = newSize.width > newSize.height
            gridWidth = newSize.width
        }
        .navigationDestination(for: UUID.self) { id in
            if let index = modelData.passObjects.firstIndex(where: { $0.id == id }) {
                EditPass(objectToEdit: $modelData.passObjects[index], isNewPass: false, shouldProvideOwnNavigation: false)
                    .zoomNavigationTransitionIfAvailable(sourceID: id, in: zoomNamespace)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if #unavailable(iOS 26.0) {
                Button(role: .none,
                       action: { shouldPresentAddPass.toggle() },
                       label: {
                           Image(systemName: "plus.circle.fill")
                               .resizable()
                               .scaledToFit()
                               .frame(width: 50)
                               .symbolRenderingMode(.palette)
                               .foregroundStyle(Color.white, Color.accentColor) // + color, circle color
                       })
                       .labelStyle(.iconOnly)
                       .padding(.trailing, 30)
                       .offset(x: 10, y: 10)
                       .onGeometryChange(for: CGRect.self) { proxy in
                           proxy.frame(in: .global)
                       } action: { frame in
                           addButtonCenter = CGPoint(x: frame.midX, y: frame.midY)
                       }
            }
        }
    }

    @ViewBuilder
    private var passGrid: some View {
        LazyVGrid(columns: columns, spacing: PADDING) {
            ForEach(orderedPassIDs, id: \.self) { id in
                passCell(for: id)
            }
        }
        .padding(.horizontal, sidePadding)
        .padding(.vertical, PADDING)
        .frame(maxWidth: .infinity, alignment: .center)
        .onAppear {
            // initial order = current model order
            dragState.orderIDs = modelData.passObjects.map(\.id)

            // Wire the cards' context-menu actions
            // The cards hold the same PassCardActions instance for the grid's lifetime
            // only its closures are (re)assigned here.
            cardActions.share = { sharePass(id: $0) }
            cardActions.duplicate = { duplicatePass(id: $0) }
            cardActions.delete = { modelData.deleteItemByID($0) }
        }
        .onChange(of: modelData.passObjects.count) { _, _ in
            // Keep orderIDs in sync when items are added/removed:
            // remove missing ids, append newly added ids to the end
            dragProperties.draggedID = nil
            let modelIDs = Set(modelData.passObjects.map(\.id))
            var ids = dragState.orderIDs
            ids.removeAll { id in !modelIDs.contains(id) }
            let existing = Set(ids)
            let newIDs = modelData.passObjects.map(\.id).filter { !existing.contains($0) }
            ids.append(contentsOf: newIDs)
            dragState.orderIDs = ids
        }
    }

    @ViewBuilder
    private func passCell(for id: UUID) -> some View {
        if let bindingIndex = modelData.passObjects.firstIndex(where: { $0.id == id }) {
            PassCardContainer(
                passObject: $modelData.passObjects[bindingIndex],
                cardSize: cardSize,
                zoomNamespace: zoomNamespace,
                isSigningForShare: signingPassID == id,
                actions: cardActions
            )
            .aspectRatio(PassKitConstants.passAspectRatio, contentMode: .fill)
            .opacity(dragProperties.draggedID == id ? 0.001 : 1.0)
            .onDrag {
                // Check if this is a spurious drag call after a recent drop.
                // Bug introduced in iOS 18, where onDrag is called an additional time after dropping the item.
                // Fixed in iOS 27
                if #available(iOS 18.0, *) {
                    if #unavailable(iOS 27.0) {
                        if let lastDropTime = lastDragEnded,
                           lastDraggedID == id,
                           Date().timeIntervalSince(lastDropTime) < 1.3
                        {
                            return NSItemProvider()
                        }
                    }
                }
                dragProperties.draggedID = id
                lastDraggedID = id
                return NSItemProvider(object: NSString(string: id.uuidString))
            } preview: {
                // The system snapshot of the flattened (drawingGroup) card is blank, so lift an unflattened copy instead.
                PassCard(
                    passObject: modelData.passObjects[bindingIndex],
                    cardSize: cardSize,
                    flattensBackground: false
                )
                .frame(width: cardSize.width, height: cardSize.height)
            }
            .onDrop(
                of: [.text],
                delegate: PassDropDelegate(
                    destinationID: id,
                    dragState: dragState,
                    dragProperties: dragProperties,
                    onDropCompleted: {
                        commitNewOrder()
                        dragProperties.draggedID = nil
                        lastDragEnded = Date()
                    }
                )
            )
        }
    }

    private func commitNewOrder() {
        // Reorder modelData.passObjects to follow dragState.orderIDs
        modelData.passObjects.sort { a, b in
            guard
                let ai = dragState.orderIDs.firstIndex(of: a.id),
                let bi = dragState.orderIDs.firstIndex(of: b.id)
            else { return false }
            return ai < bi
        }
        modelData.encodePassObjects()
    }

    private func presentShareError(_ message: String) {
        shareErrorMessage = message
        showShareError = true
        signingPassID = nil
    }

    private func duplicatePass(id: UUID) {
        guard let passObject = modelData.passObjects.first(where: { $0.id == id }) else { return }
        let newPass = passObject.duplicate()
        modelData.passObjects.append(newPass)
        modelData.encodePassObjects()

        if generatePass(passObject: newPass) == nil {
            presentShareError("Failed to generate pass file")
        }
    }

    private func sharePass(id: UUID) {
        guard let passObject = modelData.passObjects.first(where: { $0.id == id }) else { return }
        signingPassID = id

        // Clean up old files before generating new ones
        let fileManager = FileManager.default
        let appSupportDirectory = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let oldPkpassURL = appSupportDirectory.appendingPathComponent("\(id).pkpass")
        let oldPassDirectory = appSupportDirectory.appendingPathComponent("\(id).pass")

        do {
            // Remove old pkpass file if it exists
            if fileManager.fileExists(atPath: oldPkpassURL.path) {
                try fileManager.removeItem(at: oldPkpassURL)
            }
            // Remove old pass directory if it exists
            if fileManager.fileExists(atPath: oldPassDirectory.path) {
                try fileManager.removeItem(at: oldPassDirectory)
            }
        } catch {
            presentShareError("Failed to clean up old pass files: \(error.localizedDescription)")
            return
        }

        // Generate the unsigned pass
        guard let passDirectory = generatePass(passObject: passObject) else {
            presentShareError("Failed to generate pass file")
            return
        }

        // Upload for signing
        Task {
            passSigner.uploadPKPassFile(fileURL: passDirectory, passUuid: id)
        }
    }
}

struct PassCardContainer: View {
    @Binding var passObject: PassObject
    var cardSize: CGSize
    var zoomNamespace: Namespace.ID
    var isSigningForShare: Bool
    var actions: PassCardActions

    var body: some View {
        NavigationLink(value: passObject.id) {
            PassCard(
                passObject: passObject,
                cardSize: cardSize,
                isSigningForShare: isSigningForShare,
                actions: actions
            )
        }
        .buttonStyle(.plain)
        .matchedTransitionSourceIfAvailable(id: passObject.id, in: zoomNamespace)
    }
}

struct PassDropDelegate: DropDelegate {
    let destinationID: UUID
    @ObservedObject var dragState: DragState
    let dragProperties: DragProperties
    let onDropCompleted: () -> Void

    func dropUpdated(info _: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info _: DropInfo) -> Bool {
        onDropCompleted()
        return true
    }

    func dropEntered(info _: DropInfo) {
        guard let draggedID = dragProperties.draggedID,
              draggedID != destinationID,
              let fromIndex = dragState.orderIDs.firstIndex(of: draggedID),
              let toIndex = dragState.orderIDs.firstIndex(of: destinationID),
              fromIndex != toIndex
        else {
            return
        }

        // Animate the reordering
        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
            dragState.orderIDs.move(
                fromOffsets: IndexSet(integer: fromIndex),
                toOffset: toIndex > fromIndex ? toIndex + 1 : toIndex
            )
        }
    }
}

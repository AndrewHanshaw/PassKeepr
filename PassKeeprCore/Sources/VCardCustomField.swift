import Foundation

public struct VCardCustomField: Identifiable, Equatable, Codable, Hashable {
    public var id = UUID()
    public var label: String = ""
    public var value: String = ""

    public init(id: UUID = UUID(), label: String = "", value: String = "") {
        self.id = id
        self.label = label
        self.value = value
    }
}

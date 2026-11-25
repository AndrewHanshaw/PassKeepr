import Foundation

public struct PassLocation: Identifiable, Equatable, Codable, Hashable {
    public var id = UUID()
    public var latitude: Double = 0.0
    public var longitude: Double = 0.0
    public var relevantText: String = ""

    public init(id: UUID = UUID(), latitude: Double = 0.0, longitude: Double = 0.0, relevantText: String = "") {
        self.id = id
        self.latitude = latitude
        self.longitude = longitude
        self.relevantText = relevantText
    }
}

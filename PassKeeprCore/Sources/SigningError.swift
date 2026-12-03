import Foundation

// Failure reasons from the signing server
public enum SigningError: Equatable {
    case network(description: String)
    case emptyResponse
    case writeFailed
    case rateLimited(retryAfterSeconds: Int?)
    case rejected(statusCode: Int?)
}

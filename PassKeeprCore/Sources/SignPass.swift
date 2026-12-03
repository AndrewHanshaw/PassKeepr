import Foundation

public class pkPassSigner: NSObject, ObservableObject, URLSessionDelegate {
    @Published public var isDataLoaded: Bool = false
    @Published public var fileURL: URL? = nil
    @Published public var uploadError: SigningError? = nil

    override public init() {
        super.init()
    }

    public func uploadPKPassFile(fileURL: URL, passUuid: UUID) {
        var url = URL(string: "https://pk-server-gules.vercel.app/sign")

        if Bundle.main.object(forInfoDictionaryKey: "LocalServer") as? String == "true" {
            url = URL(string: "https://localhost:3000/sign")
        }

        var request = URLRequest(url: url!)
        request.httpMethod = "POST"

        // Prepare form data boundary
        let boundary = UUID().uuidString
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        // Create the body
        var body = Data()

        // Add the file data to the body
        if let fileData = try? Data(contentsOf: fileURL) {
            body.append("--\(boundary)\r\n".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"pkpass\"; filename=\"\(fileURL.lastPathComponent)\"\r\n".data(using: .utf8)!)
            body.append("Content-Type: application/vnd.apple.pkpass\r\n\r\n".data(using: .utf8)!)
            body.append(fileData)
            body.append("\r\n".data(using: .utf8)!)
            body.append("--\(boundary)--\r\n".data(using: .utf8)!)
        } else {
            print("Error: Unable to read file data")
            return
        }

        request.httpBody = body

        // Create a URLSession with delegate
        let session = URLSession(configuration: .default, delegate: self, delegateQueue: nil)

        // Perform the upload task
        DispatchQueue.global(qos: .userInitiated).async {
            let task = session.dataTask(with: request) { data, response, error in
                if let error = error {
                    print("Error: \(error.localizedDescription)")
                    DispatchQueue.main.async {
                        self.isDataLoaded = false
                        self.uploadError = .network(description: error.localizedDescription)
                    }
                    return
                }

                // Handle response
                if let httpResponse = response as? HTTPURLResponse, (200 ... 299).contains(httpResponse.statusCode) {
                    print("Upload successful!")

                    // Save the response data to a file
                    if let data = data {
                        let fileManager = FileManager.default
                        let appSupportDirectory = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
                        let destinationURL = appSupportDirectory.appendingPathComponent("\(passUuid).pkpass")
                        DispatchQueue.main.async {
                            self.fileURL = destinationURL
                        }

                        do {
                            try data.write(to: destinationURL)
                            print("File saved to: \(destinationURL.path)")
                            DispatchQueue.main.async {
                                self.isDataLoaded = true
                            }
                        } catch {
                            print("Error saving file: \(error)")
                            DispatchQueue.main.async {
                                self.isDataLoaded = false
                                self.uploadError = .writeFailed
                            }
                        }
                    } else {
                        DispatchQueue.main.async {
                            self.isDataLoaded = false
                            self.uploadError = .emptyResponse
                        }
                    }
                } else {
                    let httpResponse = response as? HTTPURLResponse
                    let statusCode = httpResponse?.statusCode
                    print("Upload failed with response: \(String(describing: response))")

                    let signingError: SigningError
                    if statusCode == 429 {
                        signingError = .rateLimited(retryAfterSeconds: httpResponse.flatMap(Self.retryAfterSeconds(from:)))
                    } else {
                        signingError = .rejected(statusCode: statusCode)
                    }

                    DispatchQueue.main.async {
                        self.isDataLoaded = false
                        self.uploadError = signingError
                    }
                }
            }

            // Start the upload task
            task.resume()
            DispatchQueue.main.async {
                self.isDataLoaded = false // Immediately set isDataLoaded to false, it will be set to true once the signed pass is successfully received
            }
        }
        print("waiting for pass to be signed, isDataLoaded = false")
    }

    // Parses a `Retry-After` header, which is either a number of seconds or an HTTP date.
    private static func retryAfterSeconds(from response: HTTPURLResponse) -> Int? {
        guard let value = response.value(forHTTPHeaderField: "Retry-After")?.trimmingCharacters(in: .whitespaces) else {
            return nil
        }
        if let seconds = Int(value), seconds >= 0 {
            return seconds
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "GMT")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        if let date = formatter.date(from: value) {
            return max(0, Int(date.timeIntervalSinceNow.rounded(.up)))
        }
        return nil
    }

    // Trust the self-signed certificate
    // Called by URLSession automatically as a delegate method when it sees an untrusted cert
    public func urlSession(_: URLSession, didReceive challenge: URLAuthenticationChallenge, completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust {
            if let serverTrust = challenge.protectionSpace.serverTrust {
                let credential = URLCredential(trust: serverTrust)
                completionHandler(.useCredential, credential)
                return
            }
        }
        completionHandler(.performDefaultHandling, nil) // Default handling for other challenges
    }
}

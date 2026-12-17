import Foundation

enum LLMAPITransportTests {
    static func run() async {
        for url in ["http://api.openai.com/v1", "https://api.openai.com.invalid/v1", "https://api.openai.com@other.invalid/v1"] {
            let request = URLRequest(url: URL(string: url)!)
            for upload in [false, true] {
                do {
                    if upload {
                        _ = try await LLMAPITransport.upload(for: request, from: Data())
                    } else {
                        _ = try await LLMAPITransport.data(for: request)
                    }
                    fatalError("Unexpected network access")
                } catch {
                    TestSupport.expectEqual((error as? URLError)?.code, .unsupportedURL)
                }
            }
        }
    }
}

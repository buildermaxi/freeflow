import Foundation

enum TranscriptionServiceTests {
    static func run() async {
        for status in [200, 401] {
            let valid = await TranscriptionService.validateAPIKey(" synthetic ") { request in
                TestSupport.expectEqual(request.url?.absoluteString, "https://api.openai.com/v1/models")
                TestSupport.expectEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer synthetic")
                return (Data(), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
            }
            TestSupport.expectEqual(valid, status == 200)
        }

        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".wav")
        defer { try? FileManager.default.removeItem(at: url) }
        try! Data("synthetic bytes".utf8).write(to: url)
        for language in [nil, "fr"] as [String?] {
            let service = try! TranscriptionService(apiKey: "synthetic", language: language) { request, data in
                TestSupport.expectEqual(request.url?.absoluteString, "https://api.openai.com/v1/audio/transcriptions")
                TestSupport.expectEqual(request.httpMethod, "POST")
                TestSupport.expectEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer synthetic")
                let body = String(decoding: data, as: UTF8.self)
                TestSupport.expect(body.contains("name=\"model\"\r\n\r\ngpt-transcribe\r\n"), "Send gpt-transcribe")
                TestSupport.expect(body.contains("name=\"response_format\"\r\n\r\njson\r\n"), "Request JSON")
                TestSupport.expect(!body.contains("name=\"language\""), "gpt-transcribe rejects the legacy language field")
                TestSupport.expectEqual(body.contains("name=\"languages[]\""), language != nil)
                if let language {
                    TestSupport.expect(body.contains("name=\"languages[]\"\r\n\r\n\(language)\r\n"), "Send the chosen language code")
                }
                TestSupport.expect(body.contains("audio/wav\r\n\r\nsynthetic bytes"), "Upload audio")
                TestSupport.expect(!body.contains(url.lastPathComponent), "Keep local file names private")
                let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
                return (Data(#"{"text":"Synthetic result."}"#.utf8), response)
            }
            let transcript = try! await service.transcribe(fileURL: url)
            TestSupport.expectEqual(transcript, "Synthetic result.")
        }
    }
}

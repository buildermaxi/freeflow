import Foundation

enum KeychainMigrationTests {
    static func run() {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        var items: [String: String] = [:]
        func migrate(_ settings: [String: String]) -> String? {
            try! JSONEncoder().encode(settings).write(to: file)
            return try! KeychainStorage.migrate(from: file, read: { items[$0] }, write: { items[$0] = $1 }).key
        }

        let primary = ["groq_api_key": "synthetic-primary"]
        TestSupport.expectEqual(migrate(primary), nil)
        TestSupport.expectEqual(items["legacy_primary"], "synthetic-primary")
        TestSupport.expect(!FileManager.default.fileExists(atPath: file.path), "Remove the file after verified migration")

        let openAI = "https://api.openai.com/v1"
        for url in ["http://api.openai.com/v1", "https://api.openai.com.invalid/v1", openAI + "/proxy"] {
            TestSupport.expectEqual(migrate(["api_base_url": url, "groq_api_key": "other"]), nil)
        }
        let split = [
            "groq_api_key": "other", "transcription_api_url": openAI + "/",
            "transcription_api_key": "synthetic-transcription", "unrelated": "keep"
        ]
        TestSupport.expectEqual(migrate(split), nil)
        TestSupport.expectEqual(items["legacy_transcription"], "synthetic-transcription")
        let remainder = try! JSONDecoder().decode([String: String].self, from: Data(contentsOf: file))
        TestSupport.expectEqual(remainder, ["unrelated": "keep"])
        let single = ["groq_api_key": "synthetic-openai", "api_base_url": openAI]
        var mixed = single
        mixed["transcription_api_url"] = "https://other.invalid/v1"
        TestSupport.expectEqual(migrate(mixed), nil)
        mixed["transcription_api_url"] = openAI
        mixed["transcription_api_key"] = "separate"
        TestSupport.expectEqual(migrate(mixed), nil)
        items["openai_api_key"] = "existing"
        TestSupport.expectEqual(migrate(single), "existing")
        items = [:]
        TestSupport.expectEqual(migrate(single), "synthetic-openai")

        let truncated = Data("{".utf8)
        try! truncated.write(to: file)
        let recovered = try? KeychainStorage.migrate(from: file, read: { items[$0] }, write: { items[$0] = $1 })
        TestSupport.expectEqual(recovered?.key, "synthetic-openai")
        TestSupport.expectEqual(recovered?.unreadableFile, true)
        TestSupport.expectEqual(try? Data(contentsOf: file), truncated)

        let original = try! JSONEncoder().encode(single)
        try! original.write(to: file)
        for failWrite in [true, false] {
            do {
                _ = try KeychainStorage.migrate(from: file, read: { _ in nil }, write: { _, _ in
                    if failWrite { throw CocoaError(.fileWriteNoPermission) }
                })
                fatalError("A failed write or readback must abort migration")
            } catch {
                TestSupport.expectEqual(try? Data(contentsOf: file), original)
            }
        }
    }
}

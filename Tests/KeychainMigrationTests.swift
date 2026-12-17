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
        TestSupport.expect(recovered?.warning != nil, "A damaged file needs a warning")
        TestSupport.expectEqual(try? Data(contentsOf: file), truncated)

        func save(_ value: String) throws -> KeychainStorage.LoadResult {
            try KeychainStorage.migrate(from: file, saving: value, read: { items[$0] }, write: { items[$0] = $1 })
        }
        let saved = try! save("replacement")
        TestSupport.expectEqual(saved.key, "replacement")
        TestSupport.expect(saved.warning != nil, "Keep warning about unreadable legacy credentials")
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

        // The user denies access on startup, then unlocks Keychain and saves
        // a different key without restarting. The new choice takes precedence.
        items = [:]
        do {
            _ = try KeychainStorage.migrate(from: file, read: { _ in
                throw CocoaError(.fileReadNoPermission)
            }, write: { _, _ in fatalError("Locked Keychain must not be written") })
            fatalError("Denied Keychain access must fail")
        } catch {
            TestSupport.expectEqual(try? Data(contentsOf: file), original)
        }
        let unlocked = try! save("replacement")
        TestSupport.expectEqual(unlocked.key, "replacement")
        TestSupport.expectEqual(unlocked.warning, nil)
        TestSupport.expectEqual(items["openai_api_key"], "replacement")
        TestSupport.expectEqual(items["legacy_primary"], "synthetic-openai")
        TestSupport.expect(!FileManager.default.fileExists(atPath: file.path), "Retry migration after unlock")

        // Archiving can fail independently of a successful active-key write.
        try! original.write(to: file)
        let partial = try! KeychainStorage.migrate(from: file, saving: "new", read: { items[$0] }, write: { name, value in
            guard name == "openai_api_key" else { throw CocoaError(.fileWriteNoPermission) }
            items[name] = value
        })
        TestSupport.expectEqual(partial.key, "new")
        TestSupport.expect(partial.warning != nil, "Surface pending archive cleanup")
        TestSupport.expectEqual(try? Data(contentsOf: file), original)
        let retried = try! save("new")
        TestSupport.expectEqual(retried.warning, nil)
        TestSupport.expect(!FileManager.default.fileExists(atPath: file.path), "Clear pending credentials on retry")
    }
}

import Foundation
import Security

enum KeychainStorage {
    private static let service = Bundle.main.bundleIdentifier ?? "com.zachlatta.freeflow"
    private static let account = "openai_api_key"
    private static var legacyFile: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(AppName.displayName, isDirectory: true)
            .appendingPathComponent(".settings")
    }

    static func load() throws -> LoadResult {
        try migrate(from: legacyFile, read: read, write: write)
    }

    static func save(_ value: String) throws -> LoadResult {
        try migrate(from: legacyFile, saving: value, read: read, write: write)
    }

    struct LoadResult {
        let key: String?
        var warning: String?
    }

    static func migrate(
        from file: URL,
        saving newKey: String? = nil,
        read: (String) throws -> String?,
        write: (String, String) throws -> Void
    ) throws -> LoadResult {
        if let newKey { try write(account, newKey) }
        let existing = try read(account)
        if let newKey, existing != newKey { throw StorageError.verificationFailed }

        do {
            return try migrateFile(file, existing: existing, read: read, write: write)
        } catch {
            // The active key is already in Keychain. Report the separate cleanup
            // failure without reverting the UI to a different credential.
            guard let existing else { throw error }
            return LoadResult(key: existing, warning: "The old .settings file may still contain credentials. Check Keychain access and disk space, then save again.")
        }
    }

    private static func migrateFile(
        _ file: URL,
        existing: String?,
        read: (String) throws -> String?,
        write: (String, String) throws -> Void
    ) throws -> LoadResult {
        let original: [String: String]
        do {
            original = try JSONDecoder().decode([String: String].self, from: Data(contentsOf: file))
        } catch CocoaError.fileReadNoSuchFile {
            return LoadResult(key: existing)
        } catch {
            // A damaged legacy file is never authoritative over Keychain.
            return LoadResult(key: existing, warning: "The old .settings file is unreadable and may still contain credentials. New keys are saved in Keychain.")
        }
        var settings = original
        func field(_ key: String) -> String {
            settings[key]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        }
        func isOpenAI(_ url: String) -> Bool {
            url == OpenAIAPI.base.absoluteString || url == OpenAIAPI.base.absoluteString + "/"
        }

        let primary = field("groq_api_key")
        let override = field("transcription_api_key")
        let base = field("api_base_url")
        let transcriptionURL = field("transcription_api_url")
        // A split setup may have used OpenAI for only one operation. Never
        // expand the scope of either credential without going through setup.
        let sharedOpenAIKey = !primary.isEmpty && isOpenAI(base)
            && (transcriptionURL.isEmpty || isOpenAI(transcriptionURL))
            && (override.isEmpty || override == primary)
        let active = existing ?? (sharedOpenAIKey ? primary : nil)

        func store(_ name: String, _ key: String) throws {
            try write(name, key)
            guard try read(name) == key else { throw StorageError.verificationFailed }
        }
        if existing == nil, let active { try store(account, active) }
        if !primary.isEmpty, primary != active { try store("legacy_primary", primary) }
        if !override.isEmpty, override != active { try store("legacy_transcription", override) }

        for key in ["groq_api_key", "transcription_api_key", "api_base_url", "transcription_api_url", "keychain_migration_done"] {
            settings.removeValue(forKey: key)
        }
        if settings.isEmpty {
            try FileManager.default.removeItem(at: file)
        } else if settings != original {
            try JSONEncoder().encode(settings).write(to: file, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        }
        return LoadResult(key: active)
    }

    private enum StorageError: Error {
        case keychain(OSStatus)
        case verificationFailed
    }

    private static func query(_ name: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: name
        ]
    }

    private static func read(_ name: String) throws -> String? {
        var attributes = query(name)
        attributes[kSecReturnData as String] = true
        attributes[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(attributes as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw StorageError.keychain(status) }
        guard let data = result as? Data, let value = String(data: data, encoding: .utf8) else {
            throw StorageError.verificationFailed
        }
        return value
    }

    private static func write(_ name: String, _ key: String) throws {
        let attributes = query(name)
        let changes = [kSecValueData as String: Data(key.utf8)]
        var status = SecItemUpdate(attributes as CFDictionary, changes as CFDictionary)
        if status == errSecItemNotFound {
            var item = attributes
            item[kSecValueData as String] = Data(key.utf8)
            status = SecItemAdd(item as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw StorageError.keychain(status) }
    }
}

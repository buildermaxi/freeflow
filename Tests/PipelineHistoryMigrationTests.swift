import CoreData
import Foundation

enum PipelineHistoryMigrationTests {
    static func run() {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let url = directory.appendingPathComponent("PipelineHistory.sqlite")
        let legacy = PipelineHistoryItem(
            intent: .commandManual, selectedText: "synthetic selection", timestamp: Date(),
            rawTranscript: "synthetic raw", postProcessedTranscript: "synthetic edited",
            postProcessingPrompt: "legacy marker", postProcessingStatus: "Done",
            debugStatus: "", customVocabulary: "", audioFileName: "synthetic.wav"
        )
        let clean = PipelineHistoryItem(
            timestamp: Date(), rawTranscript: "synthetic", postProcessedTranscript: "synthetic",
            postProcessingPrompt: "clean marker", postProcessingStatus: "Done",
            debugStatus: "", customVocabulary: ""
        )

        func legacyEntry(in context: NSManagedObjectContext) throws -> PipelineHistoryEntry {
            let request = NSFetchRequest<PipelineHistoryEntry>(entityName: "PipelineHistoryEntry")
            request.predicate = NSPredicate(format: "id == %@", legacy.id as CVarArg)
            guard let entry = try context.fetch(request).first else { fatalError("Missing legacy entry") }
            return entry
        }

        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: directory) }
            try autoreleasepool {
                let store = PipelineHistoryStore(storeURL: url)
                _ = try store.append(legacy, maxCount: 2)
                _ = try store.append(clean, maxCount: 2)
                let context = store.viewContext
                try context.performAndWait {
                    let entry = try legacyEntry(in: context)
                    entry.contextSummary = "marker"
                    entry.contextScreenshotStatus = "marker"
                    entry.contextScreenshotDataURL = "marker"
                    entry.contextAppName = "marker"
                    entry.contextBundleIdentifier = "marker"
                    entry.contextWindowTitle = "marker"
                    entry.contextPrompt = "marker"
                    entry.contextSystemPrompt = "marker"
                    entry.capturedSelection = "marker"
                    try context.save()
                    // Model a failed cleanup that rolls back to the original row.
                    entry.postProcessingPrompt = nil
                    context.rollback()
                    TestSupport.expectEqual(entry.postProcessingPrompt, legacy.postProcessingPrompt)
                }
                let row = store.loadAllHistory().first { $0.id == legacy.id }
                TestSupport.expect(row != nil && row?.postProcessingPrompt == nil, "Hide legacy prompts after rollback")
            }

            try autoreleasepool {
                let store = PipelineHistoryStore(storeURL: url)
                TestSupport.expect(!store.legacyCleanupFailed, "History cleanup failed")
                let context = store.viewContext
                try context.performAndWait {
                    context.reset() // Read the persisted changes, bypassing cached objects.
                    let entry = try legacyEntry(in: context)
                    TestSupport.expectEqual(entry.contextSummary, "")
                    TestSupport.expectEqual(entry.contextScreenshotStatus, "")
                    TestSupport.expectEqual(entry.contextScreenshotDataURL, nil)
                    TestSupport.expectEqual(entry.contextAppName, nil)
                    TestSupport.expectEqual(entry.contextBundleIdentifier, nil)
                    TestSupport.expectEqual(entry.contextWindowTitle, nil)
                    TestSupport.expectEqual(entry.contextPrompt, nil)
                    TestSupport.expectEqual(entry.contextSystemPrompt, nil)
                    TestSupport.expectEqual(entry.capturedSelection, nil)
                    TestSupport.expectEqual(entry.postProcessingPrompt, nil)
                }
                let rows = store.loadAllHistory()
                TestSupport.expectEqual(rows.count, 2)
                let row = rows.first { $0.id == legacy.id }
                TestSupport.expectEqual(row?.intent, legacy.intent)
                TestSupport.expectEqual(row?.selectedText, legacy.selectedText)
                TestSupport.expectEqual(row?.rawTranscript, legacy.rawTranscript)
                TestSupport.expectEqual(row?.postProcessedTranscript, legacy.postProcessedTranscript)
                TestSupport.expectEqual(row?.audioFileName, legacy.audioFileName)
                TestSupport.expectEqual(rows.first { $0.id == clean.id }?.postProcessingPrompt, clean.postProcessingPrompt)
            }
        } catch {
            fatalError("Synthetic SQLite migration failed")
        }
    }
}

import Foundation

@main
struct FreeFlowTests {
    static func main() async {
        KeychainMigrationTests.run()
        await LLMAPITransportTests.run()
        ConfiguredTimeoutTests.run()
        RecordingCaptureTimingTests.run()
        RecordingTimerPreferenceTests.run()
        PipelineHistoryMigrationTests.run()
        PipelineHistoryRetryTests.run()
        SetupWindowLayoutTests.run()
        ShortcutCleanupPreferenceTests.run()
        OriginalFieldInsertionPreferenceTests.run()
        ShortcutCoreTests.run()
        LLMCooldownManagerTests.run()
        PostProcessingServiceTests.run()
        TranscriptionErrorPresentationCoreTests.run()
        TranscriptTextCoreTests.run()
        AppTextInsertionCoreTests.run()
        AppTextInsertionDispatchTests.run()
        LazyAccessibilityActivationCoreTests.run()
        await TranscriptionServiceTests.run()
        APIConfigurationDraftTests.run()
        WaveformAmplitudeTests.run()
        print("FreeFlowTests passed")
    }
}

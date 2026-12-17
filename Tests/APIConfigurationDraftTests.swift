enum APIConfigurationDraftTests {
    static func run() {
        var draft = APIConfigurationDraft()
        let saved = ValidatedAPIConfiguration(apiKey: "saved")
        let replacement = ValidatedAPIConfiguration(apiKey: "replacement")
        draft.present(saved)
        draft.reconcile(replacement)
        TestSupport.expectEqual(draft.configuration, replacement)
        draft.apiKey = " pending "
        let submission = draft.submission
        draft.reconcile(saved)
        TestSupport.expect(draft.matches(submission), "Preserve unsaved edits across windows")
        draft.apiKey = "newer"
        TestSupport.expect(!draft.accept(replacement, for: submission), "Ignore stale validations")
        let old = draft.submission
        draft.dismiss()
        draft.present(saved)
        TestSupport.expect(!draft.isCurrent(old), "Ignore submissions from a closed presentation")
        draft.apiKey = " replacement "
        let current = draft.submission
        TestSupport.expect(draft.accept(replacement, for: current), "Normalize the validated submission")
        TestSupport.expect(draft.showsSavedSuccess(replacement, committed: replacement), "Show successful save")
        TestSupport.expect(!draft.showsSavedSuccess(replacement, committed: saved), "Hide stale success")
    }
}

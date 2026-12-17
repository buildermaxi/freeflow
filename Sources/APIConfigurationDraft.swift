import Foundation

struct ValidatedAPIConfiguration: Equatable, Sendable {
    let apiKey: String
}

/// Keep unsaved edits separate from the key committed by another window.
struct APIConfigurationDraft {
    var apiKey = ""

    private var baseline: ValidatedAPIConfiguration?
    private var presentation = UUID()
    private var isPresented = false

    struct Submission: Sendable {
        let configuration: ValidatedAPIConfiguration
        fileprivate let presentation: UUID
    }

    var configuration: ValidatedAPIConfiguration {
        ValidatedAPIConfiguration(apiKey: apiKey)
    }

    var submission: Submission {
        Submission(configuration: configuration, presentation: presentation)
    }

    mutating func present(_ saved: ValidatedAPIConfiguration) {
        presentation = UUID()
        isPresented = true
        reconcile(saved)
    }

    mutating func dismiss() {
        isPresented = false
    }

    func isCurrent(_ submission: Submission) -> Bool {
        isPresented && presentation == submission.presentation
    }

    func matches(_ submission: Submission) -> Bool {
        isCurrent(submission) && configuration == submission.configuration
    }

    mutating func reconcile(_ saved: ValidatedAPIConfiguration) {
        if baseline == nil || apiKey == baseline?.apiKey {
            apiKey = saved.apiKey
        }
        baseline = saved
    }

    /// Normalize only the unchanged form that actually submitted this snapshot.
    /// Other presentations receive the commit through complete-snapshot reconciliation.
    @discardableResult
    mutating func accept(_ saved: ValidatedAPIConfiguration, for submission: Submission) -> Bool {
        guard matches(submission) else { return false }
        apiKey = saved.apiKey
        baseline = saved
        return true
    }

    func showsSavedSuccess(_ successful: ValidatedAPIConfiguration?, committed: ValidatedAPIConfiguration) -> Bool {
        isPresented && successful == configuration && successful == committed
    }
}

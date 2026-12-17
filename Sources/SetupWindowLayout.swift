import CoreGraphics

enum SetupWindowLayout {
    static let contentWidth: CGFloat = 520
    static let preferredContentHeight: CGFloat = 680
    static let minimumContentHeight: CGFloat = 420

    /// Height for the onboarding window's content, given the height of the
    /// screen's visible frame (excluding the menu bar and Dock).
    static func contentHeight(forVisibleScreenHeight available: CGFloat?) -> CGFloat {
        guard let available, available.isFinite, available > 0 else {
            return preferredContentHeight
        }
        return max(minimumContentHeight, min(preferredContentHeight, available.rounded(.down)))
    }
}

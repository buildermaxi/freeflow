import Foundation
import ApplicationServices
import AppKit

/// Only used locally to target insertion and resolve Edit Mode.
struct AppSelectionSnapshot {
    let processIdentifier: pid_t?
    let selectedText: String?
    let textInsertionTarget: AppTextInsertionTarget?
    let usesOriginalFieldInsertion: Bool
}

final class SelectionService {
    func collectSelectionSnapshot(readSelection: Bool, captureInsertionTarget: Bool) -> AppSelectionSnapshot {
        guard let frontmostApp = NSWorkspace.shared.frontmostApplication else {
            return AppSelectionSnapshot(
                processIdentifier: nil,
                selectedText: nil,
                textInsertionTarget: nil,
                usesOriginalFieldInsertion: captureInsertionTarget
            )
        }

        let appElement = AXUIElementCreateApplication(frontmostApp.processIdentifier)
        let textInsertionTarget = captureInsertionTarget ? AppTextInsertionTarget.capture(
            from: appElement, processIdentifier: frontmostApp.processIdentifier
        ) : nil
        return AppSelectionSnapshot(
            processIdentifier: frontmostApp.processIdentifier,
            selectedText: readSelection && (!captureInsertionTarget || textInsertionTarget != nil) ? rawSelectedText(from: appElement) : nil,
            textInsertionTarget: textInsertionTarget,
            usesOriginalFieldInsertion: captureInsertionTarget
        )
    }

    private func rawSelectedText(from appElement: AXUIElement) -> String? {
        if let focusedElement = accessibilityElement(from: appElement, attribute: kAXFocusedUIElementAttribute as CFString),
           let selectedText = accessibilityRawString(from: focusedElement, attribute: kAXSelectedTextAttribute as CFString) {
            return selectedText
        }

        if let selectedText = accessibilityRawString(from: appElement, attribute: kAXSelectedTextAttribute as CFString) {
            return selectedText
        }

        return nil
    }

    private func accessibilityElement(from element: AXUIElement, attribute: CFString) -> AXUIElement? {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, attribute, &value)
        guard result == .success,
              let rawValue = value,
              CFGetTypeID(rawValue) == AXUIElementGetTypeID() else {
            return nil
        }
        return unsafeBitCast(rawValue, to: AXUIElement.self)
    }

    private func accessibilityRawString(from element: AXUIElement, attribute: CFString) -> String? {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, attribute, &value)
        guard result == .success, let stringValue = value as? String else { return nil }
        return stringValue.isEmpty ? nil : stringValue
    }
}

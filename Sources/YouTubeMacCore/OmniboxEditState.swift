import Foundation

/// Outcome of a `TextField` blur event inside the unified navigation omnibox.
public enum OmniboxBlurOutcome: Equatable, Sendable {
    /// Ignore transient blur events while the field has not yet received first-responder focus.
    case ignore
    /// Clear-button tap momentarily moved focus; keep editing active and refocus the field.
    case refocusField
    /// Genuine user blur after editing began; collapse the omnibox back to the pill and sync URL text.
    case collapseAndSync
}

/// Pure, SwiftUI-independent state machine for unified omnibox click-to-type focus transitions.
/// Decouples editing lifecycle (`isEditing`) from SwiftUI's transient `@FocusState` mount timing.
public struct OmniboxEditState: Equatable, Sendable {
    public private(set) var isEditing: Bool
    public private(set) var hasReceivedFieldFocus: Bool
    public private(set) var suppressNextBlurCollapse: Bool
    public private(set) var pendingSelectAll: Bool

    public init(
        isEditing: Bool = false,
        hasReceivedFieldFocus: Bool = false,
        suppressNextBlurCollapse: Bool = false,
        pendingSelectAll: Bool = false
    ) {
        self.isEditing = isEditing
        self.hasReceivedFieldFocus = hasReceivedFieldFocus
        self.suppressNextBlurCollapse = suppressNextBlurCollapse
        self.pendingSelectAll = pendingSelectAll
    }

    /// Transitions the omnibox into editing mode before `@FocusState` is assigned on the mounted `TextField`.
    public mutating func beginEditing(clearInput: Bool) {
        let wasEditing = isEditing
        isEditing = true
        if !wasEditing {
            hasReceivedFieldFocus = false
        }
        suppressNextBlurCollapse = false
        pendingSelectAll = !clearInput
    }

    /// Records that the mounted `TextField` genuinely gained focus and returns whether its text should be selected.
    public mutating func fieldDidGainFocus() -> Bool {
        isEditing = true
        hasReceivedFieldFocus = true
        suppressNextBlurCollapse = false
        let shouldSelectAll = pendingSelectAll
        pendingSelectAll = false
        return shouldSelectAll
    }

    /// Evaluates a `TextField` focus-loss event and returns how the view should respond.
    public mutating func fieldDidLoseFocus() -> OmniboxBlurOutcome {
        guard isEditing else {
            return .ignore
        }
        if suppressNextBlurCollapse {
            suppressNextBlurCollapse = false
            return .refocusField
        }
        guard hasReceivedFieldFocus else {
            return .ignore
        }
        isEditing = false
        hasReceivedFieldFocus = false
        pendingSelectAll = false
        return .collapseAndSync
    }

    /// Marks that the inline clear button was tapped so any transient focus loss triggers refocus instead of collapse.
    public mutating func clearButtonTapped() {
        guard isEditing else { return }
        suppressNextBlurCollapse = true
        pendingSelectAll = false
    }

    /// Resets editing state after submitting a navigation or search query.
    public mutating func submit() {
        resetToCollapsed()
    }

    /// Resets editing state when the user cancels editing (e.g. Escape).
    public mutating func cancel() {
        resetToCollapsed()
    }

    /// Resets editing state when the Command Palette opens over the window.
    public mutating func commandPaletteOpened() {
        resetToCollapsed()
    }

    private mutating func resetToCollapsed() {
        isEditing = false
        hasReceivedFieldFocus = false
        suppressNextBlurCollapse = false
        pendingSelectAll = false
    }
}

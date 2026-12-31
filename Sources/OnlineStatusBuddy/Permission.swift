import AppKit
import ApplicationServices

/// The one permission of the app: to send the mouse movement.
enum Permission {
    /// Asks macOS for it, which puts the app on the list in System Settings, and opens that list.
    @MainActor
    static func ask() {
        // The value of kAXTrustedCheckOptionPrompt, a variable that Swift 6 does not let through.
        guard !AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary) else { return }
        openSettings()
    }

    /// The list goes by the name of Accessibility, or of System & App Protection Override since
    /// macOS 27.3. The address is the same.
    @MainActor
    static func openSettings() {
        let pane = "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Accessibility"
        if let url = URL(string: pane) { NSWorkspace.shared.open(url) }
    }
}

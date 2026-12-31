import ServiceManagement

enum LoginItem {
    /// Where macOS does not go along, it is for the user to decide, in the list of login items.
    static func toggle() {
        let app = SMAppService.mainApp
        do {
            if app.status == .enabled { try app.unregister() } else { try app.register() }
        } catch {
            NSLog("Launch at login: \(error.localizedDescription)")
        }
        if app.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    }
}

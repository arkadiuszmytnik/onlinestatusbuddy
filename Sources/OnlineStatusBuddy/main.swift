import AppKit

let defaults = UserDefaults.standard
let keeper = Keeper(preferences: Preferences(from: defaults), mac: .real) { $0.save(to: defaults) }
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let updater = Updater.forThisApp { keeper.preferences.updatesAutomatically }
updater?.start()
let menu = StatusMenu(keeper: keeper, updater: updater)
keeper.look()
// Only on the first start. Later the menu says what is missing and has an item for it.
if keeper.state == .needsPermission, !defaults.bool(forKey: "hasAsked") {
    defaults.set(true, forKey: "hasAsked")
    Permission.ask()
}
app.run()

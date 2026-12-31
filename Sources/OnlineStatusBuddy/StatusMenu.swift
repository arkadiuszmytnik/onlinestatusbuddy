import AppKit
import ServiceManagement
import StatusCore

/// The menu bar item. The menu is built anew each time it opens, so it shows how things stand.
@MainActor
final class StatusMenu: NSObject, NSMenuDelegate {
    private let keeper: Keeper
    private let updater: Updater?
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

    /// The cup steams while the status is kept. macOS 14 has no steaming one.
    nonisolated static func icon(for state: State) -> NSImage? {
        let steaming = state == .watching
            ? NSImage(systemSymbolName: "cup.and.heat.waves.fill", accessibilityDescription: nil) : nil
        return steaming ?? NSImage(systemSymbolName: "cup.and.saucer.fill", accessibilityDescription: nil)
    }

    init(keeper: Keeper, updater: Updater?) {
        self.keeper = keeper
        self.updater = updater
        super.init()
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        item.menu = menu
        keeper.onChange = { [weak self] in self?.updateIcon() }
        updateIcon()
    }

    /// Dimmed whenever the status is not being kept. VoiceOver says why.
    private func updateIcon() {
        item.button?.image = Self.icon(for: keeper.state)
        item.button?.appearsDisabled = keeper.state != .watching
        item.button?.setAccessibilityLabel("OnlineStatusBuddy, \(Self.text(for: keeper.state).localized)")
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        keeper.look()
        menu.removeAllItems()
        let status = NSMenuItem(title: Self.text(for: keeper.state).localized, action: nil, keyEquivalent: "")
        status.isEnabled = false
        menu.addItem(status)
        if keeper.state == .needsPermission {
            menu.addItem(ActionItem(Text.openSettings.localized) { Permission.ask() })
        } else if keeper.state == .blocked {
            menu.addItem(ActionItem(Text.openSettings.localized) { Permission.openSettings() })
        }
        menu.addItem(.separator())
        menu.addItem(ActionItem(Text.enabled.localized, isOn: keeper.preferences.isOn) { [keeper] in
            keeper.preferences.isOn.toggle()
        })
        menu.addItem(scheduleItem())
        menu.addItem(ActionItem(Text.launchAtLogin.localized, isOn: SMAppService.mainApp.status == .enabled) {
            LoginItem.toggle()
        })
        menu.addItem(.separator())
        if let updater {
            addUpdateItems(to: menu, updater)
            menu.addItem(.separator())
        }
        menu.addItem(ActionItem(Text.quit.localized) { NSApp.terminate(nil) })
    }

    private func addUpdateItems(to menu: NSMenu, _ updater: Updater) {
        menu.addItem(ActionItem(Text.updateAutomatically.localized,
                                isOn: keeper.preferences.updatesAutomatically) { [keeper] in
            keeper.preferences.updatesAutomatically.toggle()
            // Does nothing when it was just switched off.
            Task { await updater.checkByItself() }
        })
        let title = updater.waiting.map { Text.installWaiting.localized($0.description) }
        let check = ActionItem(title ?? Text.checkForUpdates.localized) { Task { await updater.checkNow() } }
        check.isEnabled = !updater.isBusy
        menu.addItem(check)
    }

    nonisolated static func text(for state: State) -> Text {
        switch state {
        case .off: .off
        case .needsPermission: .needsPermission
        case .outsideSchedule: .outsideSchedule
        case .screenNotInUse: .screenNotInUse
        case .watching: .watching
        case .blocked: .blocked
        }
    }

    private func scheduleItem() -> NSMenuItem {
        let submenu = NSMenu()
        submenu.autoenablesItems = false
        let preferences = keeper.preferences
        submenu.addItem(ActionItem(Text.useSchedule.localized, isOn: preferences.usesSchedule) { [keeper] in
            keeper.preferences.usesSchedule.toggle()
        })
        submenu.addItem(.separator())
        // Only for the names of the days: with the language, the start of the week changes as well.
        var named = Calendar.current
        named.locale = Locale(identifier: Bundle.main.preferredLocalizations.first ?? "en")
        for day in Self.week(.current) {
            let name = named.standaloneWeekdaySymbols[day - 1].localizedCapitalized
            submenu.addItem(ActionItem(name, isOn: preferences.schedule.days.contains(day)) { [keeper] in
                keeper.preferences.schedule.days.formSymmetricDifference([day])
            })
        }
        submenu.addItem(.separator())
        submenu.addItem(timeItem(.from, \.start))
        submenu.addItem(timeItem(.to, \.end))

        let item = NSMenuItem(title: Text.schedule.localized, action: nil, keyEquivalent: "")
        item.state = preferences.usesSchedule ? .on : .off
        item.submenu = submenu
        return item
    }

    private func timeItem(_ text: Text, _ time: WritableKeyPath<Schedule, Int>) -> NSMenuItem {
        let chosen = keeper.preferences.schedule[keyPath: time]
        let submenu = NSMenu()
        for minutes in Self.times(including: chosen) {
            submenu.addItem(ActionItem(Self.clock(minutes), isOn: minutes == chosen) { [keeper] in
                keeper.preferences.schedule[keyPath: time] = minutes
            })
        }
        let item = NSMenuItem(title: "\(text.localized) \(Self.clock(chosen))", action: nil, keyEquivalent: "")
        item.submenu = submenu
        return item
    }

    /// The days in the order of the user's calendar, as `Calendar` numbers them.
    nonisolated static func week(_ calendar: Calendar) -> [Int] {
        (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 }
    }

    /// Every half hour of a day in minutes after midnight, and the chosen one where it is another.
    nonisolated static func times(including chosen: Int) -> [Int] {
        Set(stride(from: 0, to: 24 * 60, by: 30)).union([chosen]).sorted()
    }

    /// The time as the user's region writes it. Said in UTC, where no hour is ever left out.
    nonisolated static func clock(_ minutes: Int) -> String {
        var style = Date.FormatStyle(date: .omitted, time: .shortened)
        style.timeZone = .gmt
        return Date(timeIntervalSinceReferenceDate: TimeInterval(minutes * 60)).formatted(style)
    }
}

/// A menu item that carries what it does.
private final class ActionItem: NSMenuItem {
    private let run: @MainActor () -> Void

    init(_ title: String, isOn: Bool = false, run: @escaping @MainActor () -> Void) {
        self.run = run
        super.init(title: title, action: #selector(choose), keyEquivalent: "")
        target = self
        state = isOn ? .on : .off
    }

    required init(coder: NSCoder) { fatalError("not used") }

    @MainActor @objc private func choose() { run() }
}

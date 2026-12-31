import AppKit
import StatusCore

/// Updates from the releases of the project on GitHub: when the user asks, and while Update
/// Automatically is switched on also a minute after each start and once a day from then on. Without
/// either the app makes no connection.
///
/// A release is trusted because the project published it and it came over HTTPS, as with the first
/// installation. No further signature is checked.
@MainActor
final class Updater {
    /// Everything outside, so that tests can play it.
    struct World {
        var isAutomatic: @MainActor () -> Bool
        /// Asks GitHub for the latest release.
        var fetch: @MainActor () async throws -> (status: Int, body: Data)
        /// Comes back only when the app was not replaced, with the reason: an update ends the app.
        var install: @MainActor (Version) async -> String?
        /// Offers a version to the user. True means: install it.
        var offer: @MainActor (Version) async -> Bool
        var tell: @MainActor (_ title: String, _ detail: String) async -> Void
    }

    private(set) var isBusy = false
    /// A newer version that the app found but could not install by itself. The menu offers it.
    private(set) var waiting: Version?
    private let current: Version
    private let world: World

    init(current: Version, world: World) {
        self.current = current
        self.world = world
    }

    /// The clock goes on while the Mac sleeps.
    func start() {
        Task {
            try? await Task.sleep(for: .seconds(60))
            while !Task.isCancelled {
                await checkByItself()
                try? await Task.sleep(for: .seconds(24 * 3600))
            }
        }
    }

    /// The user asked and gets an answer, whatever it is.
    func checkNow() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            switch try await finding() {
            case .upToDate:
                await world.tell(Text.upToDate.localized, Text.upToDateDetail.localized(current.description))
            case .newer(let version):
                guard await world.offer(version) else { return }
                if let reason = await world.install(version) { await world.tell(Text.couldNotInstall.localized, reason) }
            case .refused(let status):
                await world.tell(Text.couldNotCheck.localized, Text.gitHubAnswered.localized(String(status)))
            case .unreadable:
                await world.tell(Text.couldNotCheck.localized, Text.answerUnreadable.localized)
            }
        } catch {
            await world.tell(Text.couldNotCheck.localized, error.localizedDescription)
        }
    }

    /// Nobody asked, so nobody is disturbed: what cannot be installed waits in the menu, and is not
    /// tried again before the next start.
    func checkByItself() async {
        guard world.isAutomatic(), !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        guard case .newer(let version)? = try? await finding(), version != waiting, world.isAutomatic() else { return }
        if await world.install(version) != nil { waiting = version }
    }

    private func finding() async throws -> Release.Finding {
        let answer = try await world.fetch()
        let finding = Release.finding(for: current, status: answer.status, body: answer.body)
        if finding == .upToDate { waiting = nil }
        return finding
    }
}

extension Updater {
    /// The updater of the running app, or nil for a bare binary, which has no version and no installer.
    static func forThisApp(isAutomatic: @escaping @MainActor () -> Bool) -> Updater? {
        guard let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
              let current = Version(version),
              let installer = Bundle.main.url(forResource: "install", withExtension: "sh") else { return nil }
        return Updater(current: current, world: World(
            isAutomatic: isAutomatic,
            fetch: {
                // Keeps neither cookies nor a cache.
                let session = URLSession(configuration: .ephemeral)
                defer { session.finishTasksAndInvalidate() }
                let (body, response) = try await session.data(for: Release.request(from: current))
                return ((response as? HTTPURLResponse)?.statusCode ?? 0, body)
            },
            install: { await UpdateInstaller.install($0, with: installer) },
            offer: { version in
                await alert(Text.updateAvailable.localized(version.description),
                            Text.updateAvailableDetail.localized(current.description),
                            buttons: [Text.install.localized, Text.later.localized]) == .alertFirstButtonReturn
            },
            tell: { title, detail in _ = await alert(title, detail, buttons: [Text.close.localized]) }))
    }

    /// Opened from the run loop and not from here, which is a block of the main queue: the keeper's
    /// clock runs on that queue and would stand still until the alert is closed.
    private static func alert(_ title: String, _ detail: String,
                              buttons: [String]) async -> NSApplication.ModalResponse {
        await withCheckedContinuation { continuation in
            RunLoop.main.perform(inModes: [.common]) {
                MainActor.assumeIsolated {
                    NSApp.activate()
                    let alert = NSAlert()
                    alert.messageText = title
                    alert.informativeText = detail
                    buttons.forEach { alert.addButton(withTitle: $0) }
                    continuation.resume(returning: alert.runModal())
                }
            }
        }
    }
}

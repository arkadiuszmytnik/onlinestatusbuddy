import Foundation
import StatusCore
import Testing
@testable import OnlineStatusBuddy

/// GitHub, the installer and the user, all of them played.
@MainActor
private final class PlayedWorld {
    var tag = "v0.2.0"
    var error: Error?
    var isAutomatic = false
    var accepts = true
    var installResult: String?
    var whileFetching: @MainActor () async -> Void = {}

    var fetches = 0
    var offers: [String] = []
    var installs: [String] = []
    var told: [String] = []

    lazy var updater = Updater(current: Version("0.1.0")!, world: Updater.World(
        isAutomatic: { self.isAutomatic },
        fetch: {
            self.fetches += 1
            await self.whileFetching()
            if let error = self.error { throw error }
            return (200, Data(#"{"tag_name":"\#(self.tag)"}"#.utf8))
        },
        install: { version in
            self.installs.append(version.description)
            return self.installResult
        },
        offer: { version in
            self.offers.append(version.description)
            return self.accepts
        },
        tell: { title, detail in self.told.append("\(title)|\(detail)") }))
}

@MainActor @Test func aNewerReleaseIsInstalledOnlyAfterAYes() async {
    let world = PlayedWorld()
    world.accepts = false
    await world.updater.checkNow()
    #expect(world.offers == ["0.2.0"] && world.installs.isEmpty)
    world.accepts = true
    await world.updater.checkNow()
    #expect(world.installs == ["0.2.0"])
    #expect(world.told.isEmpty)
    #expect(!world.updater.isBusy)
}

@MainActor @Test func whoAsksIsAlwaysAnswered() async {
    let world = PlayedWorld()
    world.tag = "v0.1.0"
    await world.updater.checkNow()
    world.error = URLError(.notConnectedToInternet, userInfo: [NSLocalizedDescriptionKey: "offline"])
    await world.updater.checkNow()
    world.error = nil
    world.tag = "v0.2.0"
    world.installResult = "no space left"
    await world.updater.checkNow()
    #expect(world.told == ["OnlineStatusBuddy Is Up to Date|Version 0.1.0 is the latest.",
                           "Could Not Check for Updates|offline",
                           "Could Not Install the Update|no space left"])
    #expect(!world.updater.isBusy)
}

@MainActor @Test func nothingGoesToTheNetworkUntilItIsSwitchedOn() async {
    let world = PlayedWorld()
    await world.updater.checkByItself()
    #expect(world.fetches == 0)
}

@MainActor @Test func switchedOnItInstallsWithoutAWord() async {
    let world = PlayedWorld()
    world.isAutomatic = true
    await world.updater.checkByItself()
    #expect(world.installs == ["0.2.0"])
    #expect(world.offers.isEmpty && world.told.isEmpty)
    #expect(world.updater.waiting == nil)
}

@MainActor @Test func whatCouldNotBeInstalledByItselfWaitsInTheMenu() async {
    let world = PlayedWorld()
    world.isAutomatic = true
    world.installResult = "could not sign the app"
    await world.updater.checkByItself()
    #expect(world.told.isEmpty)
    #expect(world.updater.waiting == Version("0.2.0"))
    // It is not tried again, which could ask for a password every day. The next release is.
    await world.updater.checkByItself()
    #expect(world.installs == ["0.2.0"])
    world.tag = "v0.3.0"
    await world.updater.checkByItself()
    #expect(world.installs == ["0.2.0", "0.3.0"])
    // A failed check changes nothing about what waits, and a release that was withdrawn does.
    world.error = URLError(.timedOut)
    await world.updater.checkByItself()
    #expect(world.updater.waiting == Version("0.3.0"))
    world.error = nil
    world.tag = "v0.1.0"
    await world.updater.checkByItself()
    #expect(world.updater.waiting == nil)
}

@MainActor @Test func switchedOffWhileItWasAskingItInstallsNothing() async {
    let world = PlayedWorld()
    world.isAutomatic = true
    world.whileFetching = { world.isAutomatic = false }
    await world.updater.checkByItself()
    #expect(world.fetches == 1 && world.installs.isEmpty)
}

@MainActor @Test func thereIsOnlyOneCheckAtATime() async {
    let world = PlayedWorld()
    world.isAutomatic = true
    world.whileFetching = {
        world.whileFetching = {}
        #expect(world.updater.isBusy)
        await world.updater.checkNow()
        await world.updater.checkByItself()
    }
    await world.updater.checkNow()
    #expect(world.fetches == 1 && world.installs.count == 1)
}

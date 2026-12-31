import Foundation
import StatusCore
import Testing
@testable import OnlineStatusBuddy

@Test func theInstallerIsToldWhatToFetchAndNothingElseSteersIt() {
    let environment = UpdateInstaller.environment(
        base: ["HOME": "/Users/someone", "TMPDIR": "/var/x/", "USER": "someone", "LOGNAME": "someone",
               "PATH": "/opt/odd", "BASH_ENV": "/tmp/x", "DYLD_INSERT_LIBRARIES": "/tmp/x", "SIGN_IDENTITY": "Mine",
               "STATUSBUDDY_URL": "https://example.com/x.zip"],
        version: Version("0.2.0")!, directory: "/Users/someone/Applications")
    #expect(environment == [
        "HOME": "/Users/someone", "TMPDIR": "/var/x/", "USER": "someone", "LOGNAME": "someone",
        "PATH": "/usr/bin:/bin:/usr/sbin:/sbin",
        "STATUSBUDDY_URL": Release.archive(of: Version("0.2.0")!).absoluteString,
        "STATUSBUDDY_EXPECT_VERSION": "0.2.0",
        "STATUSBUDDY_INSTALL_DIR": "/Users/someone/Applications",
        "STATUSBUDDY_OPEN_ONLY_IF_RUNNING": "1",
    ])
}

@Test func theAppIsReplacedWhereItIsOrNotAtAll() {
    func directory(_ path: String, isWritable: Bool = true) -> String? {
        UpdateInstaller.directory(of: URL(filePath: path), isWritable: { _ in isWritable })
    }
    #expect(directory("/Users/someone/Applications/OnlineStatusBuddy.app") == "/Users/someone/Applications")
    #expect(directory("/Applications/OnlineStatusBuddy.app", isWritable: false) == nil)
    // The installer knows only one name.
    #expect(directory("/Applications/OnlineStatusBuddy 2.app") == nil)
    // macOS runs a quarantined app from a copy elsewhere.
    #expect(directory("/private/var/folders/ab/T/AppTranslocation/12/d/OnlineStatusBuddy.app") == nil)
}

/// Runs a small shell script in the place of the installer.
private func run(_ script: String) async throws -> (reason: String?, log: String) {
    let folder = FileManager.default.temporaryDirectory.appending(path: "OnlineStatusBuddyTests.\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let (file, log) = (folder.appending(path: "install.sh"), folder.appending(path: "Logs/install.log"))
    try script.write(to: file, atomically: true, encoding: .utf8)
    _ = await UpdateInstaller.run(script: file, environment: ["FIRST": "run"], log: log)
    let reason = await UpdateInstaller.run(script: file, environment: ["ONLY": "this"], log: log)
    return (reason, try String(contentsOf: log, encoding: .utf8))
}

@Test func anInstallerThatEndsWellLeavesNoReason() async throws {
    let result = try await run("echo $ONLY$FIRST\n")
    #expect(result.reason == nil)
    // The log is that of the last run.
    #expect(result.log == "this\n")
}

@Test func theReasonIsTheLastComplaintOfTheInstaller() async throws {
    let complaint = "echo 'OnlineStatusBuddy installer: not this' >&2; echo 'OnlineStatusBuddy installer: no luck' >&2"
    #expect(try await run("\(complaint); echo bye; exit 3").reason == "no luck")
    #expect(try await run("echo 'codesign: errSec'; exit 1").reason == "codesign: errSec")
    #expect(try await run("exit 7").reason == "The installer ended with status 7.")
}

@Test func anInstallerThatCannotBeStartedSaysSo() async {
    let reason = await UpdateInstaller.run(script: URL(filePath: "/missing.sh"), environment: [:],
                                           log: URL(filePath: "/dev/null/no/install.log"))
    #expect(reason?.isEmpty == false)
}

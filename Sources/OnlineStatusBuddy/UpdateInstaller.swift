import Foundation
import StatusCore

/// Installs a release with the installer the app carries, scripts/install.sh: the same steps as the
/// first time, so the app is signed with the identity of this Mac and keeps its permission.
enum UpdateInstaller {
    /// Installs a version over the running app. Comes back only when that did not work, with the reason:
    /// the installer makes this app quit and opens the new one.
    static func install(_ version: Version, with installer: URL) async -> String? {
        let app = Bundle.main.bundleURL
        guard let directory = directory(of: app, isWritable: FileManager.default.isWritableFile(atPath:)) else {
            return Text.cannotReplaceHere.localized(app.deletingLastPathComponent().path)
        }
        return await run(script: installer,
                         environment: environment(base: ProcessInfo.processInfo.environment, version: version,
                                                  directory: directory),
                         log: URL.libraryDirectory.appending(path: "Logs/OnlineStatusBuddy/install.log"))
    }

    /// Made from scratch, so that nothing the app was started with can steer the shell.
    static func environment(base: [String: String], version: Version, directory: String) -> [String: String] {
        var environment = base.filter { ["HOME", "USER", "LOGNAME", "TMPDIR"].contains($0.key) }
        environment["PATH"] = "/usr/bin:/bin:/usr/sbin:/sbin"
        environment["STATUSBUDDY_URL"] = Release.archive(of: version).absoluteString
        environment["STATUSBUDDY_EXPECT_VERSION"] = version.description
        environment["STATUSBUDDY_INSTALL_DIR"] = directory
        environment["STATUSBUDDY_OPEN_ONLY_IF_RUNNING"] = "1"
        return environment
    }

    /// The folder the app can be replaced in, or nil: under another name, where the user may not
    /// write, or in the copy elsewhere from which macOS runs a quarantined app.
    static func directory(of app: URL, isWritable: (String) -> Bool) -> String? {
        let directory = app.deletingLastPathComponent().path
        guard app.lastPathComponent == "OnlineStatusBuddy.app", !directory.contains("/AppTranslocation/"),
              isWritable(directory) else { return nil }
        return directory
    }

    /// Runs the installer and returns why it failed, or nil. Its output goes to a file and not to a
    /// pipe, because it outlives this app.
    static func run(script: URL, environment: [String: String], log: URL) async -> String? {
        do {
            try FileManager.default.createDirectory(at: log.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data().write(to: log)
            let output = try FileHandle(forWritingTo: log)
            defer { try? output.close() }
            let process = Process()
            process.executableURL = URL(filePath: "/bin/bash")
            process.arguments = [script.path]
            process.environment = environment
            process.standardInput = FileHandle.nullDevice
            process.standardOutput = output
            process.standardError = output
            let status = try await withCheckedThrowingContinuation { continuation in
                process.terminationHandler = { continuation.resume(returning: $0.terminationStatus) }
                do { try process.run() } catch { continuation.resume(throwing: error) }
            }
            return status == 0 ? nil : reason(in: try String(contentsOf: log, encoding: .utf8), status: status)
        } catch {
            return error.localizedDescription
        }
    }

    /// The last complaint of the installer, else its last line. Both are English, as all it prints.
    private static func reason(in output: String, status: Int32) -> String {
        let prefix = "OnlineStatusBuddy installer: "
        let lines = output.split(whereSeparator: \.isNewline).map(String.init)
        return lines.last { $0.hasPrefix(prefix) }.map { String($0.dropFirst(prefix.count)) }
            ?? lines.last ?? Text.installerEnded.localized(String(status))
    }
}

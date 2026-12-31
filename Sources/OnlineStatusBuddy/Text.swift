import Foundation

/// Every text of the app. The English one is the key under which the translations are found.
enum Text: String, CaseIterable {
    case watching = "Keeping Your Status"
    case off = "Switched Off"
    case outsideSchedule = "Waiting for the Schedule"
    case screenNotInUse = "Paused: the Screen Is Locked or Asleep"
    case needsPermission = "Permission Needed"
    case blocked = "Not Working: macOS Blocks the Mouse Movement"
    case openSettings = "Allow in System Settings…"

    case enabled = "Enabled"
    case schedule = "Schedule"
    case useSchedule = "Use Schedule"
    case from = "From"
    case to = "To"
    case launchAtLogin = "Launch at Login"
    case quit = "Quit OnlineStatusBuddy"

    case updateAutomatically = "Update Automatically"
    case checkForUpdates = "Check for Updates…"
    case installWaiting = "Install Version %@…"
    case updateAvailable = "OnlineStatusBuddy %@ Is Available"
    case updateAvailableDetail = "You have version %@. Installing the update restarts OnlineStatusBuddy."
    case install = "Install"
    case later = "Later"
    case close = "Close"
    case upToDate = "OnlineStatusBuddy Is Up to Date"
    case upToDateDetail = "Version %@ is the latest."
    case couldNotCheck = "Could Not Check for Updates"
    case gitHubAnswered = "GitHub answered with status %@."
    case answerUnreadable = "The answer from GitHub could not be read."
    case couldNotInstall = "Could Not Install the Update"
    case cannotReplaceHere = "The app cannot be replaced where it is, in %@. Install it again as the README says."
    case installerEnded = "The installer ended with status %@."

    var localized: String { NSLocalizedString(rawValue, comment: "") }

    /// With the one gap of the text filled in.
    func localized(_ filling: String) -> String { String(format: localized, filling) }
}

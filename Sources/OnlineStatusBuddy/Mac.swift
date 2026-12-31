import AppKit
import ApplicationServices
import IOKit.pwr_mgt

/// Everything the app asks of macOS to keep the status, in one place. Tests put closures of their
/// own here, so that none of them moves the pointer or waits.
@MainActor
struct Mac {
    /// Seconds since the last input of any kind, which is what chat apps look at as well.
    var idle: () -> TimeInterval
    /// Sends one mouse movement to the place where the pointer already is.
    var moveInPlace: () -> Void
    /// Whether the user gave the app its permission.
    var mayPost: () -> Bool
    /// Keeps the displays from turning off by themselves, or lets go of them again.
    var keepScreenOn: (Bool) -> Void
    /// False while the Mac is locked, its displays sleep or another user is at it.
    var isScreenInUse: () -> Bool
    var isButtonDown: () -> Bool
    var now: () -> Date
    var calendar: () -> Calendar
    /// Runs the action once, after so many seconds. Calling what it returns prevents that.
    var after: (TimeInterval, @escaping @MainActor () -> Void) -> () -> Void
}

extension Mac {
    /// What `keepScreenOn` holds at the moment. macOS lets go of it too when the app ends.
    private static var screenHold: IOPMAssertionID?

    static let real = Mac(
        idle: {
            // The header calls this value kCGAnyInputEventType, a name Swift does not get to see.
            CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
        },
        moveInPlace: {
            guard let place = CGEvent(source: nil)?.location else { return }
            CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: place, mouseButton: .left)?
                .post(tap: .cgSessionEventTap)
        },
        // Not CGPreflightPostEventAccess, which repeats its first answer until the app is restarted.
        mayPost: { AXIsProcessTrusted() },
        keepScreenOn: { isWanted in
            if isWanted, screenHold == nil {
                var id = IOPMAssertionID(0)
                let result = IOPMAssertionCreateWithName(
                    kIOPMAssertPreventUserIdleDisplaySleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn),
                    "OnlineStatusBuddy is keeping your status" as CFString, &id)
                if result == kIOReturnSuccess { screenHold = id }
            } else if !isWanted, let id = screenHold {
                IOPMAssertionRelease(id)
                screenHold = nil
            }
        },
        isScreenInUse: {
            guard CGDisplayIsAsleep(CGMainDisplayID()) == 0,
                  let session = CGSessionCopyCurrentDictionary() as? [String: Any] else { return false }
            // The second key has no public name. Without it the Mac counts as unlocked.
            return session[kCGSessionOnConsoleKey] as? Bool == true
                && session["CGSSessionScreenIsLocked"] as? Bool != true
        },
        isButtonDown: {
            [CGMouseButton.left, .right, .center].contains {
                CGEventSource.buttonState(.combinedSessionState, button: $0)
            }
        },
        now: { Date() },
        calendar: { .current },
        after: { seconds, action in
            // Strict, because macOS stretches the ordinary timers of an app that shows no window.
            let timer = DispatchSource.makeTimerSource(flags: .strict, queue: .main)
            timer.setEventHandler { MainActor.assumeIsolated(action) }
            timer.schedule(deadline: .now() + seconds, leeway: .milliseconds(500))
            timer.activate()
            return { timer.cancel() }
        }
    )
}

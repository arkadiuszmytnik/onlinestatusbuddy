# OnlineStatusBuddy design

A menu bar app that keeps the status of chat apps from turning to away. It does one thing: after a
pause without input it sends one mouse movement that leaves the pointer where it is.

Sections 1 and 2 hold for any system. The rest is about macOS.

## 1. Rules

| Rule | Value | Why |
|---|---|---|
| Pause before a movement | 100 s | Just before the first chat app acts, see below |
| What counts as input | Mouse, keyboard, trackpad, and the movement of the app itself | One clock for both: nothing is sent while somebody works |
| Displays | Kept on while the status is kept | A display that turns off, a screen saver and a lock make chat apps show away at once |
| Schedule | Off at first; Monday to Friday, 9:00 to 18:00 | |
| Locked, displays asleep, another user at the computer | Nothing is sent, and the displays are let go | Chat apps show a locked computer as away anyway |
| Mouse button held | Nothing is sent, the next look is a minute later | It would disturb a drag at rest |
| Limit of a break | None | The app works until it is switched off or the schedule ends |

The app never clicks, never types and never moves the pointer to another place.

What stands in the way is named in this order: switched off, permission missing, outside the
schedule, screen not in use.

The start of the schedule counts and the end does not. An end before the start means the next
morning, and the night belongs to the day it starts on. The same start and end mean the whole day.

### When chat apps turn to away

The defaults of the desktop apps, as published by their makers or read in their code in December 2026.
None of these times was measured. With Teams the app was tried once: the status was still green after 5
minutes and 38 seconds without a touch, while Teams looks at 5 minutes and every 20 seconds.

| App | Away after | Source |
|---|---|---|
| Nextcloud Talk | 2 min | [Code](https://github.com/nextcloud/talk-desktop/blob/v2.3.7/src/talk/renderer/UserStatus/useHeartbeat.ts) |
| Microsoft Teams | 5 min | [Microsoft](https://learn.microsoft.com/en-us/troubleshoot/microsoftteams/teams-im-presence/presence-not-show-actual-status) |
| Mattermost | 5 min | [Code](https://github.com/mattermost/mattermost/blob/master/server/public/model/config.go) |
| Rocket.Chat | 5 min | [Rocket.Chat](https://docs.rocket.chat/docs/user-status) |
| Discord | 10 min | Code of the web client |
| Webex | 10 min | Cisco, for [the time](https://developer.webex.com/docs/api/v1/people/list-people) and for [what counts](https://help.webex.com/article/wghlt5) |
| Slack | 10 or 30 min | [Documentation for developers](https://docs.slack.dev/apis/web-api/user-presence-and-status) and [help pages](https://slack.com/help/articles/201864558-Set-your-Slack-status-and-availability) differ |
| Zoom | 15 min, can be set from 2 | [Zoom](https://support.zoom.com/hc/en/article?id=zm_kb&sysparm_article=KB0062936) |

Nextcloud Talk sets the pause. It learns of new input only every 15 s, so a movement has to come before
105 s, and the remaining 5 s are for a timer that comes late.

No pause helps with apps that count only what happens in their own window: Element, Telegram, WhatsApp
Web, Google Chat by its own words, and most chat apps in a browser. Zulip looks every 15 s
at the last second only, so a movement now and then does not reach it either.

## 2. When the next look is

There is no steady beat. After each look the app sets one timer:

- pause not over yet: for what is left of it, at least 1 s and at most 60 s,
- movement sent: 2 s, to see whether macOS counted it,
- it did not count, or a mouse button is held: 60 s,
- outside the schedule or screen not in use: 60 s,
- permission missing: 5 s,
- switched off: no timer at all.

A change in the menu looks again at once. The menu does so too when it opens.

## 3. What macOS counts

Measured on macOS 27.3.1 (26C91), Apple silicon, on 31 December 2026. Each line was repeated at
least three times with a control that did nothing, except where it says once.

macOS keeps three clocks of idle time:

- `HIDIdleTime` of `IOHIDSystem` in the I/O registry,
- `CGEventSourceSecondsSinceLastEventType` for the HID system state,
- the same function for the combined session state.

| Act | HIDIdleTime | HID system state | Combined session state |
|---|---|---|---|
| `IOPMAssertionDeclareUserActivity` (once) | no | no | no |
| `PreventUserIdleDisplaySleep` assertion (once) | no | no | no |
| `CGWarpMouseCursorPosition`, same place or one point and back (once, without permission) | no | no | no |
| Mouse moved event to the app's own process, without permission | reset | no | no |
| Mouse moved event at the session tap | reset | no | reset |
| Mouse moved event at the HID tap | reset | reset | reset |

The two taps were tried with a permission, the session tap also with no more than "Choose Apps", see
section 4. `HIDIdleTime` follows only when it has stood for about five seconds, so an event that comes
sooner after another leaves it alone.

Microsoft Teams for macOS (26304.1206) asks for the combined session state and any kind of input, in
both places where it asks. This was read from the program itself. Chromium does the same, and with
it the apps built on it. So it takes an event at one of the two taps, and that takes a permission.
Nothing that was tried without a permission resets that clock.

The app uses the session tap. It is enough for that clock, and since macOS 27.3 it takes less than the
HID tap: see section 4. The displays are kept on by an ordinary power assertion, which needs no
permission and is held only while the app is at work.

## 4. The permission

Up to macOS 26 the permission is called Accessibility, in macOS 27.0 to 27.2 Device Control and Data
Access. macOS 27.3 split it. An app such as this one is now on the list System & App Protection Override,
where the user either overrides all protections for it or chooses single apps it may control.

"Choose Apps" with one app is enough. On macOS 27.3.1, with Calculator as the only chosen app and always
allowed, a movement at the session tap set the combined session state back twice in a row, each time
after 100 seconds, while the HID system state went on counting to 200. Others report that events at the
HID tap are dropped with this choice. Apple does not document either, so an update of macOS may change it.

With this choice other apps are not handed the movement. A program that listened to the mouse movements
sent to other apps saw none of three in a row, each of which had set the clock back, while it did see
those of a program with the full permission.

What macOS says about a permission is not proof. `CGPreflightPostEventAccess` repeats the answer it
gave first until the app is restarted, and `AXIsProcessTrusted`, which notices a change at once, is
true since macOS 27.3 even when the app may control no more than one other app. So the app looks at the
clock two seconds after each movement. Where it has not gone back, the menu says so, also after the user
has returned, until a later movement counts. The app tries again a minute later, and keeps the displays
on for that.

## 5. Updates

- The app asks GitHub for the latest release when the user does. While Update Automatically is on, it
  also asks a minute after each start and once a day from then on. That is off at first, and then the
  app makes no connection.
- Only an answer with status 200 and a tag of the form v0.2.0 counts, and only a higher version. The
  address of the archive is made from the parsed version, never from text that GitHub sent.
- The app runs the installer it carries. That one downloads the release, compares it with its checksum
  and hands over to the installer inside, which signs the app, asks the running one to quit and opens the
  new one. The installer refuses a release that holds another version than the app expects or that needs a
  newer macOS, before it touches the installed app.
- A framework that replaces the app with the downloaded one was not used: that one is signed ad hoc, and
  macOS would forget the permission at every update.
- The installer gets an environment made from scratch, so that nothing the app was started with can
  steer the shell. A program that already runs under the account of the user could still change the
  installer in the app folder and act with the permission of the app. That is one more reason to grant no
  more than Calculator.
- A check by the user shows every outcome. One by the app shows none: a release that could not be
  installed waits in the menu and is not tried again before the next start.

## 6. The code

| Target | Role |
|---|---|
| `StatusCore` | Pure logic: `Schedule`; `Rhythm`, which turns a `Situation` into a `Decision`; `Version` and `Release`, which read the answer of GitHub |
| `OnlineStatusBuddy` | The app. `Mac` is a struct of closures and the only place where macOS is asked what it takes to keep the status, and where an event is sent. `Keeper` runs the loop of section 2. `StatusMenu` shows it. `Updater` and `UpdateInstaller` do section 5, with a struct of closures of their own |

Tests put closures of their own into `Mac`. None of them moves a pointer, waits or asks macOS
for a permission.

- The timer is a strict dispatch timer, because macOS stretches the ordinary timers of an app that
  shows no window.
- `CGSSessionScreenIsLocked` is a key without a public name. If it ever goes, a locked Mac counts as
  unlocked, and the check for sleeping displays remains.

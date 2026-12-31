<img src="docs/icon.png" width="128" alt="A speech bubble that is a steaming mug, with three dots, the last one green">

# OnlineStatusBuddy

**OnlineStatusBuddy** has your back when you step away from the keyboard.

You go to make coffee, your status turns yellow, and you worry that someone thinks you are not
working. If that sounds familiar, this app is for you: it keeps your status from going yellow, so
you can take a break in peace.

<img src="docs/menu.png" width="720" alt="The app in the menu bar, with its menu open. The first line says Keeping Your Status. The schedule next to it is set to Monday to Friday, from 9:00 AM to 6:00 PM.">

It can also look after your status all day. That is useful when you want clients to see that they
can write to you at any time. Set a schedule, and it works only on the days and hours you choose.

**How it works:** when you have not touched the mouse or keyboard for 100 seconds, it sends one mouse
movement that leaves the pointer where it is. Your Mac counts that as activity, and it comes just
before the first chat app would turn your status yellow. The movement is so small that you do not see
it, and it does not get in the way of your work or of any app. The app never clicks and never types, so
it cannot answer an incoming call by accident.

It lives in the menu bar and speaks English and Polish. It collects no data. It connects to the network
only for updates, and only when you ask for them.

## Install

Paste this into Terminal:

```sh
curl -fsSL https://github.com/arkadiuszmytnik/onlinestatusbuddy/releases/latest/download/install.sh | bash
```

It downloads the latest release, checks it against the checksum published with it, copies
`OnlineStatusBuddy.app` to the `Applications` folder of your account and opens it. Installing needs no
administrator rights and no developer tools; the permission below does need an administrator. The first lines of
[scripts/install.sh](scripts/install.sh) list everything it changes on your Mac. Read them first if
you like, as with any script you pipe into a shell.

Once, the installer creates a self-signed certificate named `OnlineStatusBuddy Local Signing` in
your login keychain and signs the app with it. macOS ties the permission of an app to its signature,
so this is what lets you grant it once and keep it across updates. Nobody else trusts that
certificate. macOS may ask whether `codesign` may use the key, and wants the password of your login
keychain for it, which is normally your account password. The dialog belongs to macOS, and the installer
does not see what you type.

- **Allow** lets it sign this once, and macOS asks again at the next update.
- **Always Allow** stops the questions. The price: from then on any program running under your
  account can sign code with this key, and code signed with it passes as OnlineStatusBuddy to the
  permission you granted. Choose it only if you accept that.

To update, choose **Check for Updates…** in the menu of the cup, or run the same line again. See
[Updates](#updates).

OnlineStatusBuddy is not notarized, because that needs a paid developer account and the project is
meant to stay free for everyone. What `curl` fetches is not quarantined, so the app opens without a
warning. If you download `OnlineStatusBuddy.zip` from the
[releases page](https://github.com/arkadiuszmytnik/onlinestatusbuddy/releases) in a browser instead,
unpack it, type `bash` and a space in Terminal, drag `install.sh` into the window and press Return.
macOS then refuses to open the app the first time: allow it under System Settings > Privacy &
Security > **Open Anyway**.

It needs macOS 14 or later. It has been tried on one Mac, with Apple silicon and macOS 27.3.1.

## The permission

The app needs one, to send its mouse movement. Without it macOS drops the movement, and a
way around it was looked for and not found. You grant it once, in System Settings > Privacy & Security:

| macOS | Where | What to choose |
|---|---|---|
| 27.3 and later | System & App Protection Override | Click **+**, choose OnlineStatusBuddy, then **Choose Apps**. Pick only Calculator and set it to **Always** (**At Any Time** in the instructions of Apple) |
| 27.0 to 27.2 | Device Control and Data Access | Switch on OnlineStatusBuddy |
| 14 to 26 | Accessibility | Switch on OnlineStatusBuddy |

**Why Calculator?** Since macOS 27.3 an app gets this permission either for everything, with **Override
System Protections**, or for the apps you choose. One chosen app is enough for the movement to get
through. OnlineStatusBuddy does nothing with that app, and Calculator holds nothing of yours, so there is
no need to open all your data and apps to it. Apple does not document this, so an update
of macOS may change it.

Before 27.3 there is no such choice: the permission lets an app control your Mac. That is why the code
is short and open. The app uses the permission in one place, to send a mouse movement to where the
pointer already is.

Only the first row was tried, on macOS 27.3.1. The other two follow what others report.

After each movement the app looks whether macOS counted it. If not, the menu says that it is not working,
because macOS blocks the mouse movement.

## The menu

- **Enabled** switches the app on and off. Switched off it leaves your status alone. Updates have a switch
  of their own.
- **Schedule** holds the days and the hours, from and to. They count once **Use Schedule** is ticked.
  An end before the start means the next morning, the same start and end mean the whole day. The
  schedule does not wake or unlock your Mac.
- **Launch at Login** starts the app with your Mac.
- **Update Automatically** and **Check for Updates…**, see [Updates](#updates).

The first line says what the app is doing. The cup in the menu bar steams while your status is kept (on
macOS 15 and later) and is dimmed whenever it is not.

## Updates

<img src="docs/update.png" width="560" alt="An alert of the app: OnlineStatusBuddy 0.2.0 is available, with the buttons Later and Install.">

The app connects to nothing by itself. Two items in the menu change that, and only GitHub is ever
contacted:

- **Check for Updates…** asks for the latest release of this project. If it is newer than yours, you
  decide whether to install it.
- **Update Automatically** is off until you switch it on. Then the app asks at once, a minute after each
  start and once a day while it runs, and installs a newer release without a question. It shows nothing.
  A release it could not install waits in the menu as **Install Version …**

Either way the app runs the installer it carries, the same script that installed it. The new version is
signed with the certificate of your Mac, so the permission stays. If you answered **Allow** when macOS
asked whether `codesign` may use the key, it asks again at every update, also at an automatic one. What the
installer printed last is in `~/Library/Logs/OnlineStatusBuddy/install.log`.

An update is trusted because this repository published it and it came over HTTPS, like your first
installation. No further signature is checked, so whoever could publish a release in this repository could
reach every Mac that updates automatically. If that is not enough for you, leave **Update Automatically**
off and read what changed before you install.

GitHub learns your IP address, as from any connection, and the version of the app that asks. If you reach
the internet through a proxy, put it in `~/.curlrc` as well: the installer downloads with `curl`, which does
not read the one in System Settings.

## Which chat apps

It is made for apps that ask your Mac how long nobody has touched it. By their code or their
documentation, Teams, Slack, Discord, Webex, Mattermost, Rocket.Chat and Nextcloud Talk do. Zoom only
says that it reacts to inactivity, so there it is likely but not confirmed. I tried it with Teams. The
first of them to act is Nextcloud Talk, after two minutes; Teams takes five.

It does not help with apps that only count what you do in their own window, such as Element, Telegram,
WhatsApp Web, Google Chat and most chat apps in a browser.
[docs/design.md](docs/design.md#when-chat-apps-turn-to-away) lists the times and where they come from.

## Good to know

- **The screen stays on.** While your status is kept, the displays do not turn off by themselves and
  the Mac neither goes to sleep nor locks on its own. Anyone who walks by can then see and use it, so
  lock it when you leave: Control-Command-Q.
- **A locked Mac shows as away,** and so does one that shows a screen saver or sleeps because its lid is
  closed. Chat apps look at the lock, whatever the mouse does. The app does nothing while the Mac is
  locked, while its displays sleep and while another user is at it.
- **On battery** the screen is what takes the power, so expect the battery to last as long as with the
  screen on.
- **Other apps do not notice.** With only Calculator chosen, macOS counts the movement but hands it to no
  other app. Before macOS 27.3 the app under the pointer may get it, and a video player could show its
  controls for a moment.
- **Your phone has a say too.** Teams puts the status together from all your devices, so a phone can
  still change it.

## Build from source

```sh
git clone https://github.com/arkadiuszmytnik/onlinestatusbuddy
cd onlinestatusbuddy
make test
bash scripts/install.sh
```

In a checkout the installer builds the app from your copy of the source and does everything else the
same. The tests need Xcode 16 or later. `make app` only builds `build/OnlineStatusBuddy.app`.

The whole app is about 800 lines of Swift without any library. The place to start reading is
[Mac.swift](Sources/OnlineStatusBuddy/Mac.swift): it holds everything the app asks of macOS to keep the
status, and the one place where an event is sent. Permission.swift and LoginItem.swift hold the rest,
Updater.swift asks GitHub for the latest release, and UpdateInstaller.swift starts scripts/install.sh,
which downloads it. Nothing else connects to the network. [docs/design.md](docs/design.md) says what
was measured and why the app works the way it does.

## Uninstall

1. Untick **Launch at Login** in the menu, then choose **Quit OnlineStatusBuddy**.
2. Delete `~/Applications/OnlineStatusBuddy.app`.
3. Remove OnlineStatusBuddy from the list under System Settings > Privacy & Security that is named in
   [The permission](#the-permission).
4. Remove the settings: `defaults delete io.github.arkadiuszmytnik.OnlineStatusBuddy`, and the log of the
   last update, if there is one: `rm -r ~/Library/Logs/OnlineStatusBuddy`
5. Remove the certificate and its key: `security delete-identity -c "OnlineStatusBuddy Local Signing"`

## License

[MIT](LICENSE). Microsoft Teams is a trademark of Microsoft, and Slack is a trademark of Slack
Technologies. The names of the other chat apps belong to their owners. OnlineStatusBuddy is an independent
project and is not affiliated with, endorsed by or supported by any of them.

#!/usr/bin/env bash
# Installs OnlineStatusBuddy into ~/Applications and gives it a stable identity on this Mac.
#
# It looks around to find out how it was started:
#   1. Next to OnlineStatusBuddy.app, in an unpacked release: it installs that app.
#   2. In a checkout of the source: it builds the app and installs it.
#   3. On its own, for example piped from curl: it downloads the latest release, checks it against
#      the checksum published with it, unpacks it and runs the installer that came inside.
# The app carries this script too and runs it, the third way, to update itself.
#
# What it changes on this Mac, and nothing else:
#   - ~/Applications/OnlineStatusBuddy.app is replaced.
#   - Once, a self-signed certificate "OnlineStatusBuddy Local Signing" with its key is added to your login
#     keychain. The app is signed with it, so that macOS keeps its privacy permission across
#     updates. scripts/signing.sh says more.
#   - A running OnlineStatusBuddy is told to quit, and the new one is opened.
# It does not use sudo and does not ask for a password. macOS itself may ask whether codesign may
# use the new key, and for the password of your login keychain. The installer does not see it.
#
# STATUSBUDDY_URL             the address of the release archive, in place of the latest release
# STATUSBUDDY_INSTALL_DIR     the folder the app goes into, in place of ~/Applications
# STATUSBUDDY_EXPECT_VERSION  the version the app must have, or nothing is installed
# STATUSBUDDY_OPEN_ONLY_IF_RUNNING
#                             set by the app when it updates itself: one that the user has quit in the
#                             meantime stays closed
# SIGN_IDENTITY               the name of the signing identity, in place of the one above. "-" signs
#                             ad hoc: macOS then asks for the permission again after every update. It is
#                             not remembered: an update from the app, or a run without it, signs with the
#                             identity above.
set -euo pipefail

repo="arkadiuszmytnik/onlinestatusbuddy"
bundle_id="io.github.arkadiuszmytnik.OnlineStatusBuddy"
install_dir="${STATUSBUDDY_INSTALL_DIR:-$HOME/Applications}"
installed="$install_dir/OnlineStatusBuddy.app"

# Empty when the script is read from a pipe: then there is nothing around it to look at.
here=""
if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
    here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi

# Named in full, because a bare mktemp on macOS does not look at TMPDIR.
temporary="${TMPDIR:-/tmp}"
work="$(mktemp -d "${temporary%/}/OnlineStatusBuddy-install.XXXXXX")"
# A folder next to the installed app, made by install_app: the new app waits there, and for the
# moment of the exchange so does the old one.
swap=""
# Set when a running OnlineStatusBuddy was asked to quit, and cleared when the new app is in its place.
asked_to_quit=""
# Runs whenever the installer ends, also after a failure or an interruption, and undoes what
# that left half done.
cleanup() {
    rm -rf "$work"
    if [[ -n "$swap" ]]; then
        # Between moving the old app aside and moving the new one in: put the old one back.
        if [[ -e "$swap/previous.app" && ! -e "$installed" ]]; then
            mv "$swap/previous.app" "$installed" 2>/dev/null || true
        fi
        if [[ -e "$swap/previous.app" && ! -e "$installed" ]]; then
            # It could not be put back. Better kept in an odd place than removed.
            echo "OnlineStatusBuddy installer: the app that was installed before is now $swap/previous.app" >&2
        else
            rm -rf "$swap"
        fi
    fi
    # The app that ran was asked to quit and nothing took its place: start it again, once it has
    # gone. One that is still there after two seconds is left as it is.
    if [[ -n "$asked_to_quit" && -e "$installed" ]]; then
        local tries=0
        while is_running && (( tries++ < 20 )); do sleep 0.1; done
        is_running || open "$installed" 2>/dev/null || true
    fi
}
trap cleanup EXIT
# Ending through exit, so that the clean-up above also runs when the installer is interrupted.
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

fail() {
    echo "OnlineStatusBuddy installer: $*" >&2
    exit 1
}

# Whether OnlineStatusBuddy runs, for this user. With -a, because pgrep and pkill of macOS otherwise
# leave out the ancestors of whoever asks, and an app that updates itself is the one that started this.
is_running() {
    pgrep -a -u "$(id -u)" -x OnlineStatusBuddy >/dev/null 2>&1
}

# Case 3. The checksum comes from the same place as the archive, so it catches a broken or cut-off
# download and nothing more.
download_and_run() {
    local url="${STATUSBUDDY_URL:-https://github.com/$repo/releases/latest/download/OnlineStatusBuddy.zip}"
    local protocols="=https"
    # A file address is for trying the installer against an archive on this Mac.
    [[ "$url" == file://* ]] && protocols="=file"

    echo "Downloading $url"
    # A connection that goes quiet for a minute is given up, so that nothing waits on it for ever.
    # A setting to accept any certificate, as some have in ~/.curlrc, does not count here.
    local fetch=(curl --no-insecure --user-agent OnlineStatusBuddy --fail --location --silent --show-error --proto "$protocols" --proto-redir "=https"
                 --connect-timeout 30 --speed-limit 1 --speed-time 60)
    "${fetch[@]}" --output "$work/OnlineStatusBuddy.zip" "$url" \
        || fail "could not download $url. Nothing was installed."
    "${fetch[@]}" --output "$work/OnlineStatusBuddy.zip.sha256" "$url.sha256" \
        || fail "could not download the checksum of the release. Nothing was installed."
    local expected actual
    expected="$(awk '{ print $1; exit }' "$work/OnlineStatusBuddy.zip.sha256")"
    actual="$(shasum -a 256 "$work/OnlineStatusBuddy.zip" | awk '{ print $1 }')"
    [[ -n "$expected" && "$expected" == "$actual" ]] \
        || fail "the download does not match its checksum. Nothing was installed."
    ditto -x -k "$work/OnlineStatusBuddy.zip" "$work/release"
    [[ -f "$work/release/OnlineStatusBuddy/install.sh" && -d "$work/release/OnlineStatusBuddy/OnlineStatusBuddy.app" ]] \
        || fail "the archive does not look like an OnlineStatusBuddy release. Nothing was installed."
    # Not exec: this shell still has the download to clean up.
    bash "$work/release/OnlineStatusBuddy/install.sh"
}

# Cases 1 and 2: signs a copy of the app at $1 and puts it in place. Everything that can fail for
# a reason of its own (a wrong app, no key, no space, no permission, an app that will not quit)
# comes before the first change to the installed app. The exchange itself is two renames, and
# cleanup undoes the first when the second fails or the installer is interrupted in between.
install_app() {
    local source="$1"
    local found
    found="$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$source/Contents/Info.plist" 2>/dev/null || true)"
    [[ "$found" == "$bundle_id" ]] || fail "$source is not OnlineStatusBuddy. Nothing was installed."
    if [[ -n "${STATUSBUDDY_EXPECT_VERSION:-}" ]]; then
        found="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$source/Contents/Info.plist" 2>/dev/null || true)"
        [[ "$found" == "$STATUSBUDDY_EXPECT_VERSION" ]] \
            || fail "the release holds version ${found:-unknown}, not $STATUSBUDDY_EXPECT_VERSION. Nothing was installed."
    fi
    found="$(/usr/libexec/PlistBuddy -c "Print :LSMinimumSystemVersion" "$source/Contents/Info.plist" 2>/dev/null || true)"
    [[ "$(printf '%s\n' "$found" "$(sw_vers -productVersion)" | sort -V | head -1)" == "$found" ]] \
        || fail "this release needs macOS $found or later. Nothing was installed."
    codesign --verify --strict "$source" 2>/dev/null \
        || fail "$source is damaged: its contents do not match its signature. Nothing was installed."
    mkdir -p "$install_dir" 2>/dev/null || true
    [[ -d "$install_dir" && -w "$install_dir" ]] \
        || fail "cannot write to $install_dir. Nothing was installed."

    # shellcheck source=scripts/signing.sh
    source "$here/signing.sh"
    local identity="${SIGN_IDENTITY:-$default_identity}"
    if [[ "$identity" == "-" ]]; then
        echo "Signing ad hoc, as asked: macOS will ask for the permission again after every update."
    elif ! has_identity "$identity"; then
        # An update signs like the copy it replaces, or macOS would forget the permission.
        [[ -z "${STATUSBUDDY_OPEN_ONLY_IF_RUNNING:-}" ]] \
            || fail "this copy was not signed with \"$identity\". Run the installer yourself to update it. Nothing was installed."
        echo "Creating the signing identity \"$identity\" in your login keychain."
        # Not followed by ||: bash would then ignore errors inside the function. A failure says why
        # and ends the installer here, before anything is replaced.
        create_identity "$identity"
    fi

    # The copy is signed, not the original, which stays as it came.
    local staged="$work/OnlineStatusBuddy.app"
    ditto "$source" "$staged"
    [[ "$identity" == "-" ]] \
        || echo "Signing with \"$identity\". macOS may ask whether codesign may use the key, and for the password of your login keychain."
    # The hardened runtime keeps other programs from loading code of their own into the running app.
    codesign --force --options runtime --sign "$identity" "$staged" \
        || fail "could not sign the app. Nothing was installed."

    swap="$(mktemp -d "$install_dir/.OnlineStatusBuddy-install.XXXXXX")" \
        || fail "cannot write to $install_dir. Nothing was installed."
    ditto "$staged" "$swap/OnlineStatusBuddy.app" \
        || fail "could not copy the app into $install_dir. Nothing was installed."

    local was_running=""
    if is_running; then
        was_running=yes
        echo "Quitting the running OnlineStatusBuddy."
        asked_to_quit=yes
        pkill -a -u "$(id -u)" -x OnlineStatusBuddy || true
        local tries=0
        while is_running && (( tries++ < 50 )); do sleep 0.1; done
        # Replacing an app that still runs would leave the old one running in the place of the new.
        ! is_running \
            || fail "OnlineStatusBuddy is still running and did not quit. Quit it and run this again. Nothing was installed."
    fi

    # A failure from here on leaves it to cleanup to put the old app back and to start it again.
    if [[ -e "$installed" ]]; then
        mv "$installed" "$swap/previous.app" \
            || fail "could not move the installed app aside. Nothing was installed."
    fi
    mv "$swap/OnlineStatusBuddy.app" "$installed" \
        || fail "could not put the new app in place. Nothing was installed."
    asked_to_quit=""
    rm -rf "$swap"
    swap=""
    echo
    echo "OnlineStatusBuddy is in $installed."
    if [[ -n "${STATUSBUDDY_OPEN_ONLY_IF_RUNNING:-}" && -z "$was_running" ]]; then
        echo "It was not running, so it was left closed."
        return 0
    fi

    # A copy that came through a browser carries the quarantine mark of macOS, and the installer
    # leaves it there: whether to open an app that is not notarized is for the user to decide.
    local quarantined=""
    xattr -p com.apple.quarantine "$installed" >/dev/null 2>&1 && quarantined=yes
    # The first attempt is what makes macOS offer Open Anyway, so it is made either way.
    if open "$installed" 2>/dev/null && [[ -z "$quarantined" ]]; then
        echo "It is running: look for the cup in the menu bar."
    elif [[ -n "$quarantined" ]]; then
        cat <<QUARANTINE
This copy came through a browser, so macOS marked it as quarantined. OnlineStatusBuddy is not notarized,
which would need a paid developer account, so macOS will not open it until you allow it under
System Settings > Privacy & Security > Open Anyway.
QUARANTINE
    else
        echo "macOS did not open it. Open it from the Applications folder of your account."
    fi

    cat <<DONE

It needs one permission, once: to send the mouse movement that keeps your status. While it is
missing, the second line in the menu of the cup opens the right list in System Settings. On macOS 27.3
and later choose only Calculator there, and set it to Always. Why, and what to do on other versions:
https://github.com/$repo#the-permission
DONE
}

if [[ -n "$here" && -d "$here/OnlineStatusBuddy.app" ]]; then
    install_app "$here/OnlineStatusBuddy.app"
elif [[ -n "$here" && -f "$here/../Package.swift" && -f "$here/bundle.sh" ]]; then
    bash "$here/bundle.sh" >/dev/null
    install_app "$here/../build/OnlineStatusBuddy.app"
else
    download_and_run
fi

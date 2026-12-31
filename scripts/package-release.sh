#!/usr/bin/env bash
# Builds the app and packs what a release carries into build/OnlineStatusBuddy.zip, with its checksum in
# build/OnlineStatusBuddy.zip.sha256: the app, the installer, and the script the installer needs.
#
# SWIFT_BUILD_FLAGS is passed on to scripts/bundle.sh.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"

bash scripts/bundle.sh >/dev/null

stage="$root/build/release/OnlineStatusBuddy"
rm -rf "$root/build/release" "$root/build/OnlineStatusBuddy.zip" "$root/build/OnlineStatusBuddy.zip.sha256"
mkdir -p "$stage"
ditto "$root/build/OnlineStatusBuddy.app" "$stage/OnlineStatusBuddy.app"
cp scripts/install.sh scripts/signing.sh "$stage/"
cat > "$stage/README.txt" <<'TEXT'
OnlineStatusBuddy: keeps your chat status from turning yellow while you are away from the keyboard.

To install, open Terminal, type "bash" and a space, drag install.sh into the window and press
Return. It copies the app to the Applications folder of your account, gives it a stable identity on
this Mac so that macOS keeps its permission across updates, and opens it. The first lines of
install.sh say exactly what it changes.

Documentation, source and uninstalling: https://github.com/arkadiuszmytnik/onlinestatusbuddy
TEXT

cd "$root/build"
# ditto keeps the bundle as it is, symbolic links and all, which zip does not promise. Extended
# attributes are left out: the signature does not need them, and in an archive they turn into
# extra files that break it for anyone who unpacks with a tool other than ditto.
ditto -c -k --keepParent --norsrc --noextattr --noqtn release/OnlineStatusBuddy OnlineStatusBuddy.zip
shasum -a 256 OnlineStatusBuddy.zip > OnlineStatusBuddy.zip.sha256
echo "$root/build/OnlineStatusBuddy.zip"

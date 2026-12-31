#!/usr/bin/env bash
# Builds the release binary, assembles build/OnlineStatusBuddy.app and signs it.
#
# The signature is ad hoc. scripts/install.sh signs the copy it installs with an identity of the Mac
# it runs on, without which macOS would forget the permission of the app after every build.
#
# SWIFT_BUILD_FLAGS adds flags to the build, such as "--arch arm64 --arch x86_64" for a release that
# runs on both kinds of Mac.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"

# Split into words on purpose: the variable holds several flags.
read -r -a build_flags <<< "${SWIFT_BUILD_FLAGS:-}"
# What the build says goes to standard error, where a caller that only wants the path of the app
# from standard output still shows it: some toolchains print compiler errors on standard output.
swift build -c release ${build_flags[@]+"${build_flags[@]}"} >&2
bin_dir="$(swift build -c release ${build_flags[@]+"${build_flags[@]}"} --show-bin-path)"

app="$root/build/OnlineStatusBuddy.app"
# Start from an empty bundle so files left by an earlier build cannot end up under the signature.
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$bin_dir/OnlineStatusBuddy" "$app/Contents/MacOS/OnlineStatusBuddy"
# The debug symbols name the folders of whoever built it.
strip -S "$app/Contents/MacOS/OnlineStatusBuddy"
cp "$root/packaging/Info.plist" "$app/Contents/Info.plist"
# The translations and the icon. The binary finds the translations through the bundle and falls back
# to English without them.
cp -R "$root/packaging/Resources" "$app/Contents/Resources"
# The app runs the installer to update itself.
cp "$root/scripts/install.sh" "$app/Contents/Resources/install.sh"

codesign --force --options runtime --sign - "$app"
echo "$app"

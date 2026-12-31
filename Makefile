.PHONY: build test test-install icon app package install clean

build:
	swift build

test:
	swift test

# Tries the installer from end to end without touching this Mac (see scripts/test-install.sh).
test-install:
	bash scripts/test-install.sh

# Draws the app icon anew, for the app and for the README. Only needed after a change to
# scripts/make-icon.swift: the pictures are checked in.
icon:
	swift scripts/make-icon.swift

app:
	bash scripts/bundle.sh

# Packs what a release carries into build/OnlineStatusBuddy.zip, for Apple silicon and Intel. The release
# workflow does this for a pushed tag; here it is for trying it out.
package:
	SWIFT_BUILD_FLAGS="--arch arm64 --arch x86_64" bash scripts/package-release.sh

# Builds the app, signs it with an identity of this Mac and puts it in ~/Applications.
install:
	bash scripts/install.sh

clean:
	swift package clean
	rm -rf build

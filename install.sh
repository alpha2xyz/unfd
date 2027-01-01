#!/bin/bash
# Installs or updates unfd from the latest GitHub release.
#   curl -fsSL https://raw.githubusercontent.com/alpha2xyz/unfd/main/install.sh | bash
# A file downloaded with curl carries no quarantine mark, so macOS opens the app without the "Not Opened" block.
# Safe to run twice: it only ever replaces /Applications/unfd.app with the release it just downloaded.
set -euo pipefail

REPO="alpha2xyz/unfd"
APP="/Applications/unfd.app"

if [ "$(uname -s)" != "Darwin" ]; then
  echo "unfd runs on macOS only." >&2
  exit 1
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

echo "Looking for the latest unfd release..."
release="$(curl -fsSL "https://api.github.com/repos/$REPO/releases/latest")"
url="$(printf '%s' "$release" | grep -o '"browser_download_url": *"[^"]*\.zip"' | head -n 1 | sed 's/.*"\(https:[^"]*\)"$/\1/')"
tag="$(printf '%s' "$release" | grep -o '"tag_name": *"[^"]*"' | head -n 1 | sed 's/.*"\([^"]*\)"$/\1/')"
if [ -z "$url" ]; then
  echo "No download found in the latest release of $REPO." >&2
  exit 1
fi

echo "Downloading $tag..."
curl -fL --progress-bar -o "$work/unfd.zip" "$url"
ditto -x -k "$work/unfd.zip" "$work/new"
if [ ! -x "$work/new/unfd.app/Contents/MacOS/unfd" ]; then
  echo "The download does not hold unfd.app. Nothing was changed." >&2
  exit 1
fi

# Quit the running copy, then swap. The old copy goes to the temporary folder and is removed with it.
killall unfd 2>/dev/null || true
if [ -e "$APP" ]; then
  mv "$APP" "$work/old.app"
fi
mv "$work/new/unfd.app" "$APP"
xattr -dr com.apple.quarantine "$APP" 2>/dev/null || true
sleep 1
open "$APP"

echo
echo "unfd $tag is installed in /Applications and running."
if [ -e "$HOME/Applications/unfd.app" ]; then
  echo "Note: there is a second copy at ~/Applications/unfd.app. Delete it so macOS does not open the wrong one."
fi
echo "One step is yours: the app is signed ad hoc, so macOS forgets its permission after every update."
echo "  System Settings > Privacy & Security > System & App Protection Override (Accessibility before macOS 27.3):"
echo "  remove unfd with the minus button, then add it again with the plus button."

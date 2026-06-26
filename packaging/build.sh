#!/usr/bin/env bash
# Build the daemon .app and sign it with a STABLE identity.
#
# Why a stable identity matters: macOS keys the Bluetooth (TCC) grant to the
# app's *designated requirement*. Ad-hoc signing (`codesign -s -`) derives that
# from the cdhash, which changes on every rebuild — so the grant would reset
# and the daemon would re-prompt (or, under launchd with no one to click,
# silently fail) after each build. Signing with a self-signed cert keeps the
# designated requirement constant, so "allow Bluetooth once" actually sticks.
#
# Prereqs:
#   * Run inside the venv where the project is `pip install -e .`'d.
#   * A self-signed code-signing cert in your login keychain (see README steps).
#
# Usage:
#   CODESIGN_IDENTITY="CC Buddy Self Signed" ./build.sh
set -euo pipefail
cd "$(dirname "$0")"

IDENTITY="${CODESIGN_IDENTITY:-CC Buddy Self Signed}"
APP="dist/CC Buddy Daemon.app"

echo ">> ensuring PyInstaller is available in this venv"
python -m pip install --quiet --upgrade pyinstaller

echo ">> building"
pyinstaller --noconfirm --clean cc-buddy-daemon.spec

echo ">> signing with identity: $IDENTITY"
# NOTE: deliberately NOT enabling the hardened runtime (`--options runtime`).
# Hardened runtime turns on Library Validation, which is fussy about a bundle
# full of dylibs signed by a self-signed (Team-ID-less) cert. We don't need it
# for a local tool, and TCC persistence depends on the cert, not on hardening.
codesign --force --deep --sign "$IDENTITY" \
         --identifier local.ccbuddy.daemon \
         "$APP"

echo ">> verifying"
codesign --verify --verbose=2 "$APP"

echo ">> designated requirement (this is what TCC remembers — keep it constant):"
codesign -d -r- "$APP" 2>&1 | sed -n 's/^designated => /    /p'

cat <<EOF

Built: $APP

Next:
  1. cp -R "$APP" ~/Applications/
  2. ./install-agent.sh        # writes + bootstraps the LaunchAgent
  3. First launch pops the macOS Bluetooth prompt — click Allow (once).
EOF

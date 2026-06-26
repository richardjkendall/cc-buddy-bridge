#!/usr/bin/env bash
# Install a per-user LaunchAgent that runs the *bundled* daemon at login.
#
# This replaces the agent that `cc-buddy-bridge install --service` would write
# (same Label), but points launchd at the signed .app binary instead of bare
# Homebrew Python — so the process that opens CoreBluetooth is the one carrying
# NSBluetoothAlwaysUsageDescription.
#
# Usage:
#   ./install-agent.sh ["/path/to/CC Buddy Daemon.app"]   # default: ~/Applications
set -euo pipefail

APP="${1:-$HOME/Applications/CC Buddy Daemon.app}"
BIN="$APP/Contents/MacOS/cc-buddy-daemon"
LABEL="com.github.cc-buddy-bridge.daemon"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
LOG="$HOME/Library/Logs/cc-buddy-bridge.log"

[ -x "$BIN" ] || { echo "no daemon binary at: $BIN" >&2; exit 1; }
mkdir -p "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"

cat > "$PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key>
  <array>
    <string>$BIN</string>
    <string>--device-name</string><string>Claude</string>
    <string>--log-level</string><string>INFO</string>
  </array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <!-- Interactive => runs in the Aqua/GUI session, where Bluetooth consent
       lives and where CoreBluetooth is reachable. -->
  <key>ProcessType</key><string>Interactive</string>
  <key>StandardOutPath</key><string>$LOG</string>
  <key>StandardErrorPath</key><string>$LOG</string>
  <key>EnvironmentVariables</key>
  <dict>
    <key>HOME</key><string>$HOME</string>
    <!-- launchd starts with an empty PATH; the daemon shells out occasionally. -->
    <key>PATH</key><string>/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin</string>
  </dict>
</dict>
</plist>
PLIST

# Modern launchd (bootstrap into the gui domain), with a load fallback for
# older macOS. kickstart forces an immediate (re)start.
launchctl bootout  "gui/$UID/$LABEL"      2>/dev/null || true
launchctl bootstrap "gui/$UID" "$PLIST"   2>/dev/null || launchctl load -w "$PLIST"
launchctl kickstart -k "gui/$UID/$LABEL"  2>/dev/null || true

echo "agent installed: $PLIST"
echo "log:             $LOG"
echo
echo "Tail the log to watch it connect / catch the consent prompt:"
echo "    tail -f \"$LOG\""

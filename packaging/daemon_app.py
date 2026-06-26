"""Frozen entry point for the bundled daemon.

This binary exists only to run `cc-buddy-bridge daemon` from inside a signed
.app bundle whose Info.plist carries NSBluetoothAlwaysUsageDescription. The
rest of the CLI (hooks, install, hud, status, ...) keeps running under your
normal Homebrew Python — none of it touches CoreBluetooth, so none of it needs
this bundle.

Any extra args you pass are forwarded straight through to the daemon
subparser, e.g. `--device-name`, `--device-address`, `--socket`, `--log-level`.
"""

import sys

from cc_buddy_bridge.cli import main

# Always run the `daemon` subcommand; forward any additional flags verbatim.
raise SystemExit(main(["daemon", *sys.argv[1:]]))

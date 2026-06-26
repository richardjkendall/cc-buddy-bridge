# cc-buddy-daemon.spec — build a daemon-only .app for cc-buddy-bridge.
#
# Run from this directory, inside the venv where you `pip install -e .`'d the
# project (so `cc_buddy_bridge` is importable and bleak/watchfiles are present):
#
#     pyinstaller --noconfirm --clean cc-buddy-daemon.spec
#
# Produces: dist/CC Buddy Daemon.app
#
# The whole point of this file is the BUNDLE(info_plist=...) block at the
# bottom: it writes NSBluetoothAlwaysUsageDescription into the app's Info.plist,
# which is the thing macOS demands before a process may touch CoreBluetooth.

from PyInstaller.utils.hooks import collect_all, collect_submodules

datas, binaries, hiddenimports = [], [], []

# bleak (incl. its dynamically-imported CoreBluetooth backend) and watchfiles
# (a compiled Rust extension). pyobjc framework modules that bleak loads at
# runtime are pulled in defensively — names that aren't installed are skipped.
for pkg in ("bleak", "watchfiles", "objc", "CoreBluetooth", "Foundation", "libdispatch"):
    try:
        d, b, h = collect_all(pkg)
        datas += d
        binaries += b
        hiddenimports += h
    except Exception:
        pass

hiddenimports += collect_submodules("bleak.backends.corebluetooth")

a = Analysis(
    ["daemon_app.py"],
    pathex=["../src"],          # belt-and-suspenders: find the package from source too
    binaries=binaries,
    datas=datas,
    hiddenimports=hiddenimports,
    hookspath=[],
    runtime_hooks=[],
    excludes=["tkinter"],       # not needed; keeps the bundle smaller
    noarchive=False,
)

pyz = PYZ(a.pure)

exe = EXE(
    pyz,
    a.scripts,
    [],
    exclude_binaries=True,
    name="cc-buddy-daemon",
    console=True,               # background daemon; stdio is captured by launchd's log file
    target_arch=None,           # build for the host arch (arm64 on Apple Silicon)
    codesign_identity=None,     # we sign explicitly in build.sh with a *stable* identity
    entitlements_file=None,
)

coll = COLLECT(
    exe,
    a.binaries,
    a.datas,
    name="cc-buddy-daemon",
)

app = BUNDLE(
    coll,
    name="CC Buddy Daemon.app",
    icon=None,
    bundle_identifier="local.ccbuddy.daemon",
    info_plist={
        # The key that stops the SIGABRT and turns the crash into a one-time
        # consent prompt:
        "NSBluetoothAlwaysUsageDescription":
            "cc-buddy-bridge talks to the claude-desktop-buddy stick over Bluetooth LE.",
        "CFBundleIdentifier": "local.ccbuddy.daemon",
        "CFBundleName": "CC Buddy Daemon",
        "CFBundleDisplayName": "CC Buddy Daemon",
        "CFBundleShortVersionString": "0.1.2",
        # Background agent: no Dock icon, but still allowed to surface the
        # system Bluetooth consent prompt.
        "LSUIElement": True,
        "LSMinimumSystemVersion": "12.0",
    },
)

"""Capture real screenshots and screen video from a connected Android device.

Nothing here retouches the app: `screencap` and `screenrecord` write exactly
what the phone renders. Composition happens later in make_screenshots.py.

Usage (from store/):
    python capture.py devices
    python capture.py install            # signed arm64 release APK
    python capture.py launch
    python capture.py shot home          # -> store/raw/home.png
    python capture.py tap 540 2200
    python capture.py swipe 540 1600 540 900
    python capture.py back
    python capture.py record 40 walkthrough   # -> store/raw/walkthrough.mp4
"""
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RAW = Path(__file__).parent / "raw"
PKG = "ir.nimazare.shirazyar"
APK = ROOT / "app" / "build" / "app" / "outputs" / "flutter-apk" / "app-arm64-v8a-release.apk"
APK_V7 = ROOT / "app" / "build" / "app" / "outputs" / "flutter-apk" / "app-armeabi-v7a-release.apk"


def adb_path():
    local = os.environ.get("LOCALAPPDATA", "")
    candidate = Path(local) / "Android" / "Sdk" / "platform-tools" / "adb.exe"
    return str(candidate) if candidate.exists() else "adb"


ADB = adb_path()


def run(args, **kw):
    return subprocess.run([ADB, *args], check=False, **kw)


def out(args):
    return subprocess.run([ADB, *args], check=False,
                          stdout=subprocess.PIPE).stdout


def require_device():
    lines = out(["devices"]).decode(errors="replace").splitlines()[1:]
    ready = [ln.split("\t")[0] for ln in lines if ln.strip().endswith("device")]
    if not ready:
        sys.exit(
            "No authorised device.\n"
            "  1. Enable Developer options -> USB debugging on the phone\n"
            "  2. Connect over USB and accept the RSA prompt\n"
            "  3. Re-run: python capture.py devices"
        )
    return ready[0]


def cmd_devices():
    print(out(["devices", "-l"]).decode(errors="replace").strip())


def cmd_install():
    require_device()
    apk = APK if APK.exists() else APK_V7
    if not apk.exists():
        sys.exit(f"No release APK at {APK}. Build one first.")
    abi = out(["shell", "getprop", "ro.product.cpu.abi"]).decode().strip()
    if "arm64" not in abi and apk is APK and APK_V7.exists():
        apk = APK_V7
    print(f"device abi={abi}  installing {apk.name} ({apk.stat().st_size // 1024 // 1024} MB)")
    run(["install", "-r", "-d", str(apk)])


def cmd_launch():
    require_device()
    run(["shell", "monkey", "-p", PKG, "-c", "android.intent.category.LAUNCHER", "1"],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    print(f"launched {PKG}")


def cmd_shot(name):
    require_device()
    RAW.mkdir(parents=True, exist_ok=True)
    data = out(["exec-out", "screencap", "-p"])
    if not data.startswith(b"\x89PNG"):
        sys.exit("screencap did not return a PNG")
    path = RAW / f"{name}.png"
    path.write_bytes(data)
    print(f"{path}  {len(data) // 1024} KB")


def cmd_tap(x, y):
    require_device()
    run(["shell", "input", "tap", str(x), str(y)])


def cmd_swipe(x1, y1, x2, y2, ms="400"):
    require_device()
    run(["shell", "input", "swipe", str(x1), str(y1), str(x2), str(y2), str(ms)])


def cmd_back():
    require_device()
    run(["shell", "input", "keyevent", "4"])


def cmd_record(seconds, name, size="720x1600"):
    """Record the screen.

    `size` is passed explicitly because this phone's encoder emits a single
    frame at 1080x2400 and at 864x1920; 720x1600 (same 2.222 aspect) records
    normally. If a device gives a 1-frame file, try another size here.
    """
    require_device()
    RAW.mkdir(parents=True, exist_ok=True)
    remote = "/sdcard/shirazyar_capture.mp4"
    print(f"recording {seconds}s at {size} -- drive the app on the phone now")
    run(["shell", "screenrecord", "--size", size, "--bit-rate", "12000000",
         "--time-limit", str(seconds), remote])
    local = RAW / f"{name}.mp4"
    run(["pull", remote, str(local)], stdout=subprocess.DEVNULL)
    run(["shell", "rm", remote])
    print(f"{local}  {local.stat().st_size // 1024} KB" if local.exists() else "pull failed")


COMMANDS = {
    "devices": cmd_devices, "install": cmd_install, "launch": cmd_launch,
    "shot": cmd_shot, "tap": cmd_tap, "swipe": cmd_swipe, "back": cmd_back,
    "record": cmd_record,
}

if __name__ == "__main__":
    if len(sys.argv) < 2 or sys.argv[1] not in COMMANDS:
        sys.exit(__doc__)
    COMMANDS[sys.argv[1]](*sys.argv[2:])

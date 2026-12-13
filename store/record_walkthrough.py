"""Record the promo walkthrough while driving the app from the same process.

screenrecord on this phone only produces a full-length file when the input
events run concurrently in-process; issuing them from a separate shell yielded
1-2 frame files. The driving thread below is what keeps the encoder fed.

    python record_walkthrough.py [seconds]
"""
import os
import subprocess
import sys
import threading
import time
from pathlib import Path

RAW = Path(__file__).parent / "raw"
ADB = os.path.expandvars(r"%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe")
REMOTE = "/sdcard/shirazyar_walk.mp4"
SIZE = "720x1600"

NAV = {"home": (970, 2268), "plan": (764, 2268), "discover": (542, 2268)}
MAP_TOGGLE = (206, 626)

# (delay before this step, action) -- roughly 5 s per section so the captions
# in make_video.py line up with what is on screen.
SCRIPT = [
    (3.0, ("swipe", 540, 1800, 540, 1400, 800)),   # t=3   home: scroll
    (2.0, ("tap", *NAV["discover"])),              # t=5   -> discover (map on)
    (6.0, ("swipe", 540, 2000, 540, 1300, 900)),   # t=11  browse list
    (2.5, ("swipe", 540, 2000, 540, 1400, 900)),   # t=13
    (3.0, ("tap", *NAV["plan"])),                  # t=16  -> plan
    (4.0, ("swipe", 540, 2000, 540, 1300, 900)),   # t=20  browse itinerary
    (3.0, ("swipe", 540, 2000, 540, 1400, 900)),   # t=23
]


def adb(*args, **kw):
    return subprocess.run([ADB, *args], capture_output=True, text=True, **kw)


def drive():
    for delay, action in SCRIPT:
        time.sleep(delay)
        adb("shell", "input", *[str(a) for a in action])


def main():
    seconds = int(sys.argv[1]) if len(sys.argv) > 1 else 30
    RAW.mkdir(parents=True, exist_ok=True)
    adb("shell", "rm", "-f", REMOTE)

    worker = threading.Thread(target=drive, daemon=True)
    worker.start()
    print(f"recording {seconds}s at {SIZE}")
    result = adb("shell", "screenrecord", "--size", SIZE, "--bit-rate",
                 "12000000", "--time-limit", str(seconds), REMOTE)
    if result.returncode:
        sys.exit(f"screenrecord failed: {result.stderr.strip()}")
    worker.join(timeout=2)

    remote_size = adb("shell", "stat", "-c", "%s", REMOTE).stdout.strip()
    print(f"on device: {remote_size} bytes")

    local = RAW / "walkthrough.mp4"
    adb("pull", REMOTE, str(local))
    adb("shell", "rm", "-f", REMOTE)

    frames = subprocess.run(
        ["ffprobe", "-v", "error", "-count_frames", "-select_streams", "v:0",
         "-show_entries", "stream=nb_read_frames", "-of",
         "default=noprint_wrappers=1:nokey=1", str(local)],
        capture_output=True, text=True).stdout.strip()
    print(f"{local}  {local.stat().st_size // 1024} KB  {frames} frames")
    if frames.isdigit() and int(frames) < 30:
        sys.exit("too few frames -- try another --size in SIZE")


if __name__ == "__main__":
    main()

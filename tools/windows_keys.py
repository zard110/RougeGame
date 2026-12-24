"""Drive one newly launched Windows export via messages addressed to its HWND only."""
import argparse
import ctypes as c
from ctypes import wintypes as w
from pathlib import Path
import os
import subprocess
import shutil
import time

user = c.WinDLL("user32", use_last_error=True)
enum_proc = c.WINFUNCTYPE(w.BOOL, w.HWND, w.LPARAM)
user.EnumWindows.argtypes = [enum_proc, w.LPARAM]
user.GetWindowThreadProcessId.argtypes = [w.HWND, c.POINTER(w.DWORD)]
user.IsWindowVisible.argtypes = [w.HWND]
user.GetWindowTextW.argtypes = [w.HWND, w.LPWSTR, c.c_int]
user.PostMessageW.argtypes = [w.HWND, w.UINT, w.WPARAM, w.LPARAM]
user.MapVirtualKeyW.argtypes = [w.UINT, w.UINT]
KEYS = {"ENTER":13, "ESC":27, "SPACE":32, "LEFT":37, "UP":38, "RIGHT":39, "DOWN":40}
KEYS.update({s:ord(s) for s in "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"})


def owner(hwnd):
    pid = w.DWORD()
    user.GetWindowThreadProcessId(hwnd, c.byref(pid))
    return pid.value


def find_window(proc):
    found = []

    @enum_proc
    def visit(hwnd, _):
        if owner(hwnd) == proc.pid and user.IsWindowVisible(hwnd):
            title = c.create_unicode_buffer(256)
            user.GetWindowTextW(hwnd, title, 256)
            if title.value.startswith("缚风行"):
                found.append(hwnd)
        return True

    until = time.monotonic()+20
    while proc.poll() is None and time.monotonic() < until:
        user.EnumWindows(visit, 0)
        if len(found) == 1:
            return found[0]
        time.sleep(.1)
    raise RuntimeError("No unique game window found")


def post(proc, hwnd, message, key=0, flags=0):
    if proc.poll() is not None or owner(hwnd) != proc.pid:
        raise RuntimeError("Game window closed or changed owner")
    if not user.PostMessageW(hwnd, message, key, flags):
        raise c.WinError(c.get_last_error())


def drive(exe, profile, steps, delay, index):
    log = str(profile / f"session-{index}.log")
    env = dict(os.environ, APPDATA=str(profile), LOCALAPPDATA=str(profile / "Local"))
    proc = subprocess.Popen([str(exe), "--resolution", "960x540", "--log-file", log],
                            cwd=exe.parent, env=env, creationflags=subprocess.CREATE_NO_WINDOW)
    try:
        hwnd = find_window(proc)
        print("pid", proc.pid, "hwnd", hwnd, "isolated APPDATA", profile, flush=True)
        time.sleep(delay)
        for step in steps.upper().split(","):
            token, _, sec = step.partition(":")
            if token == "WAIT":
                time.sleep(float(sec))
                continue
            chord = [KEYS[s] for s in token.split("+")]
            print("key", step, flush=True)
            for vk in chord:
                flags = (user.MapVirtualKeyW(vk, 0) << 16) | 1
                post(proc, hwnd, 0x100, vk, flags)
            time.sleep(float(sec or .07))
            for vk in reversed(chord):
                flags = (user.MapVirtualKeyW(vk, 0) << 16) | 0xC0000001
                post(proc, hwnd, 0x101, vk, flags)
            time.sleep(.16)
        post(proc, hwnd, 0x10)
        if proc.wait(timeout=15) != 0:
            raise RuntimeError(f"Game exited {proc.returncode}")
    finally:
        if proc.poll() is None:
            proc.terminate()
            proc.wait(timeout=5)
    text = Path(log).read_text(encoding="utf-8")
    print(text)
    if "ERROR:" in text or "SCRIPT ERROR" in text:
        raise RuntimeError("Errors in release log")
    saves = list((profile / "FufengXing").glob("journey.*"))
    print("isolated saves", [(f.name, f.stat().st_size) for f in saves])
    snapshot = profile / f"after-{index}"
    snapshot.mkdir()
    for f in saves:
        shutil.copy2(f, snapshot / f.name)
    return saves


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("exe", type=Path)
    parser.add_argument("--out", type=Path, default=Path("work") / f"win-{time.time_ns()}")
    parser.add_argument("--godot", type=Path, help="Godot 4.8 console editor for independent save checks")
    parser.add_argument("--delay", type=float, default=2)
    parser.add_argument("--steps", action="append", help="One comma separated session per argument")
    args = parser.parse_args()
    profile = args.out.resolve()
    profile.mkdir(exist_ok=False, parents=True)
    steps = args.steps or ["ENTER,ESC,DOWN,DOWN,ENTER,ESC,D+J:1,K,SPACE,L,ESC", "ENTER,J:0.4,ESC"]
    for index, session in enumerate(steps):
        saves = drive(args.exe.resolve(strict=True), profile, session, args.delay, index)
        if not args.steps and not saves:
            raise RuntimeError("No save written by the game")
    if args.godot:
        game = Path(__file__).resolve().parents[1] / "game"
        check = subprocess.run([args.godot, "--headless", "--path", game, "--script",
                                "res://tests/windows_saves.gd", "--", profile], stdout=subprocess.PIPE,
                               stderr=subprocess.STDOUT, encoding="utf-8", timeout=30)
        print(check.stdout)
        if check.returncode or "ERROR:" in check.stdout or "WIN_SAVES_OK" not in check.stdout:
            raise RuntimeError("Release save verification failed")
    print("WIN_KEYS_OK")


if __name__ == "__main__":
    main()

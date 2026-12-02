"""Run native Windows player-entry smoke in four resolution/type configurations.

Use an internal build (ReleaseClean deliberately excludes smoke scripts).
An optional completed run is copied as a whole slot; source files stay read-only.
Screenshots use the project shot_client bridge, never an in-engine substitute.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import statistics
import subprocess
import time
import ctypes
from ctypes import wintypes
import uuid
from pathlib import Path


SAVE_FILES = ("save.json", "save.json.bak", "ledger.json", "save.json.finale_retry.json")


class DesktopProcess:
    """Run on a private Win32 desktop without ever switching the user's desktop.

    Hiding only the first window is insufficient: native dialogs and scene reloads
    may show more windows. A desktop isolates every window in the process tree.
    """
    def __init__(self, argv: list[str]):
        self.api = ctypes.WinDLL("kernel32", use_last_error=True)
        self.user = ctypes.WinDLL("user32", use_last_error=True)
        self.user.CreateDesktopW.restype = wintypes.HANDLE
        self.user.CreateDesktopW.argtypes = [wintypes.LPCWSTR, ctypes.c_void_p, ctypes.c_void_p,
                                           wintypes.DWORD, wintypes.DWORD, ctypes.c_void_p]
        self.user.CloseDesktop.argtypes = [wintypes.HANDLE]
        self.user.GetForegroundWindow.restype = wintypes.HWND
        self.user.GetWindowThreadProcessId.argtypes = [wintypes.HWND, ctypes.POINTER(wintypes.DWORD)]
        self.api.CloseHandle.argtypes = [wintypes.HANDLE]
        self.api.GetExitCodeProcess.argtypes = [wintypes.HANDLE, ctypes.POINTER(wintypes.DWORD)]
        self.api.TerminateProcess.argtypes = [wintypes.HANDLE, wintypes.UINT]
        self.api.WaitForSingleObject.argtypes = [wintypes.HANDLE, wintypes.DWORD]
        class Startup(ctypes.Structure):
            _fields_ = [("cb", wintypes.DWORD), ("reserved", wintypes.LPWSTR),
                        ("desktop", wintypes.LPWSTR), ("title", wintypes.LPWSTR),
                        *[(n, wintypes.DWORD) for n in ("x", "y", "width", "height", "chars_x", "chars_y", "fill", "flags")],
                        ("show", wintypes.WORD), ("reserved_size", wintypes.WORD),
                        ("reserved_bytes", ctypes.c_void_p),
                        ("stdin", wintypes.HANDLE), ("stdout", wintypes.HANDLE), ("stderr", wintypes.HANDLE)]
        class Info(ctypes.Structure):
            _fields_ = [("process", wintypes.HANDLE), ("thread", wintypes.HANDLE),
                        ("pid", wintypes.DWORD), ("tid", wintypes.DWORD)]
        self.name = "CodexP06Issue15_" + uuid.uuid4().hex
        self.desktop = self.user.CreateDesktopW(self.name, None, None, 0, 0x1FF, None)
        if not self.desktop:
            raise ctypes.WinError(ctypes.get_last_error())
        startup = Startup()
        startup.cb = ctypes.sizeof(startup)
        startup.desktop = self.name
        info = Info()
        self.api.CreateProcessW.argtypes = [wintypes.LPCWSTR, wintypes.LPWSTR, ctypes.c_void_p,
            ctypes.c_void_p, wintypes.BOOL, wintypes.DWORD, ctypes.c_void_p, wintypes.LPCWSTR,
            ctypes.POINTER(Startup), ctypes.POINTER(Info)]
        command = ctypes.create_unicode_buffer(subprocess.list2cmdline(argv))
        if not self.api.CreateProcessW(None, command, None, None, False, subprocess.CREATE_NO_WINDOW,
                                     None, None, ctypes.byref(startup), ctypes.byref(info)):
            self.user.CloseDesktop(self.desktop)
            raise ctypes.WinError(ctypes.get_last_error())
        self.api.CloseHandle(info.thread)
        self.handle, self.pid, self.returncode = info.process, info.pid, None

    def poll(self):
        code = wintypes.DWORD()
        if not self.api.GetExitCodeProcess(self.handle, ctypes.byref(code)):
            raise ctypes.WinError(ctypes.get_last_error())
        self.returncode = None if code.value == 259 else code.value
        return self.returncode

    def terminate(self):
        self.api.TerminateProcess(self.handle, 1)

    def owns_interactive_foreground(self):
        owner = wintypes.DWORD()
        self.user.GetWindowThreadProcessId(self.user.GetForegroundWindow(), ctypes.byref(owner))
        return owner.value == self.pid

    def wait(self, timeout=10):
        if self.api.WaitForSingleObject(self.handle, int(timeout * 1000)) == 258:
            raise TimeoutError("Hidden-desktop process did not exit")
        return self.poll()

    def close(self):
        self.api.CloseHandle(self.handle)
        self.user.CloseDesktop(self.desktop)


def hashes(root: Path) -> dict[str, str]:
    return {p.relative_to(root / "runs").as_posix(): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in sorted(root.glob("runs/*/*")) if p.name in SAVE_FILES}


def preserved(before: dict[str, str], after: dict[str, str]) -> bool:
    old_slots = {path.split("/")[0] for path in before}
    return before == {path: digest for path, digest in after.items()
                      if path.split("/")[0] in old_slots}


def launch(exe: Path, data: Path, phase: str, size: str, large: bool,
           shots: Path | None, background: bool = False) -> dict:
    argv = [str(exe), "--resolution", size, "--position", "80,60", "--max-fps", "120",
            "--log-file", str(data / f"{phase}.engine.log"), "--", "--smoke=player-entry",
            f"--data={data}", f"--entry-phase={phase}"]
    if large:
        argv.append("--entry-large")
    if shots:
        argv.append("--entry-capture")
    if background:
        argv.append("--entry-background")
    captures = []
    with (data / f"{phase}.process.log").open("wb") as output:
        process = DesktopProcess(argv) if background else subprocess.Popen(
            argv, stdout=output, stderr=subprocess.STDOUT, creationflags=subprocess.CREATE_NO_WINDOW)
        desktop_name = process.name if background else "interactive"
        deadline = time.monotonic() + 180
        try:
            while process.poll() is None:
                if background and process.owns_interactive_foreground():
                    raise RuntimeError("Private desktop isolation failed: game owns the interactive foreground")
                request = data / "capture-request.json"
                if request.exists() and shots:
                    shot = json.loads(request.read_text(encoding="utf-8"))
                    assert shot["pid"] == process.pid
                    target = shots / f"{data.name}-{shot['mark']}.png"
                    call = ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File",
                            "D:/Personal_dev/_tools/shot_client.ps1", "-Mode", "capture",
                            "-ProcessName", exe.stem, "-Out", str(target), "-Client", "-Activate"]
                    response = subprocess.run(call, capture_output=True, text=True, timeout=30)
                    record = json.loads(response.stdout.strip())
                    if not record.get("ok") or not record.get("activated") or record.get("pid") != process.pid:
                        raise RuntimeError(record)
                    assert [record["width"], record["height"]] == list(map(int, size.split("x")))
                    assert target.is_file()
                    captures.append({"command": call, "result": record})
                    request.unlink()
                    (data / "capture-ack").touch()
                if time.monotonic() > deadline:
                    raise TimeoutError(f"{data} {phase}")
                time.sleep(0.1)
        finally:
            if process.poll() is None:
                process.terminate()
                process.wait(timeout=10)
            if background:
                process.close()
    report_path = data / f"player-entry-{phase}.json"
    raw = (data / f"{phase}.engine.log").read_text(encoding="utf-8", errors="replace")
    report = json.loads(report_path.read_text(encoding="utf-8")) if report_path.exists() else {}
    report["captures"] = captures
    report["process_exit"] = process.returncode
    report["command"] = argv
    report["desktop"] = desktop_name
    report["interactive_foreground_never_owned"] = bool(background)
    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    if process.returncode or not report.get("passed") or report.get("failure") or "SCRIPT ERROR" in raw:
        raise RuntimeError(f"{phase} failed: {report.get('failure')}\n{raw[-2200:]}")
    assert report["window_px"] == list(map(int, size.split("x")))
    for name, frames in report.get("frame_intervals_usec", {}).items():
        ordered = sorted(frames)
        print(f"{data.name} {phase}/{name}: n={len(frames)} median={statistics.median(frames)/1000:.3f}ms "
              f"p95={ordered[int(.95*(len(ordered)-1))]/1000:.3f}ms", flush=True)
    return report


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--exe", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--ending-run", type=Path)
    parser.add_argument("--shots", type=Path)
    parser.add_argument("--background", action="store_true", help="Offscreen native GPU window and viewport readbacks; no desktop focus")
    parser.add_argument("--single", action="store_true", help="Only 1600x900 regular type")
    args = parser.parse_args()
    if args.background and args.shots:
        parser.error("--background uses GPU readbacks; --shots requires a foreground desktop window")
    args.exe = args.exe.resolve(strict=True)
    args.output.mkdir(parents=True, exist_ok=True)
    runs = []
    configs = [("1600x900", False)] if args.single else [
        (size, large) for size in ("1600x900", "1920x1080") for large in (False, True)]
    for size, large in configs:
        data = args.output.resolve() / f"{size}-{'large' if large else 'regular'}"
        data.mkdir()  # Never reuse or erase a previous acceptance run.
        before = hashes(data)
        assert not before
        fresh = launch(args.exe, data, "fresh", size, large, args.shots, args.background)
        saved = hashes(data)
        assert fresh["hashes"] == saved, "Normal close changed the campaign after the report"
        resume = launch(args.exe, data, "resume", size, large, args.shots, args.background)
        assert preserved(saved, hashes(data)), "Cold resume or new cycle changed an existing slot"
        ending = None
        if args.ending_run:
            target = data / "runs" / "ending"
            shutil.copytree(args.ending_run, target)
            expected = hashes(data)
            source_before = {f: hashlib.sha256((args.ending_run/f).read_bytes()).hexdigest()
                             for f in SAVE_FILES if (args.ending_run/f).exists()}
            ending = launch(args.exe, data, "ending", size, large, args.shots, args.background)
            assert preserved(expected, hashes(data)), "Ending view or new cycle changed an existing slot"
            assert source_before == {f: hashlib.sha256((args.ending_run/f).read_bytes()).hexdigest()
                                     for f in source_before}
        runs.append({"size": size, "large": large, "fresh": fresh, "resume": resume, "ending": ending})
    summary = {"exe": str(args.exe), "exe_sha256": hashlib.sha256(args.exe.read_bytes()).hexdigest(),
               "ending_source": str(args.ending_run), "runs": runs, "passed": True}
    (args.output / "summary.json").write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"PASS: {args.output / 'summary.json'}", flush=True)


if __name__ == "__main__":
    main()

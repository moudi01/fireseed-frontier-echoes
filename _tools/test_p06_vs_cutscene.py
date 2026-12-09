"""Exercise the packaged cutscene player on private native Windows desktops."""
import argparse
import json
from pathlib import Path
import subprocess
import sys

TOOLS = Path(__file__).resolve().parent
SEEDS = TOOLS.parent / "原型/P06_首章/playtest_seeds"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--exe", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    rows = []

    def run(label, seed, size, large=False, receipt=False):
        directory = output / label
        cmd = [sys.executable, "-B", "-X", "utf8", str(TOOLS / "test_p06_p0_blockers.py"),
               "--exe", str(args.exe.resolve()), "--output", str(directory),
               "--mode", "vs-cutscene", "--seed", str(seed), "--size", size]
        if large:
            cmd.append("--large")
        cmd += ["--", "--mouse"]
        if receipt:
            cmd.append("--cutscene-receipt")
        subprocess.run(cmd, check=True)
        report = json.loads((directory / "result.json").read_bytes())
        assert report["window_px"] == list(map(int, size.split("x")))
        if receipt:
            assert report["side_controls"]["receipt"]["id"] == label
        else:
            checks = report["side_controls"]["cutscene"]
            assert checks["large"] == large and checks["audio_flash_count"] > 0
            assert report["preserved_initial_files"] and checks["read_only"]
        rows.append({"case": label, "report": f"{label}/result.json", "passed": True})
        return directory / "runs/probe"

    run("chapter-archive", SEEDS / "archive.json", "1600x900", receipt=True)
    unlocked = run("ado-report", SEEDS / "ado-report.json", "1600x900", receipt=True)
    for size in ("1280x800", "1600x900", "1920x1080"):
        for large in (False, True):
            run(f"{size}-{'large' if large else 'regular'}", unlocked, size, large)
    (output / "summary.json").write_text(json.dumps(rows, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()

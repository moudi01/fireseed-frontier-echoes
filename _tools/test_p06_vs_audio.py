"""Audio state machine, actual mixer and exported-pack regression.

Creates private data under --output; seeds and source campaign data stay read-only.
Uses headless WASAPI with engine Master attenuated after the capture bus.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / "原型/P06_首章"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def run(args, mode: str, data: Path, extra=()):
    report = args.output / f"{mode}.json"
    log = args.output / f"{mode}.log"
    command = [str(args.godot), "--headless", "--max-fps", "120", "--audio-driver", "WASAPI"]
    if args.pack:
        command += ["--main-pack", str(args.pack)]
    else:
        command += ["--path", str(PROJECT)]
    command += ["--script", str(PROJECT / "smoke_vs_audio.gd"), "--",
                f"--audio-mode={mode}", f"--audio-report={report}",
                f"--data={data}", f"--sidecar={args.sidecar}", *extra]
    with log.open("w", encoding="utf-8") as target:
        process = subprocess.run(command, stdout=target, stderr=subprocess.STDOUT, timeout=90)
    diagnostics = log.read_text(encoding="utf-8")
    result = json.loads(report.read_text(encoding="utf-8")) if report.exists() else {"failure": "No report"}
    if process.returncode or result.get("failure") or "ERROR:" in diagnostics or "WARNING:" in diagnostics:
        raise RuntimeError(f"{mode} failed ({process.returncode}): {result.get('failure')}\n{log}")
    print(f"PASS {mode}: {len(result['checks'])} checks", flush=True)
    return {"command": command, "report": str(report), "checks": len(result["checks"])}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, default=ROOT / ".toolchain/godot/editor/Godot_v4.7.2-stable_win64_console.exe")
    parser.add_argument("--sidecar", type=Path, required=True)
    parser.add_argument("--pack", type=Path)
    parser.add_argument("--seed", type=Path, default=PROJECT / "playtest_seeds/ado-warning.json")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--mode", choices=("all", "component", "settings", "live"), default="all")
    args = parser.parse_args()
    args.output = args.output.resolve()
    args.output.mkdir(parents=True, exist_ok=False)
    args.sidecar = args.sidecar.resolve()
    if args.pack:
        args.pack = args.pack.resolve()
    initial = digest(args.seed)
    results = []
    if args.mode in ("all", "component"):
        results.append(run(args, "component", args.output / "component-data"))
    if args.mode in ("all", "settings"):
        data = args.output / "settings-data"
        data.mkdir()
        results.append(run(args, "settings", data))
        results.append(run(args, "settings-cold", data))
    if args.mode in ("all", "live"):
        data = args.output / "live-data"
        slot = data / "runs/probe"
        slot.mkdir(parents=True)
        shutil.copy2(args.seed, slot / "save.json")
        results.append(run(args, "live", data, ["--case=probe"]))
    if initial != digest(args.seed):
        raise RuntimeError("Source seed changed")
    summary = {"runs": results, "source_seed_sha256": initial, "source_seed_unchanged": True,
               "pack_sha256": digest(args.pack) if args.pack else None}
    (args.output / "result.json").write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()

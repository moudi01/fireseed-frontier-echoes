"""Exercise playtest package selection and both export filters using isolated fixtures.

Run on Windows with two complete existing P06 build directories, older first.
"""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory

sys.path.insert(0, str(Path(__file__).resolve().parent))
from verify_p06_pck import read_directory


ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / "原型/P06_首章"


def launch(project, override=None):
    env = os.environ.copy()
    env.pop("P06_RELEASE", None)
    if override is not None:
        env["P06_RELEASE"] = override
    return subprocess.run(
        ["cmd.exe", "/d", "/c", "playtest.cmd", "--scene", "chapter", "--prepare-only"],
        cwd=project, env=env, capture_output=True, encoding="utf-8", errors="replace", timeout=60,
    )


def expect_selection(project, expected, override=None):
    result = launch(project, override)
    if result.returncode or json.loads(result.stdout)["Release"] != expected:
        raise AssertionError(f"Expected {expected}, override={override}: {result}")


def check_launcher(root, older, newer):
    project = root / PROJECT.relative_to(ROOT)
    project.mkdir(parents=True)
    for name in ("playtest.cmd", "playtest.py"):
        shutil.copy2(PROJECT / name, project / name)
    tools = root / "_tools"
    tools.mkdir()
    for filename in ("verify_p06_playtest.py", "package_godot_licenses.py"):
        shutil.copy2(ROOT / "_tools" / filename, tools / filename)
    shutil.copytree(ROOT / "发布维护/godot-4.7.2", root / "发布维护/godot-4.7.2")

    for package in (older, newer):
        shutil.copytree(package, project / "build" / package.name)
    expect_selection(project, newer.name)
    expect_selection(project, older.name, older.name)
    new_copy = project / "build" / newer.name
    # Keep the original directory name, release ID, real EXE and Python runtime.
    # Remove each piece independently as well as the combination from PR #24.
    service = "sidecar/protocol_service.py"
    release_id = "sidecar/release-id.txt"
    license_manifest = "licenses/p06-windows-license-manifest.json"
    cases = [
        (service,), (release_id,), (license_manifest,), ("sidecar/launch_runtime.py",),
        ("sidecar/bundle.json",), ("licenses/godot-4.7.2/LICENSE.txt",),
        (service, release_id, license_manifest),
    ]
    for missing in cases:
        for name in missing:
            (new_copy / name).rename(root / Path(name).name)
        expect_selection(project, older.name)
        rejected = launch(project, newer.name)
        if rejected.returncode != 1 or rejected.stdout.strip() or "P06_RELEASE" not in rejected.stderr:
            raise AssertionError(f"Override for {missing} did not fail clearly: {rejected}")
        for name in missing:
            (root / Path(name).name).rename(new_copy / name)
    expect_selection(project, newer.name)
    print(f"PASS playtest: {older.name}, {newer.name}; {len(cases)} incomplete layouts (override exit 1)")


def check_future_smoke_scripts(root):
    project = root / "export-fixture"
    project.mkdir()
    (project / "nested").mkdir()
    cfg = (PROJECT / "export_presets.cfg").read_text(encoding="utf-8")
    cfg = cfg.replace("../../.toolchain/", (ROOT / ".toolchain").as_posix() + "/")
    (project / "export_presets.cfg").write_text(cfg, encoding="utf-8")
    (project / "project.godot").write_text(
        'config_version=5\n[application]\nconfig/name="P06 filter test"\nrun/main_scene="res://main.tscn"\n',
        encoding="utf-8",
    )
    (project / "main.tscn").write_text('[gd_scene format=3]\n[node name="Main" type="Node"]\n', encoding="utf-8")
    probes = ["smoke_future_probe.gd", "nested/smoke_future_probe.gd"]
    for path in [*probes, "production.gd"]:
        (project / path).write_text("extends Node\n", encoding="utf-8")

    editor = ROOT / ".toolchain/godot/editor/Godot_v4.7.2-stable_win64_console.exe"
    def godot(log, *args):
        subprocess.run([editor, "--headless", "--path", project, "--log-file", root / log, *args],
                       check=True, stdout=subprocess.DEVNULL, timeout=120)

    godot("import.log", "--import")
    for preset in ("Windows Desktop", "Windows Desktop Release Clean"):
        pack = root / (preset + ".pck")
        godot(preset + ".log", "--export-pack", preset, pack)
        with pack.open("rb") as stream:
            paths = set(read_directory(stream, 0, pack.stat().st_size))
        if not {"production.gdc", "production.gd.remap"} <= paths:
            raise AssertionError(f"Missing production script in {preset}")
        probe_entries = {form for source in probes for form in (source + "c", source + ".remap")}
        expected = probe_entries if preset == "Windows Desktop" else set()
        actual = {path for path in paths if "smoke_future_probe" in path}
        if actual != expected:
            raise AssertionError(f"{preset}: expected {expected}, got {actual}")
    print("PASS export filters: root and nested smoke_*.gd payloads and remaps")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("older", type=Path)
    parser.add_argument("newer", type=Path)
    args = parser.parse_args()
    if args.older.name >= args.newer.name:
        parser.error("Pass distinct build directories in chronological order")
    with TemporaryDirectory(prefix="test-build-hygiene-", dir=PROJECT / "build") as temp:
        root = Path(temp)
        check_launcher(root, args.older.resolve(), args.newer.resolve())
        check_future_smoke_scripts(root)


if __name__ == "__main__":
    main()

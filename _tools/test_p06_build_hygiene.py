"""Exercise playtest package selection and both export filters using isolated fixtures.

Run on Windows with two complete existing P06 build directories, older first.
"""
import argparse
from hashlib import file_digest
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
NEW_CHAPTER = ("--scene", "chapter", "--prepare-only")
BACKUP_FIXTURE = """
import json
from pathlib import Path
import sys

package, seed, primary = map(Path, sys.argv[1:])
sys.path.insert(0, str(package / 'vendor/原型/火种计划_远征灰盒'))
from save_storage import FORMAT, _backup_state_digest, backup_path, encode

state = json.loads(seed.read_bytes())
backup_path(primary).write_bytes(encode({
    'format': FORMAT, 'source_path': str(primary.resolve()),
    'sha256': _backup_state_digest(state), 'state': state,
}))
"""
RECORD_CHANGE = """
import json
from pathlib import Path
import sys
from unittest.mock import patch

tools, mode, source, expected, replacement = sys.argv[1:]
sys.path.insert(0, tools)
import verify_p06_playtest as verifier

select_package = verifier.select_package

def select_then_change(playtest, original):
    package = select_package(playtest, original)
    assert package.name == expected, package
    assert original == Path(source), original
    (original / 'playtest.json').write_text(
        json.dumps({'Release': replacement, 'Scene': 'town'}), encoding='utf-8',
    )
    return package

with patch.object(verifier, 'select_package', select_then_change):
    raise SystemExit(verifier.launch([mode, source, '--prepare-only']))
"""


def launch(project, override=None, *, arguments=NEW_CHAPTER):
    env = os.environ.copy()
    env.pop("P06_RELEASE", None)
    if override is not None:
        env["P06_RELEASE"] = override
    return subprocess.run(
        ["cmd.exe", "/d", "/v:off", "/c", "playtest.cmd", *arguments],
        cwd=project, env=env, capture_output=True, encoding="utf-8", errors="replace", timeout=60,
    )


def expect_selection(project, expected, override=None, *, arguments=NEW_CHAPTER):
    result = launch(project, override, arguments=arguments)
    if result.returncode:
        raise AssertionError(f"Expected {expected}, override={override}: {result}")
    setup = json.loads(result.stdout)
    if setup["Release"] != expected:
        raise AssertionError(f"Expected {expected}, override={override}: {setup}")
    return setup


def snapshot(directory):
    if not directory.is_dir():
        return None
    files = {}
    for path in [directory, *directory.rglob("*")]:
        signature = None
        if path.is_file():
            with path.open("rb") as stream:
                signature = file_digest(stream, "sha256").hexdigest()
        files[path.relative_to(directory)] = (path.stat().st_mtime_ns, signature)
    return files


def read_only_launch(project, source, *arguments, override=None):
    slots = project.parents[1] / "local/p06_playtest"
    before = (snapshot(source), snapshot(slots))
    result = launch(project, override, arguments=arguments)
    if before != (snapshot(source), snapshot(slots)):
        raise AssertionError(f"Read-only operation changed source or playtest slots: {arguments}, {result}")
    return result


def expect_rejection(project, source, *arguments, override=None, diagnostic=None):
    result = read_only_launch(project, source, *arguments, override=override)
    if (not result.returncode or result.stdout.strip() or not result.stderr.strip()
            or (diagnostic is not None and diagnostic not in result.stderr)):
        raise AssertionError(f"Expected read-only rejection for {arguments}, override={override}: {result}")


def expect_inspection(project, source, *arguments, backup, status, override=None):
    result = read_only_launch(project, source, *arguments, override=override)
    if result.returncode:
        raise AssertionError(f"Read-only inspection failed: {result}")
    observed = json.loads(result.stdout)
    if (Path(observed["DataDirectory"]) != source or observed["ObservedSave"]["Status"] != status
            or observed["BackupPresent"] != backup):
        raise AssertionError(f"Inspection did not report the intended source: {observed}")


def make_session(directory, package=None, *, seed, backup=False):
    primary = directory / "runs/review/save.json"
    primary.parent.mkdir(parents=True)
    if package is not None:
        (directory / "playtest.json").write_text(
            json.dumps({"Release": package.name, "Scene": "town"}), encoding="utf-8-sig",
        )
    if backup:
        primary.write_bytes(b"{damaged primary")
        sidecar = package / "sidecar"
        subprocess.run([sidecar / "runtime/python.exe", "-X", "utf8", "-B", "-I", "-c", BACKUP_FIXTURE,
                        sidecar, seed, primary], check=True, timeout=30)
    else:
        shutil.copyfile(seed, primary)
    return primary


def expect_recovery(project, primary, seed, expected, override=None, *, arguments):
    source = primary.parents[2]
    backup = primary.with_name(primary.name + ".bak")
    generations = (primary.read_bytes(), backup.read_bytes())
    recovered = expect_selection(project, expected, override, arguments=arguments)
    data, restored = Path(recovered["DataDirectory"]), Path(recovered["Save"])
    state = json.loads(seed.read_bytes())
    receipt = recovered["Recovery"]
    if (Path(receipt["SourceSession"]) != source or receipt["Sequence"] != state["sequence"]
            or receipt["Day"] != state["day"] or receipt["Phase"] != state["phase"]
            or restored != data / "runs/review/save.json"
            or data.parent != project.parents[1] / "local/p06_playtest" or data == source):
        raise AssertionError(f"Recovery did not prepare a new session: {recovered}")
    saved = json.loads(restored.read_bytes())
    metadata = json.loads((data / "playtest.json").read_bytes())
    if (metadata != {"Release": expected, "Scene": "town", "Recovery": receipt}
            or any(saved[key] != state[key] for key in ("id", "sequence", "day", "phase"))
            or generations != (primary.read_bytes(), backup.read_bytes())):
        raise AssertionError("Recovery did not preserve the source and restore the validated backup")


def check_record_change(root, source, older, newer):
    # Change only the fixture record, after the actual selector has verified a full package.
    record = source / "playtest.json"
    slots = root / "local/p06_playtest"
    env = os.environ.copy()
    env.pop("P06_RELEASE", None)
    ignored = {Path("playtest.json"), Path(".")}
    for has_record, selected, replacement in ((True, older, newer), (False, newer, older)):
        for mode in ("--resume", "--recover"):
            if has_record:
                record.write_text(json.dumps({"Release": selected.name, "Scene": "town"}), encoding="utf-8")
            else:
                record.unlink(missing_ok=True)
            before = {path: stamp for path, stamp in snapshot(source).items() if path not in ignored}
            before_slots = snapshot(slots)
            result = subprocess.run(
                [sys.executable, "-X", "utf8", "-B", "-I", "-c", RECORD_CHANGE, root / "_tools",
                 mode, source, selected.name, replacement.name],
                env=env, capture_output=True, encoding="utf-8", timeout=60,
            )
            if (result.returncode != 2 or result.stdout.strip()
                    or f"候选包编号无效 {replacement.name}" not in result.stderr):
                raise AssertionError(f"{mode} accepted a different verified build after selection: {result}")
            if json.loads(record.read_bytes()) != {"Release": replacement.name, "Scene": "town"}:
                raise AssertionError(f"{mode} did not preserve the competing metadata write")
            after = {path: stamp for path, stamp in snapshot(source).items() if path not in ignored}
            if before != after or before_slots != snapshot(slots):
                raise AssertionError(f"{mode} wrote source files or created a new slot after the record changed")
    print("PASS saved-session record changes: resume and recovery refuse replaced and newly created records")


def check_session_selection(root, project, older, newer):
    sessions = root / "sources with space !"
    seed = PROJECT / "playtest_seeds/town.json"
    recorded = sessions / "recorded town !"
    legacy = sessions / "town-20261202-013000-abc01234"
    primary = make_session(recorded, older, seed=seed, backup=True)
    make_session(legacy, seed=seed)

    for arguments in (("--resume", str(recorded), "--prepare-only"),
                      ("--prepare-only", f"--resume={recorded}")):
        before = snapshot(recorded)
        prepared = expect_selection(project, older.name, newer.name, arguments=arguments)
        if Path(prepared["DataDirectory"]) != recorded or prepared["Scene"] != "town":
            raise AssertionError(f"Resume did not select the recorded session: {prepared}")
        if before != snapshot(recorded):
            raise AssertionError("Preparing a resume changed the recorded session")

    for override, expected in ((None, newer.name), (older.name, older.name)):
        prepared = expect_selection(project, expected, override,
                                    arguments=("--prepare-only", f"--resume={legacy}"))
        if prepared["Scene"] != "town" or Path(prepared["DataDirectory"]) != legacy:
            raise AssertionError(f"Resume did not use the legacy session: {prepared}")

    expect_recovery(project, primary, seed, older.name, newer.name,
                    arguments=(f"--recover={recorded}", "--prepare-only"))
    legacy_recovery = sessions / "town-20261202-013100-abcdef01"
    legacy_primary = make_session(legacy_recovery, older, seed=seed, backup=True)
    (legacy_recovery / "playtest.json").unlink()
    expect_recovery(project, legacy_primary, seed, newer.name,
                    arguments=("--prepare-only", "--recover", str(legacy_recovery)))
    check_record_change(root, legacy_recovery, older, newer)

    protocol = older / "sidecar/protocol_service.py"
    removed = root / "recorded-protocol-service.py"
    protocol.rename(removed)
    try:
        for mode in ("--resume", "--recover"):
            for arguments in (("--prepare-only", f"{mode}={recorded}"), (mode, str(recorded))):
                for override in (None, newer.name):
                    expect_rejection(project, recorded, *arguments, override=override, diagnostic=protocol.name)
        expect_inspection(project, recorded, f"--inspect={recorded}", backup=True, status="invalid",
                          override=older.name)
    finally:
        removed.rename(protocol)

    record = recorded / "playtest.json"
    bad_records = (b"{malformed JSON", b"[]", b'{"Scene":"town"}',
                   b'{"Scene":0,"Release":"' + older.name.encode("ascii") + b'"}',
                   b'{"Scene":"town","Release":"../' + older.name.encode("ascii") + b'"}')
    for invalid in bad_records:
        record.write_bytes(invalid)
        expect_rejection(project, recorded, "--resume", str(recorded), "--prepare-only", override=newer.name)
        expect_rejection(project, recorded, "--prepare-only", f"--recover={recorded}", override=newer.name)
    expect_inspection(project, recorded, "--inspect", str(recorded), backup=True, status="invalid")
    print("PASS saved-session selection: recorded package priority, legacy fallback, damaged metadata, "
          "read-only inspection, and verified recovery")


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
    for override, expected in ((None, newer.name), (older.name, older.name)):
        setup = expect_selection(project, expected, override)
        metadata = json.loads((Path(setup["DataDirectory"]) / "playtest.json").read_bytes())
        if metadata != {"Release": expected, "Scene": "chapter"}:
            raise AssertionError(f"New launch recorded an unexpected package: {metadata}")
    new_copy = project / "build" / newer.name
    check_session_selection(root, project, project / "build" / older.name, new_copy)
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

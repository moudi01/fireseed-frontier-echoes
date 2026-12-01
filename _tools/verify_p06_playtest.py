"""Check a staged P06 package before playtest.cmd selects it."""
import argparse
import json
import os
from pathlib import Path, PureWindowsPath
import re
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from package_godot_licenses import PackageError, check_package, required_file, sha256


# These entry points must exist even if a damaged bundle.json omits them.
RUNTIME_FILES = {
    "runtime/python.exe", "launch_runtime.py", "protocol_service.py", "stage_runtime.py",
    "transaction_store.py", "slice_view.py", "deployment.py", "input_manifest.json",
    "release-id.txt",
}


def check_playtest_build(package: Path) -> None:
    label = required_file(package, "sidecar/release-id.txt")
    if label.read_text(encoding="ascii").strip() != package.name:
        raise PackageError(f"release-id.txt does not match {package.name}")
    inventory = json.loads(required_file(package, "sidecar/bundle.json").read_bytes())
    members = inventory.get("files") if isinstance(inventory, dict) else None
    if not isinstance(members, dict) or not members:
        raise PackageError("Invalid sidecar/bundle.json file list")
    missing = RUNTIME_FILES.difference(members)
    if missing:
        raise PackageError("Missing sidecar/bundle.json entries: " + ", ".join(sorted(missing)))
    for name, expected in members.items():
        if (PureWindowsPath(name).anchor or ":" in name or "\\" in name
                or set(name.split("/")) & {"", ".", ".."}):
            raise PackageError(f"Invalid sidecar/bundle.json path: {name}")
        if sha256(required_file(package, f"sidecar/{name}")) != expected:
            raise PackageError(f"Sidecar checksum mismatch: {name}")
    check_package(package)


def validated_release(builds: Path, release_id: str, pattern) -> Path:
    if not release_id.isascii() or not pattern.fullmatch(release_id):
        raise PackageError(f"Invalid P06 release ID: {release_id!r}")
    package = builds / release_id
    check_playtest_build(package)
    return package


def session_release(session_dir: Path, playtest) -> str | None:
    directory, _ = playtest.session_case(session_dir)
    try:
        raw = (directory / "playtest.json").read_bytes()
    except FileNotFoundError:
        return None  # Legacy slots use the requested or latest complete package.
    record = json.loads(raw.decode("utf-8-sig"))
    if not isinstance(record, dict) or not all(isinstance(record.get(key), str) for key in ("Release", "Scene")):
        raise PackageError(f"Invalid playtest.json: {directory}")
    return record["Release"]


def select_package(playtest, original: Path | None) -> Path:
    builds = playtest.ROOT / "build"
    recorded = session_release(original, playtest) if original is not None else None
    requested = recorded if recorded is not None else os.environ.get("P06_RELEASE") or None
    if requested is not None:
        source = "playtest.json Release" if recorded is not None else "P06_RELEASE"
        try:
            return validated_release(builds, requested, playtest.RELEASE)
        except (OSError, ValueError) as error:
            raise PackageError(f"{source} {requested!r}: {error}") from error
    for package in sorted(builds.glob("windows-*"), reverse=True, key=lambda path: path.name):
        if package.is_dir() and package.name.isascii() and playtest.RELEASE.fullmatch(package.name):
            try:
                check_playtest_build(package)
                return package
            except (OSError, ValueError) as error:
                print(f"{package.name}: {error}", file=sys.stderr)
    raise PackageError("Run build_windows.ps1 to build a complete P06 package first.")


def launch(argv: list[str]) -> int:
    project = Path(__file__).resolve().parents[1] / "原型/P06_首章"
    sys.path.insert(0, str(project))
    import playtest

    # Only determine which package needs verification. The playtest CLI owns argument
    # validation, help, inspection, save preparation and process exit reporting.
    parser = argparse.ArgumentParser(add_help=False)
    parser.add_argument("-h", "--help", action="store_true")
    parser.add_argument("--inspect", type=Path)
    parser.add_argument("--resume", type=Path)
    parser.add_argument("--recover", type=Path)
    options, _ = parser.parse_known_args(argv)
    if options.help or options.inspect is not None:
        release = "inspection"  # The original CLI requires a positional argument in read-only modes.
    else:
        release = select_package(playtest, options.resume or options.recover).name
        # session() re-reads legacy metadata and applies RELEASE.fullmatch before any
        # recovery, save preparation or game start. Bind that existing gate in this
        # launcher process to the exact package just checked, including for old slots
        # where playtest.json could appear between selection and preparation.
        playtest.RELEASE = re.compile(re.escape(release))
    sys.argv = [playtest.__file__, release, *argv]
    return playtest.main()


if __name__ == "__main__":
    try:
        if sys.argv[1:2] == ["--launch"]:
            sys.exit(launch(sys.argv[2:]))
        package = Path(sys.argv[1])
        check_playtest_build(package)
    except (OSError, ValueError) as error:
        sys.exit(f"P06 playtest: {error}")

"""Check a staged P06 package before playtest.cmd selects it."""
import json
from pathlib import Path, PureWindowsPath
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


if __name__ == "__main__":
    package = Path(sys.argv[1])
    try:
        check_playtest_build(package)
    except (OSError, ValueError) as error:
        sys.exit(f"{package.name}: {error}")

"""Exercise PCK checks of asset checksums and Windows release contents."""
from __future__ import annotations

import argparse
import hashlib
import io
from pathlib import Path
import shutil
import struct
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest

TOOLS = Path(__file__).resolve().parent
ROOT = TOOLS.parent
# The embeddable Python used to build P06 omits the script directory from sys.path.
sys.path.insert(0, str(TOOLS))
from package_godot_licenses import PackageError, embedded_pck, notice_payload
from verify_p06_pck import HASH_BLOCK_BYTES, excluded_resource, read_directory, verify_asset_sources, verify_resource_hashes


class BoundedStream(io.BytesIO):
    def read(self, size: int = -1) -> bytes:
        if not 0 <= size <= HASH_BLOCK_BYTES:
            raise AssertionError(f"Unexpected PCK read size: {size}")
        return super().read(size)


def build_pack(resources: dict[str, bytes], wrong_digest: str | None = None) -> BoundedStream:
    file_base = 112
    pck = bytearray(file_base)
    directory = bytearray(struct.pack("<I", len(resources)))
    for path, data in resources.items():
        encoded = path.encode("utf-8")
        encoded += bytes(-len(encoded) % 4)
        checksum = bytes(16) if path == wrong_digest else hashlib.md5(data, usedforsecurity=False).digest()
        directory += struct.pack("<I", len(encoded)) + encoded
        directory += struct.pack("<QQ16sI", len(pck) - file_base, len(data), checksum, 0)
        pck += data
        pck += bytes(-len(pck) % 16)
    struct.pack_into("<4s5I2Q", pck, 0, b"GDPC", 4, 4, 7, 2, 2, file_base, len(pck))
    return BoundedStream(pck + directory)


class PckVerificationTests(unittest.TestCase):
    release_exe: Path | None = None

    def test_hashes_include_padded_and_empty_entries(self) -> None:
        stream = build_pack({"assets/large.bin": b"A" * (HASH_BLOCK_BYTES + 5), "assets/empty.bin": b""})
        entries = read_directory(stream, 0, len(stream.getbuffer()))
        verify_resource_hashes(stream, entries)

    def test_hash_failure_reports_non_required_resource_after_first_block(self) -> None:
        path = "assets/optional.bin"
        stream = build_pack({path: b"A" * (HASH_BLOCK_BYTES + 5)})
        entries = read_directory(stream, 0, len(stream.getbuffer()))
        stream.seek(entries[path].offset + HASH_BLOCK_BYTES)
        stream.write(b"B")
        with self.assertRaisesRegex(PackageError, r"MD5.*assets/optional\.bin"):
            verify_resource_hashes(stream, entries)

    def test_invalid_empty_resource_hash_is_rejected(self) -> None:
        stream = build_pack({"assets/empty.bin": b""}, wrong_digest="assets/empty.bin")
        entries = read_directory(stream, 0, len(stream.getbuffer()))
        with self.assertRaisesRegex(PackageError, r"MD5.*assets/empty\.bin"):
            verify_resource_hashes(stream, entries)

    def test_truncated_resource_reports_its_path(self) -> None:
        path = "assets/truncated.bin"
        stream = build_pack({path: b"content"})
        entries = read_directory(stream, 0, len(stream.getbuffer()))
        stream.truncate(entries[path].offset + 2)
        with self.assertRaisesRegex(PackageError, r"assets/truncated\.bin"):
            verify_resource_hashes(stream, entries)

    def test_release_excludes_smoke_helpers(self) -> None:
        for suffix in (".gd", ".gdc", ".gde", ".gd.remap", ".gd.import", ".gd.uid"):
            path = f"tests/Smoke_Fixture{suffix}"
            with self.subTest(path=path):
                self.assertTrue(excluded_resource(path, release_clean=True))
                self.assertFalse(excluded_resource(path, release_clean=False))
        self.assertFalse(excluded_resource("assets/smoke_cloud.png.import", release_clean=True))

    def test_real_release_requires_matching_source_register(self) -> None:
        if self.release_exe is None:
            self.skipTest("Pass --release-exe to exercise a real Windows export")
        metadata, _ = notice_payload()
        pck = embedded_pck(self.release_exe, metadata["p06_windows_template"])
        project = ROOT / "原型/P06_首章"
        notice = self.release_exe.parent / "licenses/p06-asset-sources.txt"
        with self.release_exe.open("rb") as stream:
            entries = read_directory(stream, pck["offset"], pck["bytes"])
            added = {**entries, "unlisted.ttf": entries["project.binary"]}
            with self.assertRaisesRegex(PackageError, "未登记.*unlisted.ttf"):
                verify_asset_sources(stream, added, project, notice)
            missing = dict(entries)
            del missing["assets/menu/frontier_keep_watch_detail.webp.import"]
            with self.assertRaisesRegex(PackageError, "未入包.*frontier_keep_watch_detail"):
                verify_asset_sources(stream, missing, project, notice)
            with TemporaryDirectory() as folder:
                damaged = Path(folder) / notice.name
                damaged.write_bytes(b"partial notice")
                with self.assertRaisesRegex(PackageError, "来源表"):
                    verify_asset_sources(stream, entries, project, damaged)

    def test_real_release_rejects_corrupt_script_and_asset(self) -> None:
        if self.release_exe is None:
            self.skipTest("Pass --release-exe to exercise a real Windows export")

        command = [sys.executable, "-X", "utf8", "-B", str(TOOLS / "verify_p06_pck.py")]
        clean = subprocess.run(
            [*command, str(self.release_exe), "--release-clean"], capture_output=True, encoding="utf-8",
        )
        self.assertEqual(clean.returncode, 0, clean.stderr)
        metadata, _ = notice_payload()
        pck = embedded_pck(self.release_exe, metadata["p06_windows_template"])
        with self.release_exe.open("rb") as stream:
            entries = read_directory(stream, pck["offset"], pck["bytes"])
        texture = next(path for path in entries if path.startswith(".godot/imported/") and path.endswith(".ctex"))

        build = ROOT / "原型/P06_首章/build"
        build.mkdir(exist_ok=True)
        for path in ("main.gdc", texture):
            with self.subTest(path=path), TemporaryDirectory(prefix="pck-regression-", dir=build) as folder:
                entry = entries[path]
                self.assertGreaterEqual(entry.size, 4)
                damaged = Path(folder) / "P06.exe"
                shutil.copyfile(self.release_exe, damaged)
                with damaged.open("r+b") as stream:
                    stream.seek(entry.offset)
                    self.assertNotEqual(stream.read(4), bytes(4))
                    stream.seek(entry.offset)
                    stream.write(bytes(4))
                rejected = subprocess.run(
                    [*command, str(damaged), "--release-clean"], capture_output=True, encoding="utf-8",
                )
                self.assertEqual(rejected.returncode, 2, rejected.stdout + rejected.stderr)
                self.assertIn(f"PCK 资源 MD5 不符：{path}", rejected.stderr)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--release-exe", type=Path, help="Path to a release-clean P06.exe")
    args, unittest_args = parser.parse_known_args()
    PckVerificationTests.release_exe = args.release_exe
    unittest.main(argv=[sys.argv[0], *unittest_args])

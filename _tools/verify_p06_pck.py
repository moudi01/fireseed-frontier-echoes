"""Verify the embedded resources of a P06 Windows export."""
from __future__ import annotations

import argparse
import configparser
from dataclasses import dataclass
import hashlib
import json
from pathlib import Path
import re
import struct
import sys
from typing import BinaryIO

# The project's embeddable Python does not put the script directory on sys.path.
sys.path.insert(0, str(Path(__file__).resolve().parent))
from package_godot_licenses import PackageError, embedded_pck, notice_payload


PCK_V4_HEADER_BYTES = 104
PACK_REL_FILEBASE = 1 << 1
HASH_BLOCK_BYTES = 1 << 20
UINT32 = struct.Struct("<I")
DIRECTORY_HEADER = struct.Struct("<IQQ")
DIRECTORY_ENTRY = struct.Struct("<QQ16sI")
INTERNAL_SCRIPTS = ("smoke.gd", "measure.gd", "ado_checks.gd", "shield_checks.gd", "spear_checks.gd")
SCRIPT_FORM = r"\.gd(?:c|e|\.import|\.remap|\.uid)?"
EDITOR_ONLY_SCRIPT = re.compile(
    r"(?:fortress_(?:flank|trench|watch)_ground|.+_preview)" + SCRIPT_FORM,
)
INTERNAL_ONLY_SCRIPT = re.compile(r"(?:smoke(?:_.*)?|measure|.+_checks)" + SCRIPT_FORM)


@dataclass(frozen=True)
class PckEntry:
    offset: int
    size: int
    md5: bytes


def read_exact(stream: BinaryIO, size: int) -> bytes:
    data = stream.read(size)
    if len(data) != size:
        raise PackageError("PCK 数据被截断")
    return data


def read_directory(stream: BinaryIO, offset: int, pack_size: int) -> dict[str, PckEntry]:
    # The v4 file base and directory offsets are relative to the PCK header.
    stream.seek(offset + 20)
    flags, file_base, directory_offset = DIRECTORY_HEADER.unpack(read_exact(stream, DIRECTORY_HEADER.size))
    if flags != PACK_REL_FILEBASE:
        raise PackageError("需要 Godot 导出的未加密完整 PCK")
    if not PCK_V4_HEADER_BYTES <= file_base <= directory_offset <= pack_size - UINT32.size:
        raise PackageError("PCK 目录或数据区边界无效")

    end = offset + pack_size
    stream.seek(offset + directory_offset)
    count, = UINT32.unpack(read_exact(stream, UINT32.size))
    min_entry_size = UINT32.size + 4 + DIRECTORY_ENTRY.size
    if not 0 < count <= (end - stream.tell()) // min_entry_size:
        raise PackageError("PCK 目录条目数无效")

    entries = {}
    for _ in range(count):
        if stream.tell() + min_entry_size > end:
            raise PackageError("PCK 目录被截断")
        path_size, = UINT32.unpack(read_exact(stream, UINT32.size))
        if (not 4 <= path_size <= 65536 or path_size % 4
                or stream.tell() + path_size + DIRECTORY_ENTRY.size > end):
            raise PackageError("PCK 目录路径长度无效")
        path = read_exact(stream, path_size).rstrip(b"\0").decode("utf-8").removeprefix("res://")
        if set(path.split("/")) & {"", ".", ".."} or any(char in path for char in "\\:\0\r\n"):
            raise PackageError(f"PCK 资源路径无效：{path!r}")
        if path in entries:
            raise PackageError(f"PCK 资源重复：{path}")
        relative, size, md5, entry_flags = DIRECTORY_ENTRY.unpack(read_exact(stream, DIRECTORY_ENTRY.size))
        if entry_flags or file_base + relative + size > directory_offset:
            raise PackageError(f"PCK 资源边界或类型无效：{path}")
        entries[path] = PckEntry(offset + file_base + relative, size, md5)

    padding = end - stream.tell()
    if padding > 7 or any(read_exact(stream, padding)):
        raise PackageError("PCK 目录末尾存在未声明数据")
    return entries


def verify_resource_hashes(stream: BinaryIO, entries: dict[str, PckEntry]) -> None:
    # Godot stores a checksum for the unpadded payload of every entry, including empty files.
    for path, entry in sorted(entries.items(), key=lambda item: item[1].offset):
        stream.seek(entry.offset)
        remaining = entry.size
        digest = hashlib.md5(usedforsecurity=False)
        while remaining:
            block = stream.read(min(HASH_BLOCK_BYTES, remaining))
            if not block:
                raise PackageError(f"PCK 资源数据被截断：{path}")
            digest.update(block)
            remaining -= len(block)
        if digest.digest() != entry.md5:
            raise PackageError(f"PCK 资源 MD5 不符：{path}")


def require_resource(stream: BinaryIO, entries: dict[str, PckEntry], path: str) -> None:
    entry = entries.get(path)
    if entry is not None and entry.size > 0:
        return
    remap = path + ".remap"
    entry = entries.get(remap)
    if entry is None or not 0 < entry.size <= 65536:
        raise PackageError(f"PCK 缺少资源：{path}")
    stream.seek(entry.offset)
    config = configparser.ConfigParser(interpolation=None)
    try:
        config.read_string(read_exact(stream, entry.size).decode("utf-8"))
        target = json.loads(config.get("remap", "path"))
    except (configparser.Error, json.JSONDecodeError) as error:
        raise PackageError(f"PCK 资源映射无效：{remap}") from error
    target_entry = None
    if isinstance(target, str) and target.startswith("res://"):
        target_entry = entries.get(target.removeprefix("res://"))
    if target_entry is None or target_entry.size == 0:
        raise PackageError(f"PCK 资源映射目标缺失：{remap} → {target!r}")
    if path.endswith(".gd") and target not in (f"res://{path}c", f"res://{path}e"):
        raise PackageError(f"PCK 脚本映射指向意外资源：{remap} → {target!r}")


def excluded_resource(path: str, release_clean: bool) -> bool:
    parts = path.lower().split("/")
    filename = parts[-1]
    return ("playtest_seeds" in parts or EDITOR_ONLY_SCRIPT.fullmatch(filename) is not None
            or (release_clean and INTERNAL_ONLY_SCRIPT.fullmatch(filename) is not None))


def verify(exe: Path, release_clean: bool, list_paths: bool) -> dict:
    metadata, _ = notice_payload()
    pck = embedded_pck(exe, metadata["p06_windows_template"])
    with exe.open("rb") as stream:
        entries = read_directory(stream, pck["offset"], pck["bytes"])
        verify_resource_hashes(stream, entries)
        project = entries.get("project.binary")
        if project is None or project.size == 0:
            raise PackageError("PCK 缺少 project.binary")
        for path in ("main.gd", "main.tscn"):
            require_resource(stream, entries, path)
        if not release_clean:
            for path in INTERNAL_SCRIPTS:
                require_resource(stream, entries, path)

    leaked = sorted(path for path in entries if excluded_resource(path, release_clean))
    if leaked:
        raise PackageError("PCK 包含当前预设禁止的开发资源：" + ", ".join(leaked))

    result = {
        "preset": "release-clean" if release_clean else "internal",
        "entries": len(entries),
        "pck_bytes": pck["bytes"],
    }
    if list_paths:
        result["paths"] = sorted(entries)
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("exe", type=Path, help="Path to the exported P06.exe")
    parser.add_argument("--release-clean", action="store_true", help="Check the public release contents")
    parser.add_argument("--list", action="store_true", help="Include all resource paths in the JSON output")
    args = parser.parse_args()
    try:
        print(json.dumps(verify(args.exe, args.release_clean, args.list), ensure_ascii=False, sort_keys=True))
        return 0
    except (PackageError, OSError, UnicodeError, struct.error) as error:
        print(f"P06 PCK 校验失败：{error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())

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


MEDIA_EXTENSIONS = {".ttf", ".otf", ".ttc", ".woff", ".woff2", ".glb", ".gltf", ".fbx", ".obj",
                   ".png", ".jpg", ".jpeg", ".webp", ".svg", ".bmp", ".wav", ".ogg", ".mp3"}


def verify_asset_sources(stream: BinaryIO, entries: dict[str, PckEntry], project: Path, notice: Path) -> int:
    source_notice = Path(__file__).resolve().parents[1] / "发布维护/p06-asset-sources.txt"
    canonical = source_notice.read_bytes()
    if notice.read_bytes() != canonical:
        raise PackageError("随包素材来源表与已登记版本不一致")
    recorded = {}
    for line in canonical.decode("utf-8").splitlines():
        match = re.fullmatch(r"([0-9a-f]{64})  (.+)", line)
        if match:
            digest, path = match.groups()
            if path in recorded:
                raise PackageError(f"素材来源表重复登记：{path}")
            recorded[path] = digest

    # Exported .import files identify the converted resources actually present in this PCK.
    actual = {path.removesuffix(".import") for path in entries if path.endswith(".import")}
    actual.update(path for path in entries if not path.endswith(".import") and
                  (path.startswith("assets/") or path.endswith(".gdshader") or
                   (not path.startswith(".godot/") and Path(path).suffix.lower() in MEDIA_EXTENSIONS)))
    if actual != recorded.keys():
        raise PackageError(f"素材来源表与 PCK 不符，未登记 {sorted(actual - recorded.keys())}，"
                           f"未入包 {sorted(recorded.keys() - actual)}")
    for path in sorted(actual):
        source = project / path
        with source.open("rb") as file:
            if hashlib.file_digest(file, "sha256").hexdigest() != recorded[path]:
                raise PackageError(f"素材源文件 SHA-256 不符：{path}")
        imported = entries.get(path + ".import")
        if imported is None:
            entry = entries[path]
            stream.seek(entry.offset)
            if hashlib.sha256(read_exact(stream, entry.size)).hexdigest() != recorded[path]:
                raise PackageError(f"直接发布资源与已登记原件不符：{path}")
            continue
        stream.seek(imported.offset)
        # The Godot format permits multiline dictionaries. Only remap path assignments identify payloads.
        mapping = read_exact(stream, imported.size).rstrip(b"\0").decode("utf-8")
        targets = re.findall(r"^path(?:\.[\w.-]+)?=(.*)$", mapping, re.MULTILINE)
        if not targets:
            raise PackageError(f"素材没有导入目标：{path}")
        with source.open("rb") as file:
            source_md5 = hashlib.file_digest(file, "md5").hexdigest()
        for value in targets:
            try:
                uri = json.loads(value)
            except json.JSONDecodeError as error:
                raise PackageError(f"素材导入映射无效：{path}") from error
            if not isinstance(uri, str) or not uri.startswith("res://.godot/imported/"):
                raise PackageError(f"素材导入路径无效：{path}")
            target = uri.removeprefix("res://")
            entry = entries.get(target)
            if entry is None or entry.size == 0:
                raise PackageError(f"包内缺少素材导入目标：{target}")
            # Every PCK directory checksum has already been recomputed from the embedded bytes.
            cache = project / target
            if f'source_md5="{source_md5}"' not in cache.with_suffix(".md5").read_text().splitlines():
                raise PackageError(f"导入缓存与素材源文件不符：{path}")
            with cache.open("rb") as file:
                if hashlib.file_digest(file, "md5").digest() != entry.md5:
                    raise PackageError(f"包内导入目标与构建缓存不符：{target}")
    return len(recorded)


def verify(exe: Path, release_clean: bool, list_paths: bool, asset_project: Path | None = None) -> dict:
    metadata, _ = notice_payload()
    pck = embedded_pck(exe, metadata["p06_windows_template"])
    with exe.open("rb") as stream:
        entries = read_directory(stream, pck["offset"], pck["bytes"])
        verify_resource_hashes(stream, entries)
        if asset_project is not None:
            source_count = verify_asset_sources(stream, entries, asset_project, exe.parent / "licenses/p06-asset-sources.txt")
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
    if asset_project is not None:
        result["registered_asset_sources"] = source_count
    if list_paths:
        result["paths"] = sorted(entries)
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("exe", type=Path, help="Path to the exported P06.exe")
    parser.add_argument("--release-clean", action="store_true", help="Check the public release contents")
    parser.add_argument("--list", action="store_true", help="Include all resource paths in the JSON output")
    parser.add_argument("--asset-project", type=Path, help="Verify the package asset register against this source project")
    args = parser.parse_args()
    try:
        print(json.dumps(verify(args.exe, args.release_clean, args.list, args.asset_project), ensure_ascii=False, sort_keys=True))
        return 0
    except (PackageError, OSError, UnicodeError, struct.error) as error:
        print(f"P06 PCK 校验失败：{error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())

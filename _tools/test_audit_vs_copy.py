"""Run directly, or with unittest discover. See --protocol-from for the isolated regression."""
import argparse
import csv
from contextlib import redirect_stderr, redirect_stdout
import hashlib
import io
import json
import runpy
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import audit_vs_copy as audit


def findings(text, scope="town", kind="hud", formatted=False):
    item = audit.Literal(1, text, "test", formatted=formatted)
    return {i["rule"]: i["severity"] for i in audit.inspect_literal(item, scope, kind)[1]}


class ExtractionTests(unittest.TestCase):
    def test_gd_roles_locations_and_multiline(self):
        source = '''# "假对白 H01"
const STRINGS = {"UI.S01.BTN.TEST": "开始"}
func present():
    var map = {"中文 H01": "可见值", "id": "EN01"}
    var asset = preload("res://中文/M01.tscn")
    var hero = map["中文 H01"]
    print_debug(
        "调试 MG01")
    label.text = """第一行
第二行 # 正文"""
    label.text = "H01"
    label.text = "目标 RG02" # "忽略"
'''
        values = list(audit.gd_literals(source, Path("main.gd")))
        self.assertEqual([(v.line, v.text) for v in values],
                         [(2, "开始"), (4, "可见值"), (9, "第一行\n第二行 # 正文"), (11, "H01"), (12, "目标 RG02")])
        self.assertEqual(audit.kind_of(Path("first_chapter_copy.gd"), values[0]), "button")
        self.assertEqual(audit.scene(Path("first_chapter_copy.gd"), values[0]), "menu")

    def test_python_roles_locations_and_fstring(self):
        source = '''"""文档 H01"""
def present(n):
    log.debug("调试 ST-103")
    data = {"键 EN01": "可见值", "id": "H01", "path": "res://中文/EN01.png"}
    name = data["键 EN01"]
    text = f"目标「{data['H01']}」共{n:02d}名"
    return """第一行
第二行"""
'''
        values = sorted(audit.py_literals(source, Path("slice_view.py")), key=lambda item: item.line)
        self.assertEqual([(v.line, v.text) for v in values],
                         [(4, "可见值"), (6, "目标「{data['H01']}」共{n:02d}名"), (7, "第一行\n第二行")])
        self.assertEqual(audit.inspect_literal(values[1], "rg01", "hud")[1], [])

    def test_python_concatenation_is_one_message(self):
        src = '''def notes(person):\n    return "领取「" + person["name"] + "」"'''
        values = list(audit.py_literals(src, Path("slice_view.py")))
        self.assertEqual(len(values), 1)
        self.assertEqual(values[0].rendered, "领取「□」")
        self.assertEqual(audit.inspect_literal(values[0], "rg01", "hud"), (5, []))

    def test_gd_concatenation_and_conditional_alternatives(self):
        src = '''func present(id):
    label.text = "领取「" + name + "」"
    label.text = "后续剧情" if id == "MG02" else "铜哨"
    if phase in ["TOWN", "FIN_C"]:
        label.text = "共用标题"
'''
        values = list(audit.gd_literals(src, Path("main.gd")))
        self.assertEqual([v.rendered or v.text for v in values], ["领取「□」", "铜哨", "共用标题"])
        self.assertEqual(audit.inspect_literal(values[0], "town", "hud"), (5, []))

    def test_internal_metadata_even_with_chinese(self):
        gd = '''const INTERNAL_TITLE = "队员 H01"
const DATA = {"id": "药0001", "text": "药0001"}
'''
        py = '''INTERNAL_TITLE = "队员 H01"
data = {"id": "药0001", "text": "药0001"}
'''
        for items in [audit.gd_literals(gd, Path("main.gd")), audit.py_literals(py, Path("slice_view.py"))]:
            self.assertEqual([v.text for v in items], ["药0001"])

    def test_mixed_chapter_tables_and_functions(self):
        source = '''const TABLE = {
    "MG01": {"text": "铜哨"},
    "MG02": {"text": "后续故事"},
}
func _finale_identity():
    label.text = "人格归并"
func present(id):
    if id == "MG02":
        label.text = "后续魔将"
    label.text = "培养舱"
'''
        values = list(audit.gd_literals(source, Path("main.gd")))
        self.assertEqual([v.text for v in values], ["铜哨", "培养舱"])
        source = '''def show(game):
    if game.phase == "FINAL_REGROUP":
        return "管理员降临"
    return "培养舱"
'''
        self.assertEqual([v.text for v in audit.py_literals(source, Path("deployment.py"))], ["培养舱"])

    def test_json_positions_repeated_text(self):
        src = '{\n"dialogues":[{"dialogue_id":"TD001","speaker_ref":"甲","text":"同一句"},\n' \
              '{"dialogue_id":"TD002","speaker_ref":"乙","text":"同一句"}]}'
        values = list(audit.catalog_literals(src, Path("首次远征流程.json"), {}))
        self.assertEqual([(v.line, v.symbol, v.control) for v in values], [(2, "TD001", "甲"), (3, "TD002", "乙")])


class RuleTests(unittest.TestCase):
    def test_code_ranges_and_boundaries(self):
        for code in "H01 H12 EN01 EN18 EL01 EL06 MG01 MG04 RG01 RG08 ST-000 ST-101 ST-201 CO01 CO12 SB-X01 SB- M01 M08 PET-H04 药0001".split():
            with self.subTest(code=code):
                self.assertEqual(findings("领取" + code + "后返回"), {"internal_code": "error"})
        for text in ("XH01", "EN19", "MG05", "CO13", "M09", "H010", "PETNAME", "SB_X", "RG01_extra", "药00012"):
            self.assertNotIn("internal_code", findings(text))
        self.assertNotIn("internal_code", findings("读取 res://中文/H01.tscn 失败"))

    def test_typography(self):
        self.assertFalse(findings("「《旧名册》（【『甲』】）」"))
        for bad in ["（未关闭", "错误》", "「交叉（」）"]:
            self.assertEqual(findings(bad), {"brackets": "error"})
        for mark in ",.?!:;":
            self.assertEqual(findings("出发" + mark + "归城"), {"punctuation": "warning"})
        self.assertFalse(findings("Cost 10/12 · Esc / Enter"))
        self.assertFalse(findings("版本1.0，HP 20.5"))

    def test_format(self):
        self.assertFalse(findings("第%02d日，%s，完成率%.1f%%", formatted=True))
        self.assertFalse(findings("生命降低 30% 后返回"))
        self.assertFalse(findings("你好，{name}。"))
        for template in ("数量：%", "两战%q", "余额%.", "%(name", "姓名{name", "名称}"):
            self.assertEqual(findings(template), {"format": "error"})

    def test_known_format_arguments_and_godot_dialect(self):
        samples = [(audit.gd_literals, 'label.text = "队伍%s：%d" % ["甲"]', "main.gd", True),
                   (audit.gd_literals, 'label.text = "队伍%s：%d" % ["甲", 2]', "main.gd", False),
                   (audit.gd_literals, 'label.text = "队伍%s"', "main.gd", True),
                   (audit.gd_literals, 'label.text = "队伍%r" % member', "main.gd", True),
                   (audit.py_literals, 'title = "队伍%s：%d" % (name,)', "view.py", True)]
        for extract, source, filename, bad in samples:
            with self.subTest(source=source):
                value = next(iter(extract(source, Path(filename))))
                issues = audit.inspect_literal(value, "town", "hud")[1]
                self.assertEqual(any(i["rule"] == "format" for i in issues), bad)

    def test_spoiler_scope_and_early_clues(self):
        self.assertEqual(set(audit.RULES["spoilers"]), {f"W{i:02}" for i in range(1, 18)})
        for scope in audit.RULES["spoiler_scopes"]:
            for terms in audit.RULES["spoilers"].values():
                self.assertEqual(findings(terms[0], scope), {"spoiler": "error"})
        for scope in ("rg02_ado", "finale"):
            self.assertFalse(findings("培养舱和人格归并", scope))
        self.assertFalse(findings("独自回城，旧名册与裂口铜哨还在。"))

    def test_each_control_budget(self):
        for kind, (maximum, _) in audit.RULES["limits"].items():
            self.assertFalse(findings("字" * maximum, kind=kind))
            self.assertEqual(findings("字" * (maximum + 1), kind=kind), {"length": "warning"})


class RepositoryTests(unittest.TestCase):
    def test_check_exit_codes_and_exports(self):
        with tempfile.TemporaryDirectory() as tmp, redirect_stderr(io.StringIO()), redirect_stdout(io.StringIO()):
            for level, expected in [("warning", 0), ("error", 1)]:
                row = dict.fromkeys(audit.FIELDS, "")
                row.update(text="原文", file_path="sample.gd", scene_scope="town", kind="hud",
                           issues=[dict(severity=level, rule="test", detail="测试")])
                with patch.object(audit, "audit", return_value=([row], {"sample.gd": 1})):
                    self.assertEqual(audit.main(["--check", "--out", tmp]), expected)
                    self.assertEqual(audit.main(["--out", tmp]), 0)
                with (Path(tmp) / "inventory.csv").open(encoding="utf-8-sig", newline="") as f:
                    self.assertEqual(next(csv.DictReader(f))["text"], "原文")
            with patch.object(audit, "audit", side_effect=FileNotFoundError("测试输入缺失")):
                self.assertEqual(audit.main(["--check", "--out", tmp]), 2)

    def test_real_inventory(self):
        rows, coverage = audit.audit(audit.ROOT)
        by_id = {r["entry_id"]: r for r in rows}
        self.assertEqual(len(by_id), len(rows))
        self.assertEqual(sum(coverage.values()), len(rows))
        self.assertEqual({r["scene_scope"] for r in rows},
                         {"rg02_ado", "shared_ui", "town", "menu", "prologue", "rg01"})
        required = ("opening_dialogue.gd first_chapter_copy.gd ado_story.gd memory_copy.gd memory_pause_card.gd "
                    "town_text.gd town_event_dialogue.gd town_quest_scripts.gd explore_event_scripts.gd help_reader.gd "
                    "battle_cutin_profiles.gd player_menu_presentation.gd settings_overlay.gd field_quick_menu.gd "
                    "archive_page.gd license_reader.gd main.gd sidecar/slice_view.py sidecar/stage.py sidecar/deployment.py")
        for fname in required.split():
            self.assertIn((audit.PROJECT / fname).as_posix(), coverage)
        self.assertFalse(any("/tests/" in f or Path(f).name.startswith("smoke") for f in coverage))
        keyed = next(r for r in rows if r["text"] == "开始新远征" and "STRINGS/UI.S01.BTN.NEW_GAME" in r["entry_id"])
        self.assertEqual((keyed["scene_scope"], keyed["kind"], keyed["char_count"]), ("menu", "button", 5))
        self.assertIn('"开始新远征"', (audit.ROOT / keyed["file_path"]).read_text("utf-8").splitlines()[keyed["line"]-1])
        for snippet, scope in [("号令已经吹完，为什么只有你回来？", "rg02_ado"),
                               ("封存档案片", None)]:
            self.assertTrue(any(r["text"] == snippet and (not scope or r["scene_scope"] == scope) for r in rows))
        self.assertTrue(any("TD001/text" in r["entry_id"] and r["speaker_or_control"] for r in rows))
        self.assertFalse(any("紧急断网程序·档案片" == r["text"] for r in rows))

    def test_real_cli_reports_agree(self):
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp)
            result = subprocess.run([sys.executable, "-B", "-X", "utf8", str(audit.ROOT / "_tools/audit_vs_copy.py"),
                                     "--out", tmp, "--check"], capture_output=True)
            stats = json.loads((out / "summary.json").read_bytes())
            rows = json.loads((out / "inventory.json").read_bytes())
            self.assertEqual(result.returncode, int(stats["total"]["error"] > 0))
            self.assertEqual(sum(v["entries"] for v in stats["file_path"].values()), len(rows))
            with (out / "inventory.csv").open(encoding="utf-8-sig", newline="") as f:
                self.assertEqual([r["text"] for r in csv.DictReader(f)], [r["text"] for r in rows])
            self.assertIn("## 问题索引", (out / "summary.md").read_text("utf-8"))


def protocol_from_archive(archive, seed):
    """Run the unmodified protocol suite with a temporary, byte-verified P03 input.

    An archived P06 sidecar retains the base manifest, all runtime binaries and vendor
    files. Its schema and service are patched, so read the original blobs from Git.
    """
    bundle = (archive / "p03-bundle.json").read_bytes()
    expected = runpy.run_path(str(audit.ROOT / audit.PROJECT / "sidecar/stage.py"))["BASE_SHA"]
    if hashlib.sha256(bundle).hexdigest() != expected:
        raise ValueError("归档清单与当前测试固定的 P03 基线不符")
    with tempfile.TemporaryDirectory(prefix="vs-copy-protocol-") as directory:
        root = Path(directory)
        project = root / audit.PROJECT
        (project / "tests").mkdir(parents=True)
        shutil.copytree(audit.ROOT / audit.PROJECT / "sidecar", project / "sidecar",
                        ignore=shutil.ignore_patterns("__pycache__"))
        test = project / "tests/test_sidecar_protocol.py"
        shutil.copyfile(audit.ROOT / audit.PROJECT / "tests" / test.name, test)
        (project / "playtest_seeds").mkdir()
        shutil.copyfile(seed, project / "playtest_seeds/scouting-exit.json")
        base = root / audit.BUNDLE
        base.mkdir(parents=True)
        (base / "bundle.json").write_bytes(bundle)
        for name, spec in json.loads(bundle)["files"].items():
            data = (archive / name).read_bytes()
            if hashlib.sha256(data).hexdigest() != spec["sha256"]:
                git_name = (audit.BUNDLE / name).as_posix()
                data = subprocess.check_output(["git", "-C", str(audit.ROOT), "show", "HEAD:" + git_name])
                if hashlib.sha256(data).hexdigest() != spec["sha256"]:
                    data = data.replace(b"\r\n", b"\n").replace(b"\n", b"\r\n")
            if hashlib.sha256(data).hexdigest() != spec["sha256"]:
                raise ValueError(f"归档文件与协议测试清单不符 {name}")
            dest = base / name
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(data)
        return subprocess.run([sys.executable, "-B", "-X", "utf8", "-m", "unittest", "discover",
                               "-s", str(test.parent), "-p", test.name], cwd=root).returncode


if __name__ == "__main__":
    if "--protocol-from" in sys.argv:
        parser = argparse.ArgumentParser(description=protocol_from_archive.__doc__)
        parser.add_argument("--protocol-from", type=Path, required=True)
        parser.add_argument("--seed", type=Path, default=audit.ROOT / audit.PROJECT / "playtest_seeds/scouting-exit.json")
        args = parser.parse_args()
        sys.exit(protocol_from_archive(args.protocol_from, args.seed))
    unittest.main()

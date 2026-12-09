"""Export Chinese source templates for the P06 opening through Ado. No game imports.

Run from any directory: python -B -X utf8 _tools/audit_vs_copy.py [--check].
0 = inventory written, 1 = copy errors in check mode, 2 = audit/input failure.
"""
import argparse
import ast
import bisect
import csv
import json
import os
import re
import subprocess
import sys
from collections import Counter, defaultdict
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PROJECT = Path("原型/P06_首章")
GREY = Path("原型/火种计划_远征灰盒")
DOC = Path("文档/执灯人_完整设计提案_v4")
BUNDLE = Path("local/p03_sol4_20261105/dist/p03-windows-x64-write-candidate5")
RULES = json.loads(Path(__file__).with_name("vs_copy_audit_rules.json").read_bytes())
HAN = re.compile(r"[\u3400-\u9fff]")
CODE = re.compile(RULES["internal_code"])
EMBEDDED_PATH = re.compile(r"(?:res|user|https?)://[^\s，。！？；「」【】（）]+")
PATH = re.compile(r"^(?:res://|user://|https?://)|^[^\s，。！？；]*\.(?:gd|tscn|png|webp|json|txt|glb|wav|md|py)$", re.I)
LATER = re.compile(r"(?<![A-Za-z0-9])(?:MG0[234]|RG0[3-8]|ST-?(?:20[2-9]|[34]\d\d)|FIN(?:AL|ALE|ISHED|_[ABC])|DEMON|ADMIN|sev|scarf|agla|later_evidence|campaign_research|ending)(?![a-z0-9])", re.I)
TEXT_FIELD = re.compile(r"(?:^|[._])(?:text|body|speaker|title|name|label|caption|hint|tooltip|tip|hud|btn|dlg|err|empty|lines|dialogue|prompt)(?:[._]|$)", re.I)
FORMAT = re.compile(r"%(?:\([A-Za-z_]\w*\))?[-+#0 ]*(?:\d+|\*)?(?:\.(?:\d+|\*))?[sdifcoxXugGeEr]")
GD_FORMAT = re.compile(r"%[-+0 ]*(?:\d+|\*)?(?:\.(?:\d+|\*))?[scdoxXf]")
BRACES = re.compile(r"\{(?:[a-zA-Z_]\w*|\d*)(?::[^{}\n]+)?\}")
PAIRS = dict(zip("「『（《【“", "」』）》】”"))
GD_TOKEN = re.compile(
    r"""(?P<comment>\#[^\n]*)|(?P<string>"{3}(?:\\.|(?!"{3}).)*"{3}|'{3}(?:\\.|(?!'{3}).)*'{3}"""
    r"""|"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*')|[()[\]{},:]""", re.S)
LOG_CALLS = {"print", "print_debug", "print_verbose", "printerr", "push_error", "push_warning",
             "assert", "log", "debug", "info", "warning", "exception", "compile"}
LOOKUPS = {"preload", "load", "has", "begins_with", "ends_with", "trim_prefix", "trim_suffix",
           "get_slice", "find", "contains", "path_join", "create_from_string"}
INTERNAL_FIELD = re.compile(r"(?:^|[._])(?:id|path|key|debug|internal|command|args|resource)(?:[._]|$)", re.I)
SHOW_PARAMS = {"text", "caption", "value", "words", "label", "title", "prompt", "message",
               "summary", "hint", "speaker", "consequence", "detail", "blocker", "status"}
FIRST_SCENES = {"01": "menu", "02": "town", "03": "town", "04": "rg01", "05": "rg01",
                "06": "rg01", "07": "town"}


@dataclass
class Literal:
    line: int
    text: str
    symbol: str
    keys: tuple = ()
    control: str = ""
    scope: str = ""
    kind: str = ""
    # F-string expressions are opaque runtime values for lint and measurement.
    rendered: str | None = None
    formatted: bool = False
    format_error: str = ""
    gd_format: bool = False


def scene(file, item):
    if item.scope:
        return item.scope
    context = " ".join((file.stem, item.symbol, *item.keys)).lower()
    screen = re.search(r"ui\.s(\d\d)\.", context)
    if screen:
        return FIRST_SCENES.get(screen[1], "shared_ui")
    if (file.stem == "town_quest_scripts" or file.stem == "first_chapter_copy"
            or item.symbol == "WHISTLE_WITNESS_UNNAMED"):
        return "town"
    if file.stem == "narrative":
        return {"initialize": "prologue", "offer": "shared_ui", "sync": "shared_ui"}.get(item.symbol, "rg01")
    if file.stem in {"project", "recover_save"}:
        return "menu"
    for pattern, scope in [
        (r"(?:^|\W|_)ado(?:\W|_|$)|mg01|st201|s201|whistle|clockmaker|fortress|memory_pause|memory_copy", "rg02_ado"),
        (r"opening|prologue|north_gate", "prologue"),
        (r"player_menu|slot_catalog|product_title", "menu"),
        (r"town|chapter|commission|archive|construction|roster|preparation|facilities|recruit", "town"),
        (r"tutorial|explore|overlook|scouting|gray_oak", "rg01"),
    ]:
        if re.search(pattern, context):
            return scope
    return "shared_ui"


def kind_of(file, item):
    if item.kind:
        return item.kind
    context = ".".join((*item.keys, item.control)).lower()
    if file.stem == "settings_overlay" and item.symbol in {"Rows", "FooterText"}:
        return "button"
    if file.stem == "narrative":
        return "dialogue"
    if file.stem == "slice_view" and item.symbol == "chapter_view":
        return "archive"
    if file.stem == "book_catalog" and item.symbol in {"SUMMARIES", "AUTO_SUMMARIES"}:
        return "tooltip"
    for pattern, kind in [
        (r"\.btn\.|button|_choice$|^launch$|_input_action|ok_button_text", "button"),
        (r"\.dlg\.|\.err\.|dialog_text|confirm|_ask$", "dialog_prompt"),
        (r"\.tip\.|tooltip|whistle_tips|hint", "tooltip"),
        (r"\.hud\.|notice|goal|badge|hud|phase_shift", "hud"),
    ]:
        if re.search(pattern, "." + context + ".") or re.search(pattern, context):
            return kind
    if "cutin" in file.stem:
        return "cutin"
    if file.stem in {"license_reader", "help_reader"} or file.suffix == ".txt":
        return "help"
    if "archive" in file.stem or "archive" in item.symbol:
        return "archive"
    if file.stem in {"opening_dialogue", "ado_story", "town_event_dialogue", "town_quest_scripts"} or re.search(
            r"clockmaker|passage|_line$|dialogue|speaker|story", item.symbol + "." + item.control, re.I):
        return "dialogue"
    if file.stem in {"main", "explore_presentation", "shield_stage", "hex_board", "combat_tile"}:
        return "hud"
    return "other"


def candidate(value, visible_slot):
    if PATH.search(value.strip()):
        return False
    if HAN.search(value):
        return True
    if not visible_slot:
        return False
    placeholders_only = re.fullmatch(r"[\s\d%+*/|:·.,(){}sdif\-□]+", value) and re.search(r"[%{]", value)
    return bool(CODE.search(value) or placeholders_only or value in {"Esc", "Enter", "Cost", "HP", "WASD"})


def source_context(lines):
    """Index enclosing declaration and positive chapter guards by indentation."""
    guards = []
    symbol = "module"
    indexed = []
    for line in lines:
        stripped = line.lstrip()
        indent = len(line.expandtabs(4)) - len(stripped)
        if stripped and not stripped.startswith("#"):
            while guards and indent <= guards[-1][0]:
                guards.pop()
        decl = re.match(r"(?:static\s+)?(?:func|const|var)\s+(\w+)", line)
        if decl:
            symbol = decl[1]
        indexed.append((symbol, any(late for _, late in guards)))
        if stripped.endswith(":") and re.match(r"(?:if |elif |[\"'])", stripped):
            guards.append((indent, late_guard(stripped)))
    return indexed


def late_guard(condition):
    # Negative guards and mixed early/late alternatives may still execute early.
    condition = re.sub(r"\bnot\s+([\w.]+)\.is_empty\(\)", r"\1", condition)
    if " or " in condition:
        return all(late_guard(part) for part in condition.split(" or "))
    alternatives = re.search(r"\bin\s*[\[(]([^]\)]+)", condition)
    if alternatives and any(not LATER.search(k) for k in re.findall(r"""["']([^"']+)["']""", alternatives[1])):
        return False
    return bool(LATER.search(condition) and not re.search(
        r"!=|\bnot\s+in\b|MG01|RG0[12]|ST-?(?:10[1-4]|201)", condition, re.I)
                and not re.search(r"\bnot\s+[_\w.]*\b(?:finale|ending)", condition))


@dataclass
class Frame:
    opening: str
    name: str
    index: int = 0
    key: str = ""


def gd_sum(line):
    """Read a simple inline concatenation up to the enclosing argument delimiter."""
    depth = 0
    end = len(line)
    for token in GD_TOKEN.finditer(line):
        if token["string"]:
            continue
        if token["comment"] or not depth and token[0] in ",)]}":
            end = token.start()
            break
        if token[0] in "([{":
            depth += 1
        elif token[0] in ")]}":
            depth -= 1
    expression = line[:end].rstrip()
    try:
        value = ast.parse(expression, mode="eval").body
    except SyntaxError:
        return None
    if not isinstance(value, ast.BinOp) or not isinstance(value.op, ast.Add):
        return None
    if any(isinstance(n, (ast.IfExp, ast.BoolOp)) or isinstance(n, ast.BinOp) and not isinstance(n.op, ast.Add)
           for n in ast.walk(value)):
        return None
    if any(isinstance(n, ast.Call) for n in ast.walk(value)):
        return None  # A helper may supply its own visible fallback or alternative.
    return expression, string_sum(value)


def gd_literals(source, file):
    lines = source.splitlines()
    starts = [0] + [m.end() for m in re.finditer("\n", source)]
    contexts = source_context(lines)
    signatures = {m[1]: [p.strip().split(":")[0].strip() for p in m[2].split(",")]
                  for m in re.finditer(r"\bfunc\s+(\w+)\(([^)]*)\)", source)}
    stack = []
    skip_value_until = 0
    for match in GD_TOKEN.finditer(source):
        token = match[0]
        if match["comment"]:
            continue
        pos = match.start()
        index = bisect.bisect_right(starts, pos) - 1
        before = source[starts[index]:pos].rstrip()
        if not match["string"]:
            if token in "([{":
                name = re.search(r"(\w+)$", before)
                stack.append(Frame(token, name[1] if name else ""))
            elif token in ")]}" and stack:
                stack.pop()
            elif token == "," and stack:
                stack[-1].index += 1
                stack[-1].key = ""
            continue
        value = ast.literal_eval(token)
        after = source[match.end():match.end() + 80].lstrip(" \t")
        if after.startswith(":") and stack and stack[-1].opening == "{":
            stack[-1].key = value
            continue
        if pos < skip_value_until:
            continue
        keys = tuple(f.key for f in stack if f.key)
        symbol, late = contexts[index]
        calls = [f for f in stack if f.opening == "("]
        call = calls[-1] if calls else Frame("", "")
        if late or LATER.search(symbol) or any(LATER.search(k) for k in keys):
            continue
        if any(f.name in LOG_CALLS | LOOKUPS or f.name == "get" and f.index == 0 for f in calls):
            continue
        if before.endswith(("&", "^", "==", "!=")) or after.startswith(("==", "!=")):
            continue
        if re.search(r"\b(?:if|elif|match)\s*$", before) or after.startswith(":") and not stack:
            continue
        if any(f.opening == "[" and f.name and f.name not in {"return", "else", "in"} for f in stack):
            # obj["key"], in contrast to array literals.
            continue
        if re.search(r"\b(?:if|elif)\b", before) and not re.search(r"\belse\b", before) and ":" not in before:
            continue
        if before.strip().startswith(("if ", "elif ")) and ":" in before and late_guard(before.split(":")[0]):
            continue
        if after.startswith("if ") and late_guard(after[3:].split(" else ")[0]):
            continue
        if file.suffix in {".godot", ".tscn", ".tres"} and not re.search(
                r"(?:config/name|(?:^|/)(?:text|title|tooltip_text|placeholder_text))\s*=$", before):
            continue
        params = signatures.get(call.name, [])
        param = params[call.index] if call.index < len(params) else ""
        if param in {"key", "command", "id", "path", "role"}:
            continue
        prop = re.search(r"([\w.]+)\s*(?::=|\+?=)$", before)
        control = prop[1] if prop else call.name
        if (keys and keys[-1] in {"id", "path", "command", "args", "key"} or
                prop and INTERNAL_FIELD.search(prop[1]) or symbol.startswith(("INTERNAL_", "DEBUG_"))):
            continue
        slot = bool(param in SHOW_PARAMS or TEXT_FIELD.search(control) or TEXT_FIELD.search(symbol)
                    or keys and (TEXT_FIELD.search(keys[-1]) or symbol == "STRINGS"))
        if not candidate(value, slot):
            continue
        # Conditional match operands, dictionary lookup fallbacks and test-only labels.
        if before.endswith(" in [") or symbol.startswith(("_smoke", "_debug")):
            continue
        if file.stem == "main" and symbol in {"_research_actions", "_research_rewards", "_select_research_member"}:
            continue
        if file.stem == "main" and symbol == "_expedition_actions" and re.search(
                r"""selected\.id\s*==\s*["']MG01["']\s+else$""", before):
            continue
        kind = ""
        if file.stem == "field_quick_menu" and "var captions :=" in before:
            kind, control = "button", "captions"
        if param in {"consequence", "detail", "blocker"}:
            kind = "dialog_prompt"
        if prop and prop[1] in {"_next.text", "_previous.text", "ok_button_text", "cancel_button_text"}:
            kind = "button"
        if file.stem == "battle_cutin_profiles" and keys:
            control = "/".join(keys)
        error = ""
        tail = source[match.end():].split("\n", 1)[0].strip() if "%" in value else ""
        if "%" in value and prop and prop[1].endswith(".text") and (not tail or tail.startswith("#")):
            if FORMAT.search(value.replace("%%", "")):
                error = "写入控件的模板仍有未替换字段"
        args = re.match(r"%\s*(\[[^][\n]*\])", tail)
        if args:
            try:
                array = ast.parse(args[1], mode="eval").body
            except SyntaxError:  # GDScript-only expression; arity is unknown.
                pass
            else:
                error = format_arity(value, len(array.elts))
        rendered = None
        if after.startswith("+"):
            line_end = source.find("\n", match.end())
            joined = gd_sum(source[pos:line_end if line_end >= 0 else len(source)])
            if joined:
                value, rendered = joined
                skip_value_until = pos + len(value)
        yield Literal(index + 1, value, symbol, keys, control, kind=kind, rendered=rendered,
                      formatted=after.startswith("%") and not after.startswith("%%"), format_error=error,
                      gd_format=True)


def format_arity(value, supplied):
    fields = FORMAT.findall(value.replace("%%", ""))
    expected = len(fields) + sum(field.count("*") for field in fields)
    return f"模板需要 {expected} 项，实际提供 {supplied} 项" if supplied != expected else ""


def string_sum(node):
    """Model one authored concatenation, retaining both delimiters around dynamic values."""
    if isinstance(node, ast.BinOp) and isinstance(node.op, ast.Add):
        return string_sum(node.left) + string_sum(node.right)
    if isinstance(node, ast.Constant) and isinstance(node.value, str):
        return node.value
    if isinstance(node, ast.JoinedStr):
        return "".join(x.value if isinstance(x, ast.Constant) else "□" for x in node.values)
    return "□"


def py_literals(source, file, grey=False):
    tree = ast.parse(source, filename=str(file))
    lines = source.splitlines()
    parents = {child: parent for parent in ast.walk(tree) for child in ast.iter_child_nodes(parent)}
    emitted = set()
    for node in ast.walk(tree):
        if not (isinstance(node, ast.JoinedStr) or isinstance(node, ast.Constant) and isinstance(node.value, str)):
            continue
        cur = node
        while isinstance(parents.get(cur), ast.BinOp) and isinstance(parents[cur].op, ast.Add):
            cur = parents[cur]
        expression = cur
        if expression in emitted:
            continue
        emitted.add(expression)
        symbol, keys, control, visible, skipped, in_return = "module", [], "", False, False, False
        while cur in parents:
            parent = parents[cur]
            if isinstance(parent, (ast.JoinedStr, ast.FormattedValue, ast.Compare, ast.Expr)):
                # Only standalone string Expr is a docstring. Calls may be expression statements.
                if not isinstance(parent, ast.Expr) or parent.value is node:
                    skipped = True
                    break
            if isinstance(parent, ast.Subscript) and parent.slice is cur:
                skipped = True
                break
            if isinstance(parent, ast.Dict):
                if cur in parent.keys:
                    skipped = True
                    break
                key = parent.keys[parent.values.index(cur)]
                if isinstance(key, ast.Constant):
                    keys.append(str(key.value))
            if isinstance(parent, ast.keyword):
                keys.append(parent.arg or "")
            if isinstance(parent, ast.Call):
                name = getattr(parent.func, "attr", getattr(parent.func, "id", ""))
                if (name in LOG_CALLS and file.stem != "recover_save" or name in LOOKUPS
                        or isinstance(parent.func, ast.Attribute) and
                        ast.unparse(parent.func.value).split(".")[-1].lower().strip("_") in {"log", "logger", "logging"}
                        or name == "get" and parent.args and cur is parent.args[0]):
                    skipped = True
                    break
                if not control:
                    control = name
            if isinstance(parent, (ast.If, ast.IfExp)):
                branch = parent.body if isinstance(parent.body, list) else [parent.body]
                if cur is parent.test or cur in branch and late_guard(ast.unparse(parent.test)):
                    skipped = True
                    break
            if isinstance(parent, (ast.Assign, ast.AnnAssign)):
                target = parent.targets[0] if isinstance(parent, ast.Assign) else parent.target
                name = ast.unparse(target)
                if parent in tree.body:
                    symbol = name
                if not control:
                    control = name
            if isinstance(parent, ast.Return):
                in_return = True
            if isinstance(parent, ast.FunctionDef):
                symbol = parent.name
                break
            cur = parent
        if (skipped or LATER.search(symbol) or any(LATER.search(k) for k in keys)
                or keys and keys[0] in {"id", "path", "command", "args", "key"}
                or symbol.startswith(("INTERNAL_", "DEBUG_")) or INTERNAL_FIELD.search(control) and not keys):
            continue
        if grey and not grey_visible(file.stem, symbol, control, in_return, keys, lines[node.lineno-1]):
            continue
        visible = bool(TEXT_FIELD.search(control) or TEXT_FIELD.search(symbol) or keys and TEXT_FIELD.search(keys[0]))
        if expression is not node:
            value = ast.get_source_segment(source, expression)
            rendered = string_sum(expression)
        elif isinstance(node, ast.JoinedStr):
            # Preserve authored expression spelling while linting only literal segments.
            raw = ast.get_source_segment(source, node)
            parts = re.fullmatch(r"""[rRfF]*("{3}|'{3}|"|')(.*)\1""", raw, re.S)
            value = parts[2] if parts else ast.unparse(node)
            rendered = "".join(x.value if isinstance(x, ast.Constant) else "□" for x in node.values)
        else:
            value = rendered = node.value
        if not candidate(rendered, visible):
            continue
        parent = parents.get(expression)
        formatted = isinstance(parent, ast.BinOp) and isinstance(parent.op, ast.Mod) and parent.left is expression
        error = ""
        if formatted and isinstance(parent.right, ast.Tuple) and not any(isinstance(v, ast.Starred) for v in parent.right.elts):
            error = format_arity(rendered, len(parent.right.elts))
        yield Literal(expression.lineno, value, symbol, tuple(reversed(keys)), control,
                      rendered=rendered, formatted=formatted, format_error=error)


def grey_visible(stem, symbol, control, in_return, keys, line):
    """The P06 adapter consumes projection tables, dialogue offers and command receipts.
    The standalone greybox CLI also contains help, diagnostics and validation messages.
    """
    if symbol in {"export", "validate", "hint", "public_debug"} or symbol.lstrip("_").startswith(("validate", "describe")):
        return False
    if stem == "narrative":
        return symbol in {"initialize", "CAPTIONS", "HUMAN_LINES", "offer", "windup", "sync"} and control != "check"
    if stem == "book_catalog":
        return ((control == "_add" or symbol in {"SUMMARIES", "AUTO_SUMMARIES"})
                and not re.search(r"'X0[234]'", line))
    if stem == "event_conditions":
        if symbol == "ITEM_SUMMARIES":
            return False  # P06 displays consumable_effect instead of these greybox descriptions.
        if symbol in {"SPECS", "SUMMARIES"}:
            return bool({"FIT", "TREAT"}.intersection(keys))  # EV30, EV54 in RG01.
    display_tables = {
        "clues": {"FIELD_SOURCES"}, "plan_offers": {"RULES"},
        "hidden_thread": {"TEXT", "CATEGORY_NAMES", "ERRAND_MODES"},
        "cases": {"CONFIG"}, "medicine": {"LAYOUT"}, "water": {"LAYOUT"},
        "refugee": {"LAYOUT"}, "escort": {"LAYOUT"}
    }
    if symbol in display_tables.get(stem, ()):
        return True
    if stem == "research":
        return symbol == "archive"
    if stem == "town" and symbol in {"shelter_text", "shelter_status"}:
        return False  # The standalone "shelter" command is absent from the P06 protocol.
    if stem == "roster_content":
        return symbol == "MERCENARY_DISPLAY_NAMES" or any(k in {"name", "fear", "role", "profession", "title"} for k in keys)
    if control in {"check", "require"} and re.search(r"(?:check|require)\(\s*(?:not )?(?:args\b|len\(args\))", line):
        return False  # Command grammar rejected by P06's protocol before dispatch.
    if stem in {"drills", "learning"} and symbol == "handle":
        return False  # These greybox command names are absent from the native protocol.
    if stem == "expedition_peril" and symbol != "deployable":
        return False  # Highest-tier G gate attack, outside the first two regions.
    if symbol in {"QUESTS", "NAMES"}:
        return True
    if control in {"log", "require_keys"} or symbol in {"initialize", "install"} and not (
            {"text", "name", "label", "title", "scene"}.intersection(keys)):
        return False
    return (in_return or control in {"check", "require", "ValueError"} or "text" in keys)

def json_leaves(data, source):
    """Walk parsed values and lexical JSON string tokens in the same source order."""
    tokens = iter(re.finditer(r'"(?:\\.|[^"\\])*"', source))
    starts = [0] + [m.end() for m in re.finditer("\n", source)]

    def take(expected):
        match = next(tokens)
        if json.loads(match[0]) != expected:
            raise ValueError("JSON string positions diverged (duplicate key?)")
        return bisect.bisect_right(starts, match.start())

    def visit(value, path):
        if isinstance(value, dict):
            for key, child in value.items():
                take(key)
                yield from visit(child, (*path, key))
        elif isinstance(value, list):
            for index, child in enumerate(value):
                yield from visit(child, (*path, index))
        elif isinstance(value, str):
            yield path, take(value), value

    yield from visit(data, ())


def catalog_literals(source, file, event_scopes):
    data = json.loads(source)
    for path, line, value in json_leaves(data, source):
        table, field = path[0], path[-1]
        if file.stem == "civilian_text":
            if table in event_scopes and candidate(value, True):
                yield Literal(line, value, table, tuple(map(str, path[1:])), field,
                              event_scopes[table], "dialogue")
            continue
        fields = RULES["catalog_fields"][file.stem].get(table, [])
        before_reveal = table == "quest_items" and field == "before_ST303"
        if not (field in fields or before_reveal) or not candidate(value, True):
            continue
        row = data[table][path[1]]
        if field == "name" and "display_names_by_knowledge" in row:
            continue
        key = next((str(v) for k, v in row.items() if k == "id" or k.endswith("_id")), str(path[1]))
        region = row.get("region_id")
        regions = row.get("region_ids") or (row["trigger"].get("region_ids", []) if table == "events" else [])
        if region and region not in {"RG01", "RG02"} or regions and not {"RG01", "RG02"}.intersection(regions):
            continue
        if LATER.search(key) or row.get("general_id") in {"MG02", "MG03", "MG04"}:
            continue
        if (row.get("min_chapter") or row.get("first_chapter") or row.get("available_from_chapter") or 1) > 2:
            continue
        if table == "events" and key not in event_scopes or table == "rules" and row["target_event"] not in event_scopes:
            continue
        scope = event_scopes.get(key, "shared_ui")
        if table == "rules":
            scope = event_scopes[row["target_event"]]
        if region == "RG02" or key == "MG01" or regions == ["RG02"]:
            scope = "rg02_ado"
        elif region == "RG01" or regions == ["RG01"]:
            scope = "rg01"
        control = field
        kind = "button" if field == "label" else "dialogue" if field in {
            "scene", "result_text", "text", "question", "general_reply", "evidence_reply", "player_reply"} else "other"
        if table == "dialogues":
            if key == "TD029":
                continue  # Stock alternate evaluation; narrative.sync supplies the committed review exchange.
            control = row["speaker_ref"]
            scope = "prologue" if key in {"TD001", "TD002", "TD003", "TD032"} else "rg01"
            if key in {"TD004", "TD005", "TD006", "TD031"}:
                scope = "town"
        if field in {"question", "general_reply", "evidence_reply", "player_reply"}:
            control = "阿铎" if field in {"question", "general_reply"} else "指挥官"
        yield Literal(line, value, key, tuple(map(str, path[2:])), control, scope, kind)


def catalog_paths():
    return {stem: DOC / ("样片" if stem == "首次远征流程" else "校验") / (stem + ".json")
            for stem in RULES["catalog_fields"]}


def scoped_events(sources, catalogs):
    scopes = {}
    for stem in ["远征事件池", "普通事件扩展"]:
        for row in json.loads(sources[catalogs[stem]])["events"]:
            ids = row["trigger"].get("region_ids", [])
            if (row.get("min_chapter") or 1) > 2 or ids and not {"RG01", "RG02"}.intersection(ids):
                continue
            scopes[row["event_id"]] = "rg01" if not ids or "RG01" in ids else "rg02_ado"
    return scopes


# Runtime modules behind P06 actions, including receipts and precondition messages.
# The standalone greybox web/CLI and later campaign are separate entry points.
GREY_MODULES = """narrative campaign roster_content book_catalog story_mission engine town
region_space clues recovery supplies construction book_rewards rescue facilities
equipment skill_books heroes battle_plans missing protection civilian
outfitting expedition_peril workshop event_memory escort water medicine cases
refugee hidden_thread plan_offers rogue_events challenge_rewards bosses research
event_conditions expedition_tiers fortune_mechanics gear_affixes
equipment_rolls drills roster_skills book_combat learning hero_refinements
boss_threats combat battle_skills commander stage_balance depth_growth""".split()


def project_files(root):
    project = root / PROJECT
    if not (project / "main.gd").is_file():
        raise FileNotFoundError(project / "main.gd")
    for directory, dirs, files in os.walk(project):
        dirs[:] = [d for d in dirs if d not in {"assets", "tests", "evidence", "build", "local", "playtest_seeds"}
                   and not d.startswith(".") and not (Path(directory) / d).is_junction()]
        for name in files:
            file = Path(directory, name)
            if (file.suffix in {".gd", ".tscn", ".tres", ".godot"} and not
                    (file.stem.startswith(("smoke", "test_")) or file.stem.endswith(("_checks", "_preview"))
                     or file.stem in {"measure", "sev_story"})):
                yield file.relative_to(root)
    yield from (p.relative_to(root) for p in (project / "sidecar").glob("*.py")
                if not p.stem.startswith(("test_", "smoke")))
    yield PROJECT / "sidecar/恢复存档.cmd"
    yield Path("发布维护/p06-asset-sources.txt")
    yield Path("发布维护/godot-4.7.2/README_许可说明.txt")


def vendor_sources(root):
    """Read committed bundle blobs from Git, never traversing a frozen working directory.

    The development greybox is a different revision (e.g. mercenary display names).
    Git may normalize CRLF; decoded source text and line numbers are identical.
    """
    files = sorted({*catalog_paths().values(), GREY / "civilian_text.json",
                    *(GREY / (n + ".py") for n in GREY_MODULES)})
    specs = [f"HEAD:{(BUNDLE / 'vendor' / f).as_posix()}" for f in files]
    output = subprocess.run(["git", "-C", str(root), "cat-file", "--batch"],
                            input=("\n".join(specs) + "\n").encode(), capture_output=True, check=True).stdout
    sources = {}
    pos = 0
    for file in files:
        end = output.index(b"\n", pos)
        header = output[pos:end].split()
        if len(header) != 3 or header[1] != b"blob":
            raise ValueError(f"缺少已提交的运行时源文件 {file}")
        pos = end + 1
        size = int(header[2])
        sources[file] = output[pos:pos + size].decode("utf-8-sig").replace("\r\n", "\n")
        pos += size + 1
    return sources


def format_check(template, formatted=False, gd=False):
    """Tokenize percent fields; an authored percentage is allowed outside a format operation."""
    display = []
    problems = []
    i = 0
    while i < len(template):
        c = template[i]
        if c == "%":
            if template.startswith("%%", i):
                display.append("%")
                i += 2
                continue
            match = (GD_FORMAT if gd else FORMAT).match(template, i)
            if match:
                display.append("□")
                i = match.end()
                continue
            if formatted or not (i and template[i-1].isdigit()):
                problems.append(template[i:i+5])
        if c in "{}":
            if template[i:i+2] in {"{{", "}}"}:
                display.append(c)
                i += 2
                continue
            match = BRACES.match(template, i)
            if match:
                display.append("□")
                i = match.end()
                continue
            problems.append(template[i:i+5])
        display.append(c)
        i += 1
    return "".join(display), problems


def inspect_literal(item, scope, kind):
    template = item.text if item.rendered is None else item.rendered
    display, problems = format_check(template, item.formatted, item.gd_format)
    if item.format_error:
        problems.append(item.format_error)
    findings = []

    def report(level, rule, detail):
        findings.append({"severity": level, "rule": rule, "detail": detail})

    prose = EMBEDDED_PATH.sub("", display)
    codes = list(dict.fromkeys(m[0] for m in CODE.finditer(prose)))
    if codes:
        report("error", "internal_code", "、".join(codes))
    if problems:
        report("error", "format", " / ".join(problems))
    stack = []
    for c in display:
        if c in PAIRS:
            stack.append(c)
        elif c in PAIRS.values():
            if not stack or PAIRS[stack.pop()] != c:
                report("error", "brackets", "错配 " + c)
                break
    else:
        if stack:
            report("error", "brackets", "缺闭合 " + "".join(stack))
    if scope in RULES["spoiler_scopes"]:
        hits = [f"{code} {term}" for code, terms in RULES["spoilers"].items() for term in terms if term in prose]
        if hits:
            report("error", "spoiler", " / ".join(hits))
    if re.search(r"(?<=[\u3400-\u9fff])\s*[,.:;?!]\s*(?=[\u3400-\u9fff」』）》】”]|$)", display):
        report("warning", "punctuation", "中文句中或句末使用半角标点")
    count = sum(c.isprintable() or c == "\u3000" for c in display)
    limit = RULES["limits"][kind][0]
    if count > limit:
        report("warning", "length", f"{count} > {limit}")
    return count, findings


FIELDS = ("entry_id", "scene_scope", "kind", "speaker_or_control", "file_path", "line",
          "text", "display_template", "char_count", "recommended_max_chars", "limit_basis", "issues")


def audit(root):
    entries = []
    coverage = {}
    vendor = vendor_sources(root)
    events = scoped_events(vendor, catalog_paths())
    sources = {file: (root / file).read_text(encoding="utf-8-sig") for file in project_files(root)}
    sources.update({BUNDLE / "vendor" / f: s for f, s in vendor.items()})
    for file, source in sorted(sources.items()):
        if file.suffix == ".py":
            items = py_literals(source, file, file.parent == BUNDLE / "vendor" / GREY)
        elif file.suffix == ".json":
            items = catalog_literals(source, file, events)
        elif file.suffix == ".txt":
            items = (Literal(i, s, "许可阅读器", scope="shared_ui", kind="help")
                     for i, s in enumerate(source.splitlines(), 1) if HAN.search(s))
        elif file.suffix == ".cmd":
            items = (Literal(i, s.strip()[5:], "恢复存档", scope="menu", kind="dialog_prompt")
                     for i, s in enumerate(source.splitlines(), 1) if s.lstrip().startswith("echo ") and HAN.search(s))
        else:
            items = gd_literals(source, file)
        seen = Counter()
        start = len(entries)
        for item in sorted(items, key=lambda x: x.line):
            scope, kind = scene(file, item), kind_of(file, item)
            location = "/".join((item.symbol, *item.keys))
            seen[location] += 1
            entry_id = f"{file.as_posix()}#{location}:{seen[location]}"
            count, findings = inspect_literal(item, scope, kind)
            limit, basis = RULES["limits"][kind]
            speaker = re.match(r"^([^：\n]{1,12})：「", item.text)
            control = speaker[1] if speaker else item.control or (item.keys[-1] if item.keys else item.symbol)
            entries.append(dict(zip(FIELDS, [entry_id, scope, kind, control, file.as_posix(), item.line,
                                             item.text, item.rendered if item.rendered is not None else item.text,
                                             count, limit, basis, findings], strict=True)))
        coverage[file.as_posix()] = len(entries) - start
    return entries, coverage


def summarize(rows, coverage):
    def stats(items):
        return {"entries": len(items), **{s: sum(i["severity"] == s for r in items for i in r["issues"])
                                         for s in ["error", "warning"]},
                "rules": dict(Counter(i["rule"] for r in items for i in r["issues"]))}

    result = {"total": stats(rows)}
    for field in ("scene_scope", "file_path", "kind"):
        groups = defaultdict(list)
        for r in rows:
            groups[r[field]].append(r)
        if field == "file_path":
            for file in coverage:
                groups.setdefault(file, [])  # Keep reviewed sources with zero visible literals.
        result[field] = {k: stats(v) for k, v in sorted(groups.items())}
    return result


def export(rows, summary, out):
    out.mkdir(parents=True, exist_ok=True)
    for name, obj in [("inventory", rows), ("summary", summary)]:
        (out / (name + ".json")).write_text(json.dumps(obj, ensure_ascii=False, indent=2) + "\n", "utf-8")
    with (out / "inventory.csv").open("w", newline="", encoding="utf-8-sig") as stream:
        writer = csv.DictWriter(stream, FIELDS)
        writer.writeheader()
        for row in rows:
            writer.writerow({**row, "issues": json.dumps(row["issues"], ensure_ascii=False)})
    total = summary["total"]
    lines = ["# 首章至阿铎 · 文案盘点", "", "源码版本 " + summary["revision"], "",
             f'{total["entries"]} 条源稿，{total["error"]} 个 error，'
             f'{total["warning"]} 个 warning。每种规则每条源稿最多计一次。', "",
             "单位为静态来源中的字符串或模板。同一句在多个来源出现时分别保留。"
             "一处运行时插值按一个可见字符估算，换行不计。长度仅供改稿时复核。", "",
             "覆盖 P06 源码、侧车投影、基础运行时表与回执、随包许可中文正文。"
             "基础运行时直接取自 Git 对象库中的已提交版本。文件表保留扫描后零条目的来源。"
             "场景依声明、数据键和条件分支推定。共享回执含条件性拒绝提示，"
             "实际出现的路径、动态存档值与渲染宽度仍需实机验收。", "",
             f'章节依据见 {RULES["boundary_source"]}。剧透词依据见 {RULES["spoiler_source"]}。']
    for field, label in [("scene_scope", "场景"), ("kind", "控件"), ("file_path", "文件")]:
        lines += ["", "## " + label, "", "| " + label + " | 条目 | error | warning | 规则命中 |",
                  "|---|---:|---:|---:|---|"]
        for key, stat in summary[field].items():
            hits = "、".join(f"{k} {n}" for k, n in stat["rules"].items())
            lines.append(f'| {key} | {stat["entries"]} | {stat["error"]} | {stat["warning"]} | {hits} |')
    lines += ["", "## 问题索引", "", "| 级别 | 规则 | 来源与行号 | 命中 |", "|---|---|---|---|"]
    for row in rows:
        for i in row["issues"]:
            lines.append(f'| {i["severity"]} | {i["rule"]} | {row["file_path"]}:{row["line"]} | {i["detail"]} |')
    (out / "summary.md").write_text("\n".join(lines) + "\n", "utf-8")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="有 error 时返回 1，warning 不阻断")
    parser.add_argument("--out", type=Path, default=ROOT / PROJECT / "evidence/vs-copy-audit")
    args = parser.parse_args(argv)
    try:
        rows, coverage = audit(ROOT)
        summary = summarize(rows, coverage)
        summary["revision"] = subprocess.check_output(["git", "-C", str(ROOT), "rev-parse", "HEAD"],
                                                      text=True).strip()
        export(rows, summary, args.out)
    except (OSError, ValueError, SyntaxError, subprocess.CalledProcessError) as exc:
        print(f"审计未完成：{exc}", file=sys.stderr)
        return 2
    print(json.dumps(summary["total"], ensure_ascii=False))
    return int(args.check and summary["total"]["error"] > 0)


if __name__ == "__main__":
    sys.exit(main())

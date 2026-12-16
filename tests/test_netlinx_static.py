"""Cheap static checks on the NetLinx source.

These are not a compiler (NetLinx Studio is): they catch the slips that are easy to make
when editing outside the IDE: unbalanced brackets, misplaced locals, mismatched names.
"""

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCES = sorted((ROOT / "netlinx").rglob("*.ax[si]"))
MODULES = sorted((ROOT / "netlinx/modules").glob("*.axs"))


def code_only(text: str) -> str:
    """Drop comments and string literals so brackets inside them don't count."""
    text = re.sub(r"\(\*.*?\*\)", " ", text, flags=re.S)  # (* block comments *)
    text = re.sub(r"//[^\n]*", " ", text)  # // line comments
    text = re.sub(r"'(?:[^']|'')*'", "''", text)  # 'single-quoted literals'
    return text


def test_sources_found():
    assert len(SOURCES) >= 6
    assert len(MODULES) == 4


def test_brackets_balanced():
    pairs = {"}": "{", ")": "(", "]": "["}
    for path in SOURCES:
        stack = []
        for line_no, line in enumerate(code_only(path.read_text()).splitlines(), 1):
            for ch in line:
                if ch in "{([":
                    stack.append((ch, line_no))
                elif ch in pairs:
                    assert stack and stack[-1][0] == pairs[ch], f"{path.name}:{line_no} unexpected {ch}"
                    stack.pop()
        assert not stack, f"{path.name}: unclosed {stack[-1][0]} from line {stack[-1][1]}"


def test_stack_var_only_at_block_start():
    for path in SOURCES:
        lines = [l.strip() for l in code_only(path.read_text()).splitlines()]
        for i, line in enumerate(lines):
            if not line.startswith("STACK_VAR"):
                continue
            j = i - 1
            while j >= 0 and (lines[j] == "" or lines[j].startswith("STACK_VAR")):
                j -= 1
            assert lines[j].endswith("{"), f"{path.name}:{i + 1} STACK_VAR not at the start of a block"


def test_module_name_matches_file():
    for path in MODULES:
        first = path.read_text().splitlines()[0]
        assert first.startswith(f"MODULE_NAME='{path.stem}'"), f"{path.name}: {first}"


def test_timeline_ids_unique():
    seen = {}
    for path in SOURCES:
        for name, value in re.findall(r"LONG\s+(TL_\w+)\s*=\s*(\d+)", path.read_text()):
            assert value not in seen, f"timeline id {value} used by {seen[value]} and {path.name}:{name}"
            seen[value] = f"{path.name}:{name}"


def test_every_defined_module_exists():
    main = ROOT / "netlinx/DemoBoardroom.axs"
    if not main.exists():
        return
    for name in re.findall(r"DEFINE_MODULE\s+'(\w+)'", main.read_text()):
        assert (ROOT / "netlinx/modules" / f"{name}.axs").exists(), f"missing module {name}"

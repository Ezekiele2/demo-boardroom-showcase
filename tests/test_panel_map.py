"""docs/panel-map.md and netlinx/include/PanelMap.axi must describe the same panel."""

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def axi_constants(text: str) -> dict[str, int]:
    block = re.search(r"DEFINE_CONSTANT(.*?)(?:\n\s*DEFINE_|\Z)", text, re.S)
    assert block, "PanelMap.axi has no DEFINE_CONSTANT section"
    found = {}
    for name, value in re.findall(r"^\s*INTEGER\s+(\w+)\s*=\s*(\d+)\s*;?", block[1], re.M):
        assert name not in found, f"{name} defined twice in PanelMap.axi"
        found[name] = int(value)
    return found


def doc_constants(text: str) -> dict[str, int]:
    found = {}
    for name, value in re.findall(r"^\|\s*`(\w+)`\s*\|[^|]*\|\s*(\d+)\s*\|", text, re.M):
        assert name not in found, f"{name} listed twice in panel-map.md"
        found[name] = int(value)
    return found


def test_panel_map_matches_axi():
    axi = axi_constants((ROOT / "netlinx/include/PanelMap.axi").read_text())
    doc = doc_constants((ROOT / "docs/panel-map.md").read_text(encoding="utf-8"))
    assert axi, "no constants found in PanelMap.axi"
    assert sorted(set(axi) - set(doc)) == [], "in code but not documented"
    assert sorted(set(doc) - set(axi)) == [], "documented but not in code"
    assert axi == doc


def test_no_channel_used_twice():
    axi = axi_constants((ROOT / "netlinx/include/PanelMap.axi").read_text())
    for prefix in ("BTN_", "LVL_", "TXT_"):
        group = {n: v for n, v in axi.items() if n.startswith(prefix) or (prefix == "BTN_" and n.startswith("FB_"))}
        values = list(group.values())
        dupes = {v for v in values if values.count(v) > 1}
        assert not dupes, f"{prefix} numbers used twice: {dupes}"

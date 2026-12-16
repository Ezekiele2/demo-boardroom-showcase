const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { BTN, LVL, TXT } = require("../src/panel-map");

test("matches PanelMap.axi", () => {
  const axi = fs.readFileSync(path.join(__dirname, "../../netlinx/include/PanelMap.axi"), "utf8");
  const expected = { BTN: {}, LVL: {}, TXT: {} };
  for (const [, prefix, name, value] of axi.matchAll(/^\s*INTEGER\s+(BTN|FB|LVL|TXT)_(\w+)\s*=\s*(\d+)/gm)) {
    const group = prefix === "FB" ? "BTN" : prefix;
    expected[group][name] = Number(value);
  }
  assert.ok(Object.keys(expected.BTN).length === 38);
  assert.deepEqual({ BTN, LVL, TXT }, expected);
});

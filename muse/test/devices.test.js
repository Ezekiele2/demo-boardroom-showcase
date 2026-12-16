const test = require("node:test");
const assert = require("node:assert/strict");
const { splitLines, matrix, display, pjlink, qrc, shades } = require("../src/devices");

test("splits and joins chunks", () => {
  assert.deepEqual(splitLines("", "Out1 In2 All\rOu", "\r"), { lines: ["Out1 In2 All"], rest: "Ou" });
  assert.deepEqual(splitLines("Ou", "t2 In0 All\r\r", "\r"), { lines: ["Out2 In0 All"], rest: "" });
  assert.deepEqual(splitLines("", "PWR=ON\r\nPWR=OFF\r", "\r"), { lines: ["PWR=ON", "PWR=OFF"], rest: "" });
  assert.deepEqual(splitLines("", '{"a":1}\0{"b"', "\0"), { lines: ['{"a":1}'], rest: '{"b"' });
});

test("matrix commands and replies", () => {
  assert.equal(matrix.route(2, 1), "2*1!");
  assert.equal(matrix.query(2), "2!");
  assert.deepEqual(matrix.parse("Out2 In3 All", 0), { type: "route", input: 3, output: 2 });
  assert.deepEqual(matrix.parse("4", 1), { type: "route", input: 4, output: 1 });
  assert.deepEqual(matrix.parse("E01", 0), { type: "alive" });
  assert.equal(matrix.parse("4", 0), null);
});

test("display commands and replies", () => {
  assert.equal(display.power(true), "PWR ON");
  assert.equal(display.power(false), "PWR OFF");
  assert.equal(display.query(), "PWR?");
  assert.deepEqual(display.parse("PWR=ON"), { type: "power", on: true });
  assert.deepEqual(display.parse("PWR=OFF"), { type: "power", on: false });
  assert.deepEqual(display.parse("ERR"), { type: "alive" });
  assert.equal(display.parse("junk"), null);
});

test("pjlink commands and replies", () => {
  assert.equal(pjlink.power(true), "%1POWR 1");
  assert.equal(pjlink.power(false), "%1POWR 0");
  assert.equal(pjlink.queryPower(), "%1POWR ?");
  assert.equal(pjlink.queryLamp(), "%1LAMP ?");
  const states = ["off", "on", "cooling", "warming"];
  states.forEach((state, n) => assert.deepEqual(pjlink.parse(`%1POWR=${n}`), { type: "power", state }));
  assert.deepEqual(pjlink.parse("%1POWR=ERR3"), { type: "busy" });
  assert.deepEqual(pjlink.parse("%1POWR=OK"), { type: "ok" });
  assert.deepEqual(pjlink.parse("%1LAMP=1234 1"), { type: "lamp", hours: 1234 });
  assert.deepEqual(pjlink.parse("PJLINK 0"), { type: "alive" });
  assert.deepEqual(pjlink.parse("%1XXXX=ERR1"), { type: "alive" });
  assert.equal(pjlink.parse("hello"), null);
});

test("qrc commands and replies", () => {
  assert.equal(
    qrc.set(7, "ProgramGain", -15),
    '{"jsonrpc":"2.0","id":7,"method":"Control.Set","params":{"Name":"ProgramGain","Value":-15}}',
  );
  assert.equal(qrc.get(8, ["ProgramGain", "MicMute"]), '{"jsonrpc":"2.0","id":8,"method":"Control.Get","params":["ProgramGain","MicMute"]}');
  assert.equal(qrc.snapshot(9, 2), '{"jsonrpc":"2.0","id":9,"method":"Snapshot.Load","params":{"Name":"Presets","Bank":2}}');
  assert.equal(qrc.noop(10), '{"jsonrpc":"2.0","id":10,"method":"NoOp","params":{}}');
  const reply = '{"jsonrpc":"2.0","id":8,"result":[{"Name":"ProgramGain","Value":-30},{"Name":"ProgramMute","Value":0},{"Name":"MicMute","Value":1}]}';
  assert.deepEqual(qrc.parse(reply), { type: "controls", values: { ProgramGain: -30, ProgramMute: 0, MicMute: 1 } });
  assert.deepEqual(qrc.parse('{"jsonrpc":"2.0","id":1,"result":true}'), { type: "alive" });
  assert.deepEqual(qrc.parse('{"jsonrpc":"2.0","id":1,"error":{"code":8}}'), { type: "alive" });
  assert.equal(qrc.parse("{not json"), null);
});

test("shade commands and replies", () => {
  assert.equal(shades.move("UP"), "SHADE UP");
  assert.equal(shades.query(), "SHADE?");
  assert.deepEqual(shades.parse("SHADE=DOWN"), { type: "shade", state: "DOWN" });
  assert.deepEqual(shades.parse("ERR"), { type: "alive" });
  assert.equal(shades.parse("junk"), null);
});

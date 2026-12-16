const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const { buildFlow } = require("../build-flow");

const flow = buildFlow();
const byName = (name) => flow.find((n) => n.name === name);
const CORE_TYPES = ["tab", "tcp request", "function", "inject", "link in", "link out", "comment", "debug"];

// Run a function node's code roughly the way Node-RED does: inside a bare vm
// context that only has the sandbox objects, not Node's own globals.
function runFunctionNode(node, msg, store) {
  const ctx = (bag) => ({ get: (k) => bag[k], set: (k, v) => { bag[k] = v; } });
  const sandbox = {
    msg,
    node: { warn() {}, error(e) { throw new Error(e); } },
    context: ctx(store.node),
    flow: ctx(store.flow),
    global: ctx({}),
    env: { get: () => undefined },
  };
  const result = vm.runInNewContext(`(function () {\n${node.func}\n})()`, sandbox);
  return JSON.parse(JSON.stringify(result)); // objects from another vm context fail strict equality
}

test("flows.json is up to date", () => {
  const file = JSON.parse(fs.readFileSync(path.join(__dirname, "../flows.json"), "utf8"));
  assert.deepEqual(file, JSON.parse(JSON.stringify(flow)));
});

test("all wires resolve", () => {
  const ids = new Set(flow.map((n) => n.id));
  assert.equal(ids.size, flow.length, "duplicate node id");
  for (const node of flow) {
    if (node.type !== "tab") assert.ok(ids.has(node.z), `${node.name} not on the tab`);
    for (const output of node.wires || []) for (const target of output) assert.ok(ids.has(target), `${node.name} -> ${target}`);
    if (node.type === "function") assert.equal(node.wires.length, node.outputs, `${node.name} outputs`);
  }
});

test("function code compiles", () => {
  for (const node of flow.filter((n) => n.type === "function")) {
    assert.doesNotThrow(() => new vm.Script(`(function () {\n${node.func}\n})`), node.name);
  }
});

test("only core node types", () => {
  for (const node of flow) assert.ok(CORE_TYPES.includes(node.type), node.type);
});

test("named links exist", () => {
  const links = flow.filter((n) => n.type === "link in" || n.type === "link out").map((n) => n.name).sort();
  assert.deepEqual(links, ["MUSE panel in", "MUSE panel out", "MUSE relays"]);
});

test("device ports", () => {
  const sockets = flow.filter((n) => n.type === "tcp request");
  assert.deepEqual(sockets.map((n) => Number(n.port)).sort((a, b) => a - b), [1710, 4352, 23001, 23002, 23003]);
  for (const s of sockets) {
    assert.equal(s.server, "192.168.50.10");
    assert.equal(s.out, "sit");
  }
});

test("room glue runs", () => {
  const store = { node: {}, flow: {} };
  const outs = runFunctionNode(byName("room"), { topic: "panel", payload: { type: "button", channel: 1, pressed: true } }, store);
  assert.equal(outs.length, 8);
  assert.ok(outs[2].some((m) => m.payload === "%1POWR 1"));
  assert.ok(outs[6].some((m) => m.payload.relay === 4 && m.payload.closed === true));
  assert.equal(store.flow.room.mode, "present");
  const tx = runFunctionNode(byName("projector tx"), { payload: "%1POWR 1" }, { node: {}, flow: {} });
  assert.equal(tx.payload, "%1POWR 1\r");
});

test("rx glue splits chunks into device events", () => {
  const store = { node: {}, flow: {} };
  const first = runFunctionNode(byName("projector rx"), { payload: "PJLINK 0\r%1POWR=" }, store);
  assert.deepEqual(first[0].map((m) => m.payload.event), [{ type: "alive" }]);
  const second = runFunctionNode(byName("projector rx"), { payload: "1\r" }, store);
  assert.deepEqual(second[0][0].payload, { type: "device", device: "projector", event: { type: "power", state: "on" } });
});

test("matrix rx matches bare replies to the queried output", () => {
  const store = { node: {}, flow: {} };
  runFunctionNode(byName("matrix tx"), { payload: "1!" }, store);
  runFunctionNode(byName("matrix tx"), { payload: "2!" }, store);
  const out = runFunctionNode(byName("matrix rx"), { payload: "3\r0\r" }, store);
  assert.deepEqual(out[0].map((m) => m.payload.event), [
    { type: "route", input: 3, output: 1 },
    { type: "route", input: 0, output: 2 },
  ]);
});

test("tick drives the room clock", () => {
  const store = { node: {}, flow: {} };
  const outs = runFunctionNode(byName("room"), { topic: "tick", payload: Date.now() }, store);
  assert.ok(outs[5].some((m) => m.payload.kind === "text" && m.payload.address === 4));
});

test("link nodes show their names in the editor", () => {
  for (const node of flow.filter((n) => n.type.startsWith("link"))) assert.equal(node.l, true, node.name);
});

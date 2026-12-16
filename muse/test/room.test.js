const test = require("node:test");
const assert = require("node:assert/strict");
const { createRoom, step } = require("../src/room");

const T0 = new Date(2026, 11, 16, 9, 0, 0).getTime();
const press = (channel) => ({ type: "button", channel, pressed: true });
const release = (channel) => ({ type: "button", channel, pressed: false });
const device = (name, event) => ({ type: "device", device: name, event });
const tick = (ms) => ({ type: "tick", now: new Date(ms) });

// Run events in order; return the final state and every action produced.
function run(events, state = createRoom()) {
  const actions = [];
  for (const event of events) {
    const result = step(state, event);
    state = result.state;
    actions.push(...result.actions);
  }
  return { state, actions };
}
const sent = (actions, to) => actions.filter((a) => a.to === to).map((a) => a.command);
const has = (actions, shape) => actions.some((a) => Object.entries(shape).every(([k, v]) => a[k] === v));

test("step does not change the state it is given", () => {
  const state = createRoom();
  const before = JSON.stringify(state);
  step(state, press(1));
  assert.equal(JSON.stringify(state), before);
});

test("presentation", () => {
  const { actions } = run([press(1)]);
  assert.deepEqual(sent(actions, "projector"), ["%1POWR 1"]);
  assert.ok(has(actions, { to: "relay", relay: 4, kind: "set", closed: true }));
  assert.ok(has(actions, { to: "relay", relay: 2, kind: "pulse", ms: 1000 }));
  assert.deepEqual(sent(actions, "matrix"), ["2*2!"]);
  assert.ok(has(actions, { to: "panel", kind: "popup", name: "_Sources", show: true }));
  assert.ok(has(actions, { to: "panel", kind: "channel", channel: 1, on: true }));
});

test("video call", () => {
  const { actions } = run([press(2)]);
  assert.deepEqual(sent(actions, "display"), ["PWR ON"]);
  assert.deepEqual(sent(actions, "matrix"), ["5*1!"]);
  assert.ok(sent(actions, "dsp").some((c) => c.includes('"Name":"MicMute","Value":0')));
  assert.ok(has(actions, { to: "relay", relay: 3, kind: "pulse" }));
});

test("system off asks first", () => {
  const { actions } = run([press(3)]);
  assert.deepEqual(actions, [{ to: "panel", kind: "popup", name: "_ConfirmOff", show: true }]);
  const no = run([press(5)]).actions;
  assert.ok(has(no, { to: "panel", kind: "popup", name: "_ConfirmOff", show: false }));
});

test("confirm yes with projector on", () => {
  let { state, actions } = run([tick(T0), press(1), device("projector", { type: "power", state: "on" }), press(4)]);
  assert.deepEqual(sent(actions, "display").slice(-1), ["PWR OFF"]);
  assert.deepEqual(sent(actions, "projector").slice(-1), ["%1POWR 0"]);
  assert.deepEqual(sent(actions, "matrix").slice(-2), ["0*1!", "0*2!"]);
  assert.ok(has(actions, { to: "relay", relay: 4, kind: "set", closed: false }));
  assert.ok(has(actions, { to: "relay", relay: 1, kind: "pulse" }));
  assert.ok(has(actions, { to: "panel", kind: "popup", name: "_Countdown", show: true }));
  assert.ok(has(actions, { to: "panel", kind: "text", address: 2, text: "20 s" }));
  const ticks = Array.from({ length: 20 }, (_, n) => tick(T0 + (n + 1) * 1000));
  ({ state, actions } = run(ticks, state));
  assert.ok(has(actions, { to: "panel", kind: "popup", name: "_Countdown", show: false }));
  assert.equal(state.mode, "off");
});

test("projector busy", () => {
  const { actions } = run([press(1), device("projector", { type: "busy" })]);
  const status = actions.filter((a) => a.kind === "text" && a.address === 1).pop();
  assert.match(status.text, /cooling/);
});

test("route feedback from device", () => {
  let { state, actions } = run([press(2), press(12), press(21)]);
  assert.deepEqual(sent(actions, "matrix").slice(-1), ["2*1!"]);
  assert.ok(!has(actions, { kind: "channel", channel: 21, on: true }));
  ({ actions } = run([device("matrix", { type: "route", input: 2, output: 1 })], state));
  assert.ok(has(actions, { kind: "channel", channel: 21, on: true }));
});

test("volume clamps", () => {
  let { state, actions } = run([device("dsp", { type: "controls", values: { ProgramGain: -60 } }), press(32)]);
  assert.deepEqual(sent(actions, "dsp"), []);
  ({ state, actions } = run([device("dsp", { type: "controls", values: { ProgramGain: 0 } }), press(31)], state));
  assert.deepEqual(sent(actions, "dsp"), []);
  ({ actions } = run([device("dsp", { type: "controls", values: { ProgramGain: -30 } })], state));
  assert.ok(has(actions, { to: "panel", kind: "level", level: 1, value: 128 }));
});

test("volume ramps while held", () => {
  let { state, actions } = run([device("dsp", { type: "controls", values: { ProgramGain: -20 } }), press(31), { type: "ramp" }, { type: "ramp" }]);
  assert.equal(sent(actions, "dsp").filter((c) => c.includes("Control.Set") && c.includes("ProgramGain")).length, 3);
  ({ actions } = run([release(31), { type: "ramp" }], state));
  assert.deepEqual(sent(actions, "dsp"), []);
});

test("blinds", () => {
  assert.deepEqual(sent(run([press(51)]).actions, "shades"), ["SHADE UP"]);
  assert.deepEqual(sent(run([press(52)]).actions, "shades"), ["SHADE DOWN"]);
  assert.deepEqual(sent(run([press(53)]).actions, "shades"), ["SHADE STOP"]);
});

test("tech pin", () => {
  assert.ok(has(run([press(90)]).actions, { to: "panel", kind: "keypad" }));
  assert.ok(has(run([{ type: "keypad", text: "1988" }]).actions, { kind: "popup", name: "_Tech", show: true }));
  assert.ok(has(run([{ type: "keypad", text: "1234" }]).actions, { kind: "text", address: 1, text: "Wrong PIN" }));
  assert.deepEqual(run([{ type: "keypad", text: "ABORT" }]).actions, []);
});

test("auto-off cancel", () => {
  const tenPm = new Date(2026, 11, 16, 22, 0, 0).getTime();
  let { state, actions } = run([press(1), tick(tenPm)]);
  assert.ok(has(actions, { kind: "popup", name: "_Countdown", show: true }));
  assert.ok(has(actions, { kind: "text", address: 2, text: "300 s" }));
  const warned = state;
  ({ state, actions } = run([press(41)], warned));
  assert.ok(has(actions, { kind: "popup", name: "_Countdown", show: false }));
  assert.equal(state.mode, "present");
  const ticks = Array.from({ length: 300 }, (_, n) => tick(tenPm + (n + 1) * 1000));
  ({ state, actions } = run(ticks, warned));
  assert.equal(state.mode, "off");
  assert.ok(sent(actions, "projector").includes("%1POWR 0"));
});

test("touch during cool-down does not cancel it", () => {
  let { state } = run([press(1), device("projector", { type: "power", state: "on" }), press(4)]);
  const { state: after } = run([press(41)], state);
  assert.equal(after.countdown, state.countdown);
});

test("offline", () => {
  const others = ["display", "projector", "dsp", "shades"];
  const events = [tick(T0), device("matrix", { type: "alive" })];
  for (let s = 1; s <= 31; s++) {
    for (const name of others) events.push(device(name, { type: "alive" }));
    events.push(tick(T0 + s * 1000));
  }
  const { actions } = run(events);
  const offline = actions.filter((a) => a.kind === "text" && a.address === 4).pop();
  assert.equal(offline.text, "Offline: Matrix");
  const fb = actions.filter((a) => a.kind === "channel" && a.channel === 101).pop();
  assert.equal(fb.on, false);
});

test("dsp changes are read back at once", () => {
  for (const channel of [31, 33, 34]) {
    const { actions } = run([device("dsp", { type: "controls", values: { ProgramGain: -20 } }), press(channel)]);
    const dsp = sent(actions, "dsp");
    assert.ok(dsp.at(-1).includes('"method":"Control.Get"'), `button ${channel}: ${dsp}`);
  }
});

test("projector state is read back after OK", () => {
  const { actions } = run([press(1), device("projector", { type: "ok" })]);
  assert.deepEqual(sent(actions, "projector"), ["%1POWR 1", "%1POWR ?"]);
});

// Demo Boardroom (MUSE / Node-RED): device protocol code.
// Pure functions: commands are returned without their delimiter, and parse()
// turns one complete reply into an event for the room logic (or null).
// Protocols: docs/protocols.md. No requires, so this file can be inlined
// into a Node-RED function node.

function splitLines(buffer, chunk, delim) {
  const parts = (buffer + chunk).split(delim);
  const rest = parts.pop();
  const lines = parts.map((line) => line.replace(/^\n+|\n+$/g, "")).filter((line) => line.length > 0);
  return { lines, rest };
}

const ALIVE = { type: "alive" };

// 5x2 HDMI matrix, Extron SIS-style.
const matrix = {
  route: (input, output) => `${input}*${output}!`,
  query: (output) => `${output}!`,
  // queriedOutput: the output we last asked about with query(), 0 if none.
  parse(line, queriedOutput) {
    const tie = /^Out(\d+) In(\d+)/.exec(line);
    if (tie) return { type: "route", input: Number(tie[2]), output: Number(tie[1]) };
    if (/^E\d+$/.test(line)) return ALIVE;
    if (/^\d+$/.test(line) && queriedOutput) return { type: "route", input: Number(line), output: queriedOutput };
    return null;
  },
};

// 85" display, invented protocol.
const display = {
  power: (on) => (on ? "PWR ON" : "PWR OFF"),
  query: () => "PWR?",
  parse(line) {
    if (line === "PWR=ON") return { type: "power", on: true };
    if (line === "PWR=OFF") return { type: "power", on: false };
    if (line === "ERR") return ALIVE;
    return null;
  },
};

// Projector, PJLink class 1 (no password).
const POWER_STATES = ["off", "on", "cooling", "warming"];
const pjlink = {
  power: (on) => `%1POWR ${on ? 1 : 0}`,
  queryPower: () => "%1POWR ?",
  queryLamp: () => "%1LAMP ?",
  parse(line) {
    if (line.startsWith("PJLINK")) return ALIVE;
    if (line.startsWith("%1POWR=")) {
      const value = line.slice(7);
      if (value === "OK") return { type: "ok" };
      if (value === "ERR3") return { type: "busy" };
      const state = POWER_STATES[Number(value)];
      return /^\d$/.test(value) && state ? { type: "power", state } : ALIVE;
    }
    if (line.startsWith("%1LAMP=")) {
      const hours = parseInt(line.slice(7), 10);
      return Number.isNaN(hours) ? ALIVE : { type: "lamp", hours };
    }
    if (line.startsWith("%1")) return ALIVE;
    return null;
  },
};

// DSP, Q-SYS QRC-style JSON-RPC 2.0.
const rpc = (id, method, params) => JSON.stringify({ jsonrpc: "2.0", id, method, params });
const qrc = {
  set: (id, name, value) => rpc(id, "Control.Set", { Name: name, Value: value }),
  get: (id, names) => rpc(id, "Control.Get", names),
  snapshot: (id, bank) => rpc(id, "Snapshot.Load", { Name: "Presets", Bank: bank }),
  noop: (id) => rpc(id, "NoOp", {}),
  parse(message) {
    let body;
    try {
      body = JSON.parse(message);
    } catch {
      return null;
    }
    if (Array.isArray(body.result)) {
      const values = {};
      for (const control of body.result) values[control.Name] = control.Value;
      return { type: "controls", values };
    }
    return ALIVE;
  },
};

// Shade controller (MUSE version only), invented protocol.
const shades = {
  move: (state) => `SHADE ${state}`,
  query: () => "SHADE?",
  parse(line) {
    const match = /^SHADE=(UP|DOWN|STOP)$/.exec(line);
    if (match) return { type: "shade", state: match[1] };
    if (line === "ERR") return ALIVE;
    return null;
  },
};

module.exports = { splitLines, matrix, display, pjlink, qrc, shades };

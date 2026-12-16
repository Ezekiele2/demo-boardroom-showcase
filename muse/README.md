# Demo Boardroom: MUSE version (Node-RED)

The same fictional boardroom as the NetLinx version, rebuilt as a Node-RED flow for an AMX MUSE controller (MU-2300). It uses the same panel map and the same emulator.

## How it is built

The flow is generated, so the logic can be tested like normal code:

```
src/devices.js     commands and reply parsing for the matrix, display, projector (PJLink), DSP (QRC) and shades
src/room.js        room logic as a pure state machine: step(state, event) -> { state, actions }
src/panel-map.js   panel channel numbers (a test checks them against PanelMap.axi)
build-flow.js      writes flows.json, inlining src/ into the function nodes
flows.json         the flow to import
test/              node --test suites, including the flow's own function code run in a sandbox
```

Edit `src/`, then run `node build-flow.js`. A test fails if `flows.json` is out of date.

## The flow

- One **tcp request** node per device, kept open, pointing at the emulator. Each socket is paired with an **rx** function that splits replies into device events, and a **tx** function that adds the delimiter.
- A **room** function holds the room state in flow context and sends commands to the devices, the panel and the relays.
- Injects: a 1 s clock (countdowns, auto-off, offline checks), a 200 ms volume ramp, and a 10 s device poll.
- Three link nodes connect the room to the MUSE controller's own panel and relay nodes:

| Link node | Message `payload` |
|---|---|
| `MUSE panel in` (send to it) | `{type:"button", channel, pressed}` or `{type:"keypad", text}` |
| `MUSE panel out` (receive) | `{kind:"channel", channel, on}`, `{kind:"text", address, text}`, `{kind:"level", level, value}` (0-255), `{kind:"popup", name, show}`, `{kind:"keypad", prompt}` |
| `MUSE relays` (receive) | `{relay, kind:"pulse", ms:1000}` or `{relay:4, kind:"set", closed}` |

Only core Node-RED nodes are used. The MUSE panel and relay nodes plug in at those three links, so the flow doesn't depend on any particular palette version.

## Relays (MU-2300 has 4)

| Relay | Use |
|---|---|
| 1-3 | Lighting scenes 1-3 (1 s pulse) |
| 4 | Projector screen, maintained contact: closed = down, open = up |

The blinds use the shade controller (TCP 23003) instead of relays. See [`docs/protocols.md`](../docs/protocols.md).

## Running it

1. Start the emulator on a laptop: `python -m emulator --host 0.0.0.0`.
2. Build the flow for that laptop's address: `node build-flow.js 192.168.50.10`.
3. In Node-RED: Menu → Import → select `flows.json` → Import, then Deploy.
4. Wire the MUSE panel and relay nodes to the three link nodes.

`tcp request` is set to keep its connection open (`out: "sit"`, "Keep connection open" in the editor), based on the Node-RED core node documentation.

## Tests

```
cd muse
node --test
```

Node.js 22, no npm packages needed.

## Status

- Unit and flow tests: passing (`node --test`)
- Imported into Node-RED: **yes**: Node-RED 4.1.18 on a PC, against the emulator. A full session (Presentation, routing, volume ramp, mic mute, blinds, System off with cool-down) produced the expected device commands and panel/relay messages.
- Run with the MUSE panel and relay nodes attached: **pending**
- Run on a MU-2300: **pending**

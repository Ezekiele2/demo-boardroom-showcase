# Device protocols

The four controlled devices and the exact commands the NetLinx modules send. The emulator (`python -m emulator`) answers the same commands, so the program can run without the room's hardware.

| Device | Real-room link | Emulator port | Framing |
|---|---|---|---|
| 5×2 HDMI matrix | RS-232, 9600 8N1 | TCP 23001 | ASCII, ends with CR |
| 85" display | RS-232, 9600 8N1 | TCP 23002 | ASCII, ends with CR |
| Projector | TCP 4352 | TCP 4352 | PJLink class 1, ends with CR |
| DSP | TCP 1710 | TCP 1710 | JSON-RPC 2.0, ends with NUL (0x00) |
| Shade controller (MUSE version) | TCP 23003 | TCP 23003 | ASCII, ends with CR |

## Matrix (Extron SIS-style)

Inputs: 1 Room PC, 2 Table HDMI 1, 3 Table HDMI 2, 4 Wireless presenter, 5 Video-call codec. Outputs: 1 Display, 2 Projector.

| Send | Reply | Meaning |
|---|---|---|
| `2*1!` | `Out1 In2 All` | route input 2 to output 1 |
| `0*2!` | `Out2 In0 All` | clear output 2 |
| `1!` | `2` | which input is on output 1 |
| `6*1!` | `E01` | input or output out of range |
| anything else | `E10` | unknown command |

## Display (protocol invented for this demo)

| Send | Reply |
|---|---|
| `PWR ON` | `PWR=ON` |
| `PWR OFF` | `PWR=OFF` |
| `PWR?` | `PWR=ON` or `PWR=OFF` |
| anything else | `ERR` |

## Projector (PJLink class 1, no password)

On connect the projector sends `PJLINK 0` (no authentication).

| Send | Reply |
|---|---|
| `%1POWR 1` | `%1POWR=OK`; `%1POWR=ERR3` while cooling |
| `%1POWR 0` | `%1POWR=OK`; `%1POWR=ERR3` while cooling |
| `%1POWR ?` | `%1POWR=0` off, `=1` on, `=2` cooling, `=3` warming |
| `%1LAMP ?` | `%1LAMP=<hours> <1 lit / 0 off>` |
| other `%1` command | `%1XXXX=ERR1` |

Warm-up is 10 s and cool-down 20 s in the emulator (`--speed 5` makes them 2 s and 4 s).

## DSP (Q-SYS QRC style)

Controls: `ProgramGain` (dB, -100 to 10, clamped), `ProgramMute` (0/1), `MicMute` (0/1). Presets: bank 1-4.

```json
{"jsonrpc":"2.0","id":1,"method":"Control.Set","params":{"Name":"ProgramGain","Value":-15}}
{"jsonrpc":"2.0","id":1,"result":true}

{"jsonrpc":"2.0","id":2,"method":"Control.Get","params":["ProgramGain","ProgramMute","MicMute"]}
{"jsonrpc":"2.0","id":2,"result":[{"Name":"ProgramGain","Value":-15},{"Name":"ProgramMute","Value":0},{"Name":"MicMute","Value":1}]}

{"jsonrpc":"2.0","id":3,"method":"Snapshot.Load","params":{"Name":"Presets","Bank":2}}
{"jsonrpc":"2.0","id":4,"method":"NoOp","params":{}}
```

Errors: unknown control `{"code":8}`, unknown method `{"code":-32601}`, bad JSON `{"code":-32700}` with `"id":null`.

## Shade controller (MUSE version only; protocol invented for this demo)

TCP 23003, ASCII, ends with CR. The MU-2300 has only 4 relays, so the MUSE version drives the blinds through this controller instead of relays 6-8.

| Send | Reply |
|---|---|
| `SHADE UP` / `SHADE DOWN` / `SHADE STOP` | `SHADE=UP` / `SHADE=DOWN` / `SHADE=STOP` |
| `SHADE?` | current state (`SHADE=STOP` at start) |
| anything else | `ERR` |

## Relays

Controller port 21, pulsed for 1 s. See the relay table in [panel-map.md](panel-map.md#relays-controller-port-21).

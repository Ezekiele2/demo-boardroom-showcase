# Demo Boardroom: AMX NetLinx control program

A complete AMX NetLinx program for a fictional 12-seat boardroom, a Node-RED version of the same room for AMX MUSE, and a Python emulator of every device so the code can be exercised without the hardware.

## Why this repo exists

The control systems I program at work belong to the clients and the integrator, so I can't publish them. This repo is an original room I designed and wrote from scratch to show how I structure AMX code: one module per device, a single panel map, feedback driven by what the devices report, and the small details that matter in a real room (projector cool-down, auto-off, offline warnings, a technician page).

No client code, names, addresses, panel files or photos are used here. The room, its IP addresses (`192.168.50.x`) and the display protocol are made up.

## The room

| Equipment | Link | Driven by |
|---|---|---|
| AMX NX-3200 controller | n/a | `DemoBoardroom.axs` |
| 10" touch panel | `10001:1` | panel map in [`docs/panel-map.md`](docs/panel-map.md) |
| 5×2 HDMI matrix (Extron SIS-style) | RS-232 port 1 | `Matrix_Comm.axs` |
| 85" display | RS-232 port 2 | `Display_Comm.axs` |
| Projector (PJLink class 1) | IP, TCP 4352 | `PJLink_Comm.axs` |
| DSP (Q-SYS QRC-style JSON-RPC) | IP, TCP 1710 | `QRC_Comm.axs` |
| Lighting (3 scenes), screen, blinds | relays 1–8, port 21 | `DemoBoardroom.axs` |

Sources: Room PC, two table HDMI inputs, a wireless presenter and a video-call codec.

![System diagram](docs/system-diagram.svg)

## What the program does

- **Presentation:** projector on, screen down, presentation lighting, last table source to the projector.
- **Video call:** display on, codec to the display, microphones unmuted, video-call lighting.
- **System off:** asks to confirm, then shuts everything down, raises the screen and shows the projector's cool-down countdown.
- **Source → destination routing:** pick a source, then the display, the projector or both. The buttons light from what the matrix reports back, not from what was pressed.
- **Audio:** volume ramps while a button is held (1 dB per 200 ms) with a bargraph; program and microphone mute with feedback from the DSP.
- **Technician page:** behind a PIN (`1988` in this demo), shows which devices are online, the projector lamp hours, and a test button for every relay.
- **Auto-off at 22:00:** a 5-minute warning on the panel; any touch cancels it.
- **Offline handling:** every module polls its device every 10 s, marks it offline after 3 missed replies, reconnects with back-off (2, 4, 8, 30 s), and the panel names any offline device.

Device protocols are documented in [`docs/protocols.md`](docs/protocols.md).

## Layout

```
netlinx/
  DemoBoardroom.axs        main program: modes, panel events, feedback
  include/Boardroom.axi    devices, addresses, room constants
  include/PanelMap.axi     every button, level and text address
  modules/*_Comm.axs       one module per device, same API style
emulator/                  Python fake devices (stdlib only)
tests/                     emulator tests + checks on the NetLinx source
docs/                      protocols, panel map, system diagram
muse/                      the same room as a Node-RED flow for AMX MUSE (see muse/README.md)
```

## Panel

Panel screenshots: _coming soon (designed in TPDesign4)._

## Running it against the emulator

The emulator answers the same commands as the real devices, on one laptop:

```
python -m emulator --host 0.0.0.0            # all four devices
python -m emulator --host 0.0.0.0 --speed 5  # 5x faster projector warm-up/cool-down
```

1. In `netlinx/include/Boardroom.axi`, keep `#DEFINE EMULATOR` and set `EMU_HOST` to the laptop's IP address.
2. Compile and load to the controller. With `EMULATOR` defined, the matrix and display are reached over IP instead of RS-232.
3. Comment out `#DEFINE EMULATOR` for the real room.

Tests (Python 3.11+, `pip install pytest`):

```
python -m pytest -q
```

The tests cover the emulator and check that the panel map document and `PanelMap.axi` agree. They also run static checks on the NetLinx source (balanced brackets, local variable placement, module names). They are not a substitute for the NetLinx compiler.

The MUSE version has its own tests (Node.js 22, no packages):

```
cd muse
node --test
```

## Status

- Compiled in NetLinx Studio: **pending**
- Run on a controller: **pending**
- MUSE version: a Node-RED flow in [`muse/`](muse/README.md). Tests pass and it runs in Node-RED 4.1 against the emulator; not yet run on a MU-2300.

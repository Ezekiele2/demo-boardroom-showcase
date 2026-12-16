# Panel map

The touch panel is `dvTP = 10001:1:0` (port 1). Every button, level and text field the program uses is listed here, with the constant name from [`netlinx/include/PanelMap.axi`](../netlinx/include/PanelMap.axi). A test (`tests/test_panel_map.py`) fails if this table and the code disagree, so the panel designer can build from this page alone.

## Pages and popups

| Name | Kind | Shown when |
|---|---|---|
| `Main` | page | always (the only page) |
| `_Sources` | popup | room is on |
| `_ConfirmOff` | popup | System off is pressed |
| `_Countdown` | popup | projector cooling, or auto-off warning |
| `_Tech` | popup | correct PIN entered |

The PIN keypad is the panel's built-in keypad (`@AKP`), so it needs no design.

## Buttons, feedback, levels and text

Channel feedback always reflects what the device reports, not the last button press.

| Constant | Type | No. | Page | Function |
|---|---|---|---|---|
| `BTN_MODE_PRESENT` | channel | 1 | Main | Presentation mode; lit while active |
| `BTN_MODE_VC` | channel | 2 | Main | Video call mode; lit while active |
| `BTN_MODE_OFF` | channel | 3 | Main | System off (asks to confirm) |
| `BTN_CONFIRM_YES` | channel | 4 | _ConfirmOff | Yes, shut down |
| `BTN_CONFIRM_NO` | channel | 5 | _ConfirmOff | No, keep the room on |
| `BTN_SRC_PC` | channel | 11 | _Sources | Room PC (matrix input 1) |
| `BTN_SRC_HDMI1` | channel | 12 | _Sources | Table HDMI 1 (input 2) |
| `BTN_SRC_HDMI2` | channel | 13 | _Sources | Table HDMI 2 (input 3) |
| `BTN_SRC_WIRELESS` | channel | 14 | _Sources | Wireless presenter (input 4) |
| `BTN_SRC_CODEC` | channel | 15 | _Sources | Video-call codec (input 5) |
| `BTN_DEST_DISPLAY` | channel | 21 | _Sources | Send selected source to the display (output 1) |
| `BTN_DEST_PROJ` | channel | 22 | _Sources | Send selected source to the projector (output 2) |
| `BTN_DEST_BOTH` | channel | 23 | _Sources | Send selected source to both |
| `BTN_VOL_UP` | channel | 31 | Main | Volume up; hold to ramp |
| `BTN_VOL_DN` | channel | 32 | Main | Volume down; hold to ramp |
| `BTN_PGM_MUTE` | channel | 33 | Main | Program audio mute; lit while muted |
| `BTN_MIC_MUTE` | channel | 34 | Main | Microphone mute; lit (red) while muted |
| `BTN_LIGHT_1` | channel | 41 | Main | Lighting scene 1, Full (relay 1) |
| `BTN_LIGHT_2` | channel | 42 | Main | Lighting scene 2, Presentation (relay 2) |
| `BTN_LIGHT_3` | channel | 43 | Main | Lighting scene 3, Video call (relay 3) |
| `BTN_BLIND_UP` | channel | 51 | Main | Blinds up (relay 6) |
| `BTN_BLIND_DN` | channel | 52 | Main | Blinds down (relay 7) |
| `BTN_BLIND_STOP` | channel | 53 | Main | Blinds stop (relay 8) |
| `BTN_SCREEN_UP` | channel | 61 | Main | Projector screen up (relay 4) |
| `BTN_SCREEN_DN` | channel | 62 | Main | Projector screen down (relay 5) |
| `BTN_TECH` | channel | 90 | Main | Opens the PIN keypad (hidden corner button) |
| `FB_ONLINE_MATRIX` | channel | 101 | _Tech | Matrix online (feedback only) |
| `FB_ONLINE_DISPLAY` | channel | 102 | _Tech | Display online (feedback only) |
| `FB_ONLINE_PROJ` | channel | 103 | _Tech | Projector online (feedback only) |
| `FB_ONLINE_DSP` | channel | 104 | _Tech | DSP online (feedback only) |
| `BTN_RELAY_TEST_1` | channel | 111 | _Tech | Pulse relay 1 |
| `BTN_RELAY_TEST_2` | channel | 112 | _Tech | Pulse relay 2 |
| `BTN_RELAY_TEST_3` | channel | 113 | _Tech | Pulse relay 3 |
| `BTN_RELAY_TEST_4` | channel | 114 | _Tech | Pulse relay 4 |
| `BTN_RELAY_TEST_5` | channel | 115 | _Tech | Pulse relay 5 |
| `BTN_RELAY_TEST_6` | channel | 116 | _Tech | Pulse relay 6 |
| `BTN_RELAY_TEST_7` | channel | 117 | _Tech | Pulse relay 7 |
| `BTN_RELAY_TEST_8` | channel | 118 | _Tech | Pulse relay 8 |
| `LVL_PGM_VOL` | level | 1 | Main | Program volume bargraph, 0-255 |
| `TXT_STATUS` | address | 1 | Main | Status line ("Warming up...", "Ready") |
| `TXT_COUNTDOWN` | address | 2 | _Countdown | Seconds left (cool-down or auto-off) |
| `TXT_LAMP` | address | 3 | _Tech | Projector lamp hours |
| `TXT_OFFLINE` | address | 4 | Main | Names of offline devices; empty when all are online |

## Relays (controller port 21)

| Relay | Use |
|---|---|
| 1 | Lighting scene 1 (Full) |
| 2 | Lighting scene 2 (Presentation) |
| 3 | Lighting scene 3 (Video call) |
| 4 | Screen up |
| 5 | Screen down |
| 6 | Blinds up |
| 7 | Blinds down |
| 8 | Blinds stop |

## Relays (MU-2300, MUSE version)

The MUSE controller has 4 relays, so the blinds move to a shade controller (buttons 51-53 send `SHADE UP/DOWN/STOP`, see [protocols.md](protocols.md)).

| Relay | Use |
|---|---|
| 1 | Lighting scene 1 (Full), 1 s pulse |
| 2 | Lighting scene 2 (Presentation), 1 s pulse |
| 3 | Lighting scene 3 (Video call), 1 s pulse |
| 4 | Screen, held: closed = down, open = up |

Relay test buttons 115-118 do nothing on the MUSE version.

PROGRAM_NAME='PanelMap'
(***********************************************************)
(*  Demo Boardroom - touch panel map                       *)
(*  Every button channel, level and text address the       *)
(*  program uses. docs/panel-map.md lists the same values; *)
(*  tests/test_panel_map.py fails if the two disagree.     *)
(***********************************************************)

DEFINE_CONSTANT

// Room modes
INTEGER BTN_MODE_PRESENT     = 1
INTEGER BTN_MODE_VC          = 2
INTEGER BTN_MODE_OFF         = 3
INTEGER BTN_CONFIRM_YES      = 4
INTEGER BTN_CONFIRM_NO       = 5

// Sources (matrix inputs 1-5)
INTEGER BTN_SRC_PC           = 11
INTEGER BTN_SRC_HDMI1        = 12
INTEGER BTN_SRC_HDMI2        = 13
INTEGER BTN_SRC_WIRELESS     = 14
INTEGER BTN_SRC_CODEC        = 15

// Destinations (matrix outputs)
INTEGER BTN_DEST_DISPLAY     = 21
INTEGER BTN_DEST_PROJ        = 22
INTEGER BTN_DEST_BOTH        = 23

// Audio
INTEGER BTN_VOL_UP           = 31
INTEGER BTN_VOL_DN           = 32
INTEGER BTN_PGM_MUTE         = 33
INTEGER BTN_MIC_MUTE         = 34

// Lighting scenes (relays 1-3)
INTEGER BTN_LIGHT_1          = 41
INTEGER BTN_LIGHT_2          = 42
INTEGER BTN_LIGHT_3          = 43

// Blinds (relays 6-8)
INTEGER BTN_BLIND_UP         = 51
INTEGER BTN_BLIND_DN         = 52
INTEGER BTN_BLIND_STOP       = 53

// Projector screen (relays 4-5)
INTEGER BTN_SCREEN_UP        = 61
INTEGER BTN_SCREEN_DN        = 62

// Technician
INTEGER BTN_TECH             = 90
INTEGER FB_ONLINE_MATRIX     = 101
INTEGER FB_ONLINE_DISPLAY    = 102
INTEGER FB_ONLINE_PROJ       = 103
INTEGER FB_ONLINE_DSP        = 104
INTEGER BTN_RELAY_TEST_1     = 111
INTEGER BTN_RELAY_TEST_2     = 112
INTEGER BTN_RELAY_TEST_3     = 113
INTEGER BTN_RELAY_TEST_4     = 114
INTEGER BTN_RELAY_TEST_5     = 115
INTEGER BTN_RELAY_TEST_6     = 116
INTEGER BTN_RELAY_TEST_7     = 117
INTEGER BTN_RELAY_TEST_8     = 118

// Levels
INTEGER LVL_PGM_VOL          = 1

// Text addresses
INTEGER TXT_STATUS           = 1
INTEGER TXT_COUNTDOWN        = 2
INTEGER TXT_LAMP             = 3
INTEGER TXT_OFFLINE          = 4

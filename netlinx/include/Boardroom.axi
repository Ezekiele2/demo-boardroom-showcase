PROGRAM_NAME='Boardroom'
(***********************************************************)
(*  Demo Boardroom - devices, addresses and room constants *)
(*  A fictional 12-seat boardroom. All names and IP        *)
(*  addresses are made up for this demo.                   *)
(***********************************************************)

// Comment this line out to control the real room's serial
// devices instead of the emulator (python -m emulator).
#DEFINE EMULATOR

DEFINE_DEVICE

dvTP        = 10001:1:0     // 10" touch panel
dvRelays    = 5001:21:0     // NX-3200 relay port

#IF_DEFINED EMULATOR
dvMatrix    = 0:3:0         // emulator: IP socket instead of RS-232
dvDisplay   = 0:4:0
#ELSE
dvMatrix    = 5001:1:0      // RS-232 port 1
dvDisplay   = 5001:2:0      // RS-232 port 2
#END_IF
dvProjector = 0:5:0         // PJLink over TCP
dvDsp       = 0:6:0         // QRC over TCP

vdvMatrix   = 33001:1:0     // module APIs
vdvDisplay  = 33002:1:0
vdvProjector= 33003:1:0
vdvDsp      = 33004:1:0

DEFINE_CONSTANT

// Laptop running the emulator (EMULATOR builds only)
CHAR EMU_HOST[]     = '192.168.50.10'

// Real room addresses (fictional lab range)
CHAR PROJ_IP[]      = '192.168.50.21'
CHAR DSP_IP[]       = '192.168.50.22'

// Module feedback channels (same on every device module)
INTEGER CH_ONLINE   = 251
INTEGER CH_WARMING  = 253
INTEGER CH_COOLING  = 254
INTEGER CH_POWER    = 255
// DSP module only
INTEGER CH_PGM_MUTE = 1
INTEGER CH_MIC_MUTE = 2

// Matrix inputs and outputs
INTEGER IN_PC       = 1
INTEGER IN_HDMI1    = 2
INTEGER IN_HDMI2    = 3
INTEGER IN_WIRELESS = 4
INTEGER IN_CODEC    = 5
INTEGER OUT_DISPLAY = 1
INTEGER OUT_PROJ    = 2

// Relays (controller port 21)
INTEGER RLY_LIGHT_1     = 1
INTEGER RLY_LIGHT_2     = 2
INTEGER RLY_LIGHT_3     = 3
INTEGER RLY_SCREEN_UP   = 4
INTEGER RLY_SCREEN_DN   = 5
INTEGER RLY_BLIND_UP    = 6
INTEGER RLY_BLIND_DN    = 7
INTEGER RLY_BLIND_STOP  = 8

// Room behaviour
CHAR    TECH_PIN[]      = '1988'    // demo PIN, documented in the README
INTEGER AUTO_OFF_HOUR   = 22        // 22:00
INTEGER AUTO_OFF_WARN_S = 300       // 5-minute warning
INTEGER COOLDOWN_S      = 20

// Panel pages and popups
CHAR PAGE_MAIN[]        = 'Main'
CHAR POP_SOURCES[]      = '_Sources'
CHAR POP_CONFIRM_OFF[]  = '_ConfirmOff'
CHAR POP_COUNTDOWN[]    = '_Countdown'
CHAR POP_TECH[]         = '_Tech'

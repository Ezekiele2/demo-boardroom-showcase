PROGRAM_NAME='DemoBoardroom'
(***********************************************************)
(*  Demo Boardroom - main program                          *)
(*                                                         *)
(*  A fictional 12-seat boardroom written from scratch to  *)
(*  show how I structure AMX NetLinx code. Room logic and  *)
(*  panel events live here; every device is driven by its  *)
(*  own module behind a virtual device (see modules/).     *)
(*                                                         *)
(*  Panel map:  docs/panel-map.md                          *)
(*  Protocols:  docs/protocols.md                          *)
(***********************************************************)

#INCLUDE 'Boardroom.axi'
#INCLUDE 'PanelMap.axi'

DEFINE_MODULE 'Matrix_Comm' mdlMatrix(vdvMatrix, dvMatrix)
DEFINE_MODULE 'Display_Comm' mdlDisplay(vdvDisplay, dvDisplay)
DEFINE_MODULE 'PJLink_Comm' mdlProjector(vdvProjector, dvProjector)
DEFINE_MODULE 'QRC_Comm' mdlDsp(vdvDsp, dvDsp)

DEFINE_CONSTANT

INTEGER MODE_OFF        = 0
INTEGER MODE_PRESENT    = 1
INTEGER MODE_VC         = 2

INTEGER KIND_NONE       = 0
INTEGER KIND_COOLDOWN   = 1
INTEGER KIND_AUTO_OFF   = 2

LONG TL_FEEDBACK        = 1
LONG TL_CLOCK           = 2

DEFINE_VARIABLE

VOLATILE DEV     vdvAll[]       = {vdvMatrix, vdvDisplay, vdvProjector, vdvDsp}
VOLATILE INTEGER nEmuPorts[]    = {23001, 23002, 4352, 1710}
VOLATILE CHAR    cDevNames[4][10] = {'Matrix', 'Display', 'Projector', 'DSP'}

// Button arrays; the position in each array is the input, output or relay number.
VOLATILE INTEGER nSrcBtns[]     = {BTN_SRC_PC, BTN_SRC_HDMI1, BTN_SRC_HDMI2, BTN_SRC_WIRELESS, BTN_SRC_CODEC}
VOLATILE INTEGER nDestBtns[]    = {BTN_DEST_DISPLAY, BTN_DEST_PROJ, BTN_DEST_BOTH}
VOLATILE INTEGER nLightBtns[]   = {BTN_LIGHT_1, BTN_LIGHT_2, BTN_LIGHT_3}
VOLATILE INTEGER nVolBtns[]     = {BTN_VOL_UP, BTN_VOL_DN}
VOLATILE INTEGER nOnlineFb[]    = {FB_ONLINE_MATRIX, FB_ONLINE_DISPLAY, FB_ONLINE_PROJ, FB_ONLINE_DSP}
VOLATILE INTEGER nRelayTestBtns[] = {BTN_RELAY_TEST_1, BTN_RELAY_TEST_2, BTN_RELAY_TEST_3, BTN_RELAY_TEST_4,
                                     BTN_RELAY_TEST_5, BTN_RELAY_TEST_6, BTN_RELAY_TEST_7, BTN_RELAY_TEST_8}

VOLATILE INTEGER nMode
VOLATILE INTEGER nSelectedSrc   = IN_HDMI1
VOLATILE INTEGER nLastTableSrc  = IN_HDMI1
VOLATILE INTEGER nRoute[2]                  // output -> input, as reported by the matrix
VOLATILE INTEGER nLightScene
VOLATILE INTEGER nCountdown
VOLATILE INTEGER nCountdownKind
VOLATILE INTEGER bAutoOffArmed
VOLATILE CHAR    cLastOffline[60]

VOLATILE LONG    lFeedbackTimes[] = {200}
VOLATILE LONG    lClockTimes[]    = {1000}

(***********************************************************)
(*  Helpers                                                *)
(***********************************************************)

DEFINE_FUNCTION fnText(INTEGER nAddress, CHAR cText[])
{
    SEND_COMMAND dvTP, "'^TXT-', ITOA(nAddress), ',0,', cText"
}

DEFINE_FUNCTION fnPopup(CHAR cName[], INTEGER bShow)
{
    IF (bShow)
        SEND_COMMAND dvTP, "'@PPN-', cName"
    ELSE
        SEND_COMMAND dvTP, "'@PPF-', cName"
}

DEFINE_FUNCTION fnPulse(INTEGER nRelay)
{
    PULSE[dvRelays, nRelay]
}

// Screen motors get a longer 2 s closure.
DEFINE_FUNCTION fnPulseScreen(INTEGER nRelay)
{
    SET_PULSE_TIME(20)
    PULSE[dvRelays, nRelay]
    SET_PULSE_TIME(10)
}

DEFINE_FUNCTION fnLights(INTEGER nScene)
{
    nLightScene = nScene
    fnPulse(nScene)        // scenes 1-3 are relays 1-3
}

DEFINE_FUNCTION fnRoute(INTEGER nIn, INTEGER nOut)
{
    SEND_COMMAND vdvMatrix, "'ROUTE-', ITOA(nIn), ',', ITOA(nOut)"
}

DEFINE_FUNCTION fnConfigure(INTEGER nDevice)
{
    #IF_DEFINED EMULATOR
    SEND_COMMAND vdvAll[nDevice], "'PROPERTY-IP_Address,', EMU_HOST"
    SEND_COMMAND vdvAll[nDevice], "'PROPERTY-Port,', ITOA(nEmuPorts[nDevice])"
    #ELSE
    IF (vdvAll[nDevice] == vdvProjector)
        SEND_COMMAND vdvProjector, "'PROPERTY-IP_Address,', PROJ_IP"
    IF (vdvAll[nDevice] == vdvDsp)
        SEND_COMMAND vdvDsp, "'PROPERTY-IP_Address,', DSP_IP"
    #END_IF
    SEND_COMMAND vdvAll[nDevice], 'REINIT'
}

DEFINE_FUNCTION fnStartCountdown(INTEGER nKind, INTEGER nSeconds)
{
    nCountdownKind = nKind
    nCountdown = nSeconds
    fnText(TXT_COUNTDOWN, "ITOA(nCountdown), ' s'")
    fnPopup(POP_COUNTDOWN, TRUE)
}

DEFINE_FUNCTION fnStopCountdown()
{
    nCountdown = 0
    nCountdownKind = KIND_NONE
    fnPopup(POP_COUNTDOWN, FALSE)
}

(***********************************************************)
(*  Room modes                                             *)
(***********************************************************)

DEFINE_FUNCTION fnPresentation()
{
    nMode = MODE_PRESENT
    SEND_COMMAND vdvProjector, 'POWER-ON'
    fnPulseScreen(RLY_SCREEN_DN)
    fnLights(2)
    nSelectedSrc = nLastTableSrc
    fnRoute(nLastTableSrc, OUT_PROJ)
    fnPopup(POP_SOURCES, TRUE)
    fnText(TXT_STATUS, 'Presentation')
}

DEFINE_FUNCTION fnVideoCall()
{
    nMode = MODE_VC
    SEND_COMMAND vdvDisplay, 'POWER-ON'
    nSelectedSrc = IN_CODEC
    fnRoute(IN_CODEC, OUT_DISPLAY)
    SEND_COMMAND vdvDsp, 'MIC_MUTE-OFF'
    fnLights(3)
    fnPopup(POP_SOURCES, TRUE)
    fnText(TXT_STATUS, 'Video call')
}

DEFINE_FUNCTION fnSystemOff()
{
    STACK_VAR INTEGER bProjectorWasOn

    bProjectorWasOn = [vdvProjector, CH_POWER]
    nMode = MODE_OFF
    SEND_COMMAND vdvDisplay, 'POWER-OFF'
    SEND_COMMAND vdvProjector, 'POWER-OFF'
    SEND_COMMAND vdvDsp, 'MIC_MUTE-ON'
    fnRoute(0, OUT_DISPLAY)
    fnRoute(0, OUT_PROJ)
    fnPulseScreen(RLY_SCREEN_UP)
    fnLights(1)
    fnPopup(POP_SOURCES, FALSE)
    fnPopup(POP_CONFIRM_OFF, FALSE)
    fnStopCountdown()
    IF (bProjectorWasOn)
    {
        fnText(TXT_STATUS, 'Projector cooling down')
        fnStartCountdown(KIND_COOLDOWN, COOLDOWN_S)
    }
    ELSE
    {
        fnText(TXT_STATUS, 'System off')
    }
}

DEFINE_START

SET_PULSE_TIME(10)      // 1 s relay pulses
TIMELINE_CREATE(TL_FEEDBACK, lFeedbackTimes, 1, TIMELINE_RELATIVE, TIMELINE_REPEAT)
TIMELINE_CREATE(TL_CLOCK, lClockTimes, 1, TIMELINE_RELATIVE, TIMELINE_REPEAT)

DEFINE_EVENT

(***********************************************************)
(*  Devices                                                *)
(***********************************************************)

DATA_EVENT[vdvAll]
{
    ONLINE:
    {
        fnConfigure(GET_LAST(vdvAll))
    }
}

DATA_EVENT[vdvMatrix]
{
    STRING:
    {
        STACK_VAR CHAR    cMsg[50]
        STACK_VAR INTEGER nIn
        STACK_VAR INTEGER nOut

        cMsg = DATA.TEXT
        IF (LEFT_STRING(cMsg, 6) == 'ROUTE-')
        {
            REMOVE_STRING(cMsg, '-', 1)
            nIn = ATOI(cMsg)
            REMOVE_STRING(cMsg, ',', 1)
            nOut = ATOI(cMsg)
            IF (nOut >= 1 && nOut <= 2)
                nRoute[nOut] = nIn
        }
    }
}

DATA_EVENT[vdvProjector]
{
    STRING:
    {
        SELECT
        {
            ACTIVE (LEFT_STRING(DATA.TEXT, 5) == 'LAMP-'):
            {
                fnText(TXT_LAMP, "RIGHT_STRING(DATA.TEXT, LENGTH_STRING(DATA.TEXT) - 5), ' h'")
            }
            ACTIVE (DATA.TEXT == 'ERROR-BUSY'):
            {
                fnText(TXT_STATUS, 'Projector is cooling, try again in a moment')
            }
        }
    }
}

CHANNEL_EVENT[vdvProjector, CH_WARMING]
{
    ON:  { fnText(TXT_STATUS, 'Projector warming up...') }
    OFF: { IF (nMode) fnText(TXT_STATUS, 'Ready') }
}

CHANNEL_EVENT[vdvProjector, CH_COOLING]
{
    OFF:
    {
        IF (nCountdownKind == KIND_COOLDOWN)
        {
            fnStopCountdown()
            fnText(TXT_STATUS, 'System off')
        }
    }
}

LEVEL_EVENT[vdvDsp, 1]
{
    SEND_LEVEL dvTP, LVL_PGM_VOL, LEVEL.VALUE
}

(***********************************************************)
(*  Touch panel                                            *)
(***********************************************************)

DATA_EVENT[dvTP]
{
    ONLINE:
    {
        SEND_COMMAND dvTP, "'PAGE-', PAGE_MAIN"
        cLastOffline = '~'      // force the offline text to refresh
    }
    STRING:
    {
        STACK_VAR CHAR cPin[20]

        // Reply from the built-in keypad opened with @AKP
        IF (LEFT_STRING(DATA.TEXT, 5) == 'KEYP-')
        {
            cPin = RIGHT_STRING(DATA.TEXT, LENGTH_STRING(DATA.TEXT) - 5)
            IF (cPin == TECH_PIN)
                fnPopup(POP_TECH, TRUE)
            ELSE IF (cPin != 'ABORT')
                fnText(TXT_STATUS, 'Wrong PIN')
        }
    }
}

// Any touch cancels a pending auto-off.
BUTTON_EVENT[dvTP, 0]
{
    PUSH:
    {
        IF (nCountdownKind == KIND_AUTO_OFF)
        {
            fnStopCountdown()
            fnText(TXT_STATUS, 'Auto-off cancelled')
        }
    }
}

BUTTON_EVENT[dvTP, BTN_MODE_PRESENT]
{
    PUSH: { fnPresentation() }
}

BUTTON_EVENT[dvTP, BTN_MODE_VC]
{
    PUSH: { fnVideoCall() }
}

BUTTON_EVENT[dvTP, BTN_MODE_OFF]
{
    PUSH: { fnPopup(POP_CONFIRM_OFF, TRUE) }
}

BUTTON_EVENT[dvTP, BTN_CONFIRM_YES]
{
    PUSH: { fnSystemOff() }
}

BUTTON_EVENT[dvTP, BTN_CONFIRM_NO]
{
    PUSH: { fnPopup(POP_CONFIRM_OFF, FALSE) }
}

BUTTON_EVENT[dvTP, nSrcBtns]
{
    PUSH:
    {
        nSelectedSrc = GET_LAST(nSrcBtns)
        IF (nSelectedSrc >= IN_HDMI1 && nSelectedSrc <= IN_WIRELESS)
            nLastTableSrc = nSelectedSrc
    }
}

BUTTON_EVENT[dvTP, nDestBtns]
{
    PUSH:
    {
        STACK_VAR INTEGER nDest

        nDest = GET_LAST(nDestBtns)
        IF (nDest == 1 || nDest == 3)
        {
            SEND_COMMAND vdvDisplay, 'POWER-ON'
            fnRoute(nSelectedSrc, OUT_DISPLAY)
        }
        IF (nDest == 2 || nDest == 3)
        {
            SEND_COMMAND vdvProjector, 'POWER-ON'
            fnRoute(nSelectedSrc, OUT_PROJ)
        }
    }
}

BUTTON_EVENT[dvTP, nVolBtns]
{
    PUSH:
    {
        IF (GET_LAST(nVolBtns) == 1)
            SEND_COMMAND vdvDsp, 'VOLUME_UP'
        ELSE
            SEND_COMMAND vdvDsp, 'VOLUME_DN'
    }
    HOLD[2, REPEAT]:
    {
        IF (GET_LAST(nVolBtns) == 1)
            SEND_COMMAND vdvDsp, 'VOLUME_UP'
        ELSE
            SEND_COMMAND vdvDsp, 'VOLUME_DN'
    }
}

BUTTON_EVENT[dvTP, BTN_PGM_MUTE]
{
    PUSH:
    {
        IF ([vdvDsp, CH_PGM_MUTE])
            SEND_COMMAND vdvDsp, 'PGM_MUTE-OFF'
        ELSE
            SEND_COMMAND vdvDsp, 'PGM_MUTE-ON'
    }
}

BUTTON_EVENT[dvTP, BTN_MIC_MUTE]
{
    PUSH:
    {
        IF ([vdvDsp, CH_MIC_MUTE])
            SEND_COMMAND vdvDsp, 'MIC_MUTE-OFF'
        ELSE
            SEND_COMMAND vdvDsp, 'MIC_MUTE-ON'
    }
}

BUTTON_EVENT[dvTP, nLightBtns]
{
    PUSH: { fnLights(GET_LAST(nLightBtns)) }
}

BUTTON_EVENT[dvTP, BTN_BLIND_UP]
{
    PUSH: { fnPulse(RLY_BLIND_UP) }
}

BUTTON_EVENT[dvTP, BTN_BLIND_DN]
{
    PUSH: { fnPulse(RLY_BLIND_DN) }
}

BUTTON_EVENT[dvTP, BTN_BLIND_STOP]
{
    PUSH: { fnPulse(RLY_BLIND_STOP) }
}

BUTTON_EVENT[dvTP, BTN_SCREEN_UP]
{
    PUSH: { fnPulseScreen(RLY_SCREEN_UP) }
}

BUTTON_EVENT[dvTP, BTN_SCREEN_DN]
{
    PUSH: { fnPulseScreen(RLY_SCREEN_DN) }
}

BUTTON_EVENT[dvTP, BTN_TECH]
{
    PUSH: { SEND_COMMAND dvTP, "'@AKP-;Enter technician PIN'" }
}

BUTTON_EVENT[dvTP, nRelayTestBtns]
{
    PUSH: { fnPulse(GET_LAST(nRelayTestBtns)) }
}

(***********************************************************)
(*  Feedback, countdowns and auto-off                      *)
(***********************************************************)

TIMELINE_EVENT[TL_FEEDBACK]
{
    STACK_VAR INTEGER n
    STACK_VAR CHAR    cOffline[60]

    [dvTP, BTN_MODE_PRESENT] = (nMode == MODE_PRESENT)
    [dvTP, BTN_MODE_VC]      = (nMode == MODE_VC)

    FOR (n = 1; n <= LENGTH_ARRAY(nSrcBtns); n++)
        [dvTP, nSrcBtns[n]] = (nSelectedSrc == n)

    // Destination buttons light from what the matrix reports, not from presses.
    [dvTP, BTN_DEST_DISPLAY] = (nRoute[OUT_DISPLAY] == nSelectedSrc)
    [dvTP, BTN_DEST_PROJ]    = (nRoute[OUT_PROJ] == nSelectedSrc)
    [dvTP, BTN_DEST_BOTH]    = (nRoute[OUT_DISPLAY] == nSelectedSrc && nRoute[OUT_PROJ] == nSelectedSrc)

    [dvTP, BTN_PGM_MUTE] = [vdvDsp, CH_PGM_MUTE]
    [dvTP, BTN_MIC_MUTE] = [vdvDsp, CH_MIC_MUTE]

    FOR (n = 1; n <= LENGTH_ARRAY(nLightBtns); n++)
        [dvTP, nLightBtns[n]] = (nLightScene == n)

    cOffline = ''
    FOR (n = 1; n <= LENGTH_ARRAY(vdvAll); n++)
    {
        [dvTP, nOnlineFb[n]] = [vdvAll[n], CH_ONLINE]
        IF (![vdvAll[n], CH_ONLINE])
        {
            IF (LENGTH_STRING(cOffline))
                cOffline = "cOffline, ', '"
            cOffline = "cOffline, cDevNames[n]"
        }
    }
    IF (cOffline != cLastOffline)
    {
        cLastOffline = cOffline
        IF (LENGTH_STRING(cOffline))
            fnText(TXT_OFFLINE, "'Offline: ', cOffline")
        ELSE
            fnText(TXT_OFFLINE, '')
    }
}

TIMELINE_EVENT[TL_CLOCK]
{
    STACK_VAR INTEGER nHour

    // Countdown tick (projector cool-down or auto-off warning)
    IF (nCountdown)
    {
        nCountdown--
        fnText(TXT_COUNTDOWN, "ITOA(nCountdown), ' s'")
        IF (!nCountdown)
        {
            IF (nCountdownKind == KIND_AUTO_OFF)
                fnSystemOff()
            ELSE
                fnStopCountdown()
        }
    }

    // Auto-off: once at 22:00 if the room is still on
    nHour = TYPE_CAST(TIME_TO_HOUR(TIME))
    IF (nHour == AUTO_OFF_HOUR && TIME_TO_MINUTE(TIME) == 0 && !bAutoOffArmed && nMode)
    {
        bAutoOffArmed = TRUE
        fnText(TXT_STATUS, 'Room turns off in 5 minutes. Touch the screen to keep it on.')
        fnStartCountdown(KIND_AUTO_OFF, AUTO_OFF_WARN_S)
    }
    IF (nHour != AUTO_OFF_HOUR)
        bAutoOffArmed = FALSE
}

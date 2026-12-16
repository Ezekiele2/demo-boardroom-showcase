MODULE_NAME='QRC_Comm' (DEV vdvDevice, DEV dvDevice)
(***********************************************************)
(*  DSP driver, Q-SYS QRC-style JSON-RPC over TCP           *)
(*  Messages end with a NUL byte. Protocol: docs/protocols.md*)
(*                                                          *)
(*  Commands to vdvDevice:                                  *)
(*    PROPERTY-IP_Address,<ip>  PROPERTY-Port,<n>  REINIT   *)
(*    VOLUME-<dB>  VOLUME_UP  VOLUME_DN   (-60..0 dB)       *)
(*    PGM_MUTE-ON|OFF   MIC_MUTE-ON|OFF   PRESET-<1..4>     *)
(*  Feedback on vdvDevice:                                  *)
(*    channel 251 online, 1 program mute, 2 mic mute        *)
(*    level 1 = program volume, 0-255                       *)
(***********************************************************)

DEFINE_CONSTANT

INTEGER CH_ONLINE    = 251
INTEGER CH_PGM_MUTE  = 1
INTEGER CH_MIC_MUTE  = 2
INTEGER LVL_VOLUME   = 1
SINTEGER GAIN_MIN    = -60      // user range; the DSP itself allows -100..10
SINTEGER GAIN_MAX    = 0
INTEGER MAX_MISSED   = 3
LONG    TL_POLL      = 41
LONG    TL_RETRY     = 42

DEFINE_VARIABLE

VOLATILE CHAR     cIP[15]
VOLATILE INTEGER  nPort = 1710
VOLATILE INTEGER  bConnected
VOLATILE INTEGER  nMissed
VOLATILE INTEGER  nRetryStep
VOLATILE INTEGER  nId
VOLATILE SINTEGER nGain = -20
VOLATILE CHAR     cRx[2048]
VOLATILE LONG     lPollTimes[] = {10000}
VOLATILE LONG     lRetryTimes[1]
VOLATILE LONG     lRetrySteps[] = {2000, 4000, 8000, 30000}

DEFINE_FUNCTION fnSendRpc(CHAR cMethod[], CHAR cParams[])
{
    IF (!bConnected)
        RETURN
    nId++
    SEND_STRING dvDevice, "'{"jsonrpc":"2.0","id":', ITOA(nId), ',"method":"', cMethod, '","params":', cParams, '}', $00"
}

DEFINE_FUNCTION fnSetControl(CHAR cName[], CHAR cValue[])
{
    fnSendRpc('Control.Set', "'{"Name":"', cName, '","Value":', cValue, '}'")
}

DEFINE_FUNCTION fnPoll()
{
    fnSendRpc('Control.Get', '["ProgramGain","ProgramMute","MicMute"]')
}

DEFINE_FUNCTION fnSetGain(SINTEGER nRequested)
{
    // NetLinx passes parameters by reference, so work on a copy.
    STACK_VAR SINTEGER nNew
    nNew = nRequested
    IF (nNew < GAIN_MIN) nNew = GAIN_MIN
    IF (nNew > GAIN_MAX) nNew = GAIN_MAX
    nGain = nNew
    fnSetControl('ProgramGain', ITOA(nGain))
    fnPoll()
}

DEFINE_FUNCTION fnConnect()
{
    IF (bConnected || !LENGTH_STRING(cIP))
        RETURN
    IP_CLIENT_OPEN(dvDevice.PORT, cIP, nPort, IP_TCP)
}

DEFINE_FUNCTION fnScheduleRetry()
{
    IF (TIMELINE_ACTIVE(TL_RETRY))
        RETURN
    lRetryTimes[1] = lRetrySteps[nRetryStep + 1]
    IF (nRetryStep < 3)
        nRetryStep++
    TIMELINE_CREATE(TL_RETRY, lRetryTimes, 1, TIMELINE_ABSOLUTE, TIMELINE_ONCE)
}

// Returns the number after "Name":"<name>","Value": or -1000 if absent.
DEFINE_FUNCTION SLONG fnValueOf(CHAR cMsg[], CHAR cName[])
{
    STACK_VAR CHAR    cKey[60]
    STACK_VAR INTEGER nPos

    cKey = "'"Name":"', cName, '","Value":'"
    nPos = FIND_STRING(cMsg, cKey, 1)
    IF (!nPos)
        RETURN -1000
    RETURN ATOI(MID_STRING(cMsg, nPos + LENGTH_STRING(cKey), 12))
}

DEFINE_FUNCTION fnParse(CHAR cMsg[])
{
    STACK_VAR SLONG   slValue
    STACK_VAR INTEGER nLevel

    nMissed = 0
    ON[vdvDevice, CH_ONLINE]

    slValue = fnValueOf(cMsg, 'ProgramGain')
    IF (slValue != -1000)
    {
        nGain = TYPE_CAST(slValue)
        IF (nGain < GAIN_MIN)
            nLevel = 0
        ELSE IF (nGain > GAIN_MAX)
            nLevel = 255
        ELSE
            nLevel = TYPE_CAST((nGain - GAIN_MIN) * 255 / (GAIN_MAX - GAIN_MIN))
        SEND_LEVEL vdvDevice, LVL_VOLUME, nLevel
    }

    slValue = fnValueOf(cMsg, 'ProgramMute')
    IF (slValue != -1000)
        [vdvDevice, CH_PGM_MUTE] = (slValue == 1)

    slValue = fnValueOf(cMsg, 'MicMute')
    IF (slValue != -1000)
        [vdvDevice, CH_MIC_MUTE] = (slValue == 1)
}

DEFINE_START

TIMELINE_CREATE(TL_POLL, lPollTimes, 1, TIMELINE_RELATIVE, TIMELINE_REPEAT)

DEFINE_EVENT

DATA_EVENT[vdvDevice]
{
    COMMAND:
    {
        STACK_VAR CHAR cCmd[100]
        STACK_VAR CHAR cHead[50]
        STACK_VAR CHAR cName[30]

        cCmd = DATA.TEXT
        cHead = REMOVE_STRING(cCmd, '-', 1)
        SELECT
        {
            ACTIVE (cHead == 'PROPERTY-'):
            {
                cName = REMOVE_STRING(cCmd, ',', 1)
                SELECT
                {
                    ACTIVE (cName == 'IP_Address,'): { cIP = cCmd }
                    ACTIVE (cName == 'Port,'):       { nPort = ATOI(cCmd) }
                }
            }
            ACTIVE (DATA.TEXT == 'REINIT'):
            {
                IF (bConnected)
                    IP_CLIENT_CLOSE(dvDevice.PORT)
                nRetryStep = 0
                fnConnect()
            }
            ACTIVE (DATA.TEXT == 'VOLUME_UP'):    { fnSetGain(nGain + 1) }
            ACTIVE (DATA.TEXT == 'VOLUME_DN'):    { fnSetGain(nGain - 1) }
            ACTIVE (cHead == 'VOLUME-'):          { fnSetGain(TYPE_CAST(ATOI(cCmd))) }
            ACTIVE (cHead == 'PGM_MUTE-'):
            {
                fnSetControl('ProgramMute', ITOA(cCmd == 'ON'))
                fnPoll()
            }
            ACTIVE (cHead == 'MIC_MUTE-'):
            {
                fnSetControl('MicMute', ITOA(cCmd == 'ON'))
                fnPoll()
            }
            ACTIVE (cHead == 'PRESET-'):
            {
                fnSendRpc('Snapshot.Load', "'{"Name":"Presets","Bank":', ITOA(ATOI(cCmd)), '}'")
                fnPoll()
            }
        }
    }
}

DATA_EVENT[dvDevice]
{
    ONLINE:
    {
        bConnected = TRUE
        nRetryStep = 0
        fnPoll()
    }
    OFFLINE:
    {
        bConnected = FALSE
        OFF[vdvDevice, CH_ONLINE]
        fnScheduleRetry()
    }
    ONERROR:
    {
        bConnected = FALSE
        OFF[vdvDevice, CH_ONLINE]
        fnScheduleRetry()
    }
    STRING:
    {
        STACK_VAR CHAR cMsg[1024]
        cRx = "cRx, DATA.TEXT"
        WHILE (FIND_STRING(cRx, "$00", 1))
        {
            cMsg = REMOVE_STRING(cRx, "$00", 1)
            cMsg = LEFT_STRING(cMsg, LENGTH_STRING(cMsg) - 1)
            fnParse(cMsg)
        }
    }
}

TIMELINE_EVENT[TL_POLL]
{
    IF (nMissed >= MAX_MISSED)
        OFF[vdvDevice, CH_ONLINE]
    ELSE
        nMissed++
    IF (!bConnected)
        fnConnect()
    fnPoll()
}

TIMELINE_EVENT[TL_RETRY]
{
    fnConnect()
}

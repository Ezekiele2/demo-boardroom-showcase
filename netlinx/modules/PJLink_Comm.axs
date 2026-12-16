MODULE_NAME='PJLink_Comm' (DEV vdvDevice, DEV dvDevice)
(***********************************************************)
(*  Projector driver, PJLink class 1 over TCP (no password) *)
(*  Protocol: docs/protocols.md                             *)
(*                                                          *)
(*  Commands to vdvDevice:                                  *)
(*    PROPERTY-IP_Address,<ip>  PROPERTY-Port,<n>  REINIT   *)
(*    POWER-ON   POWER-OFF                                  *)
(*  Feedback on vdvDevice:                                  *)
(*    channel 251 online, 253 warming, 254 cooling,         *)
(*    255 power (on or warming)                             *)
(*    string LAMP-<hours>                                   *)
(*    string ERROR-BUSY when a power change is refused      *)
(*    while the lamp cools (PJLink ERR3)                    *)
(***********************************************************)

DEFINE_CONSTANT

INTEGER CH_ONLINE   = 251
INTEGER CH_WARMING  = 253
INTEGER CH_COOLING  = 254
INTEGER CH_POWER    = 255
INTEGER MAX_MISSED  = 3
LONG    TL_POLL     = 31
LONG    TL_RETRY    = 32

DEFINE_VARIABLE

VOLATILE CHAR    cIP[15]
VOLATILE INTEGER nPort = 4352
VOLATILE INTEGER bConnected
VOLATILE INTEGER nMissed
VOLATILE INTEGER nRetryStep
VOLATILE CHAR    cRx[512]
VOLATILE LONG    lPollTimes[] = {10000}
VOLATILE LONG    lRetryTimes[1]
VOLATILE LONG    lRetrySteps[] = {2000, 4000, 8000, 30000}

DEFINE_FUNCTION fnSend(CHAR cCmd[])
{
    IF (!bConnected)
        RETURN
    SEND_STRING dvDevice, "cCmd, $0D"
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

DEFINE_FUNCTION fnHeard()
{
    nMissed = 0
    ON[vdvDevice, CH_ONLINE]
}

DEFINE_FUNCTION fnPowerState(CHAR cState[])
{
    // PJLink: 0 off, 1 on, 2 cooling, 3 warming
    [vdvDevice, CH_POWER]   = (cState == '1' || cState == '3')
    [vdvDevice, CH_WARMING] = (cState == '3')
    [vdvDevice, CH_COOLING] = (cState == '2')
}

DEFINE_FUNCTION fnParse(CHAR cLine[])
{
    STACK_VAR CHAR cValue[50]

    SELECT
    {
        ACTIVE (LEFT_STRING(cLine, 6) == 'PJLINK'):
        {
            fnHeard()   // greeting on connect; "PJLINK 0" = no password
        }
        ACTIVE (LEFT_STRING(cLine, 7) == '%1POWR='):
        {
            fnHeard()
            cValue = RIGHT_STRING(cLine, LENGTH_STRING(cLine) - 7)
            SELECT
            {
                ACTIVE (cValue == 'OK'):   { fnSend('%1POWR ?') }
                ACTIVE (cValue == 'ERR3'): { SEND_STRING vdvDevice, 'ERROR-BUSY' }
                ACTIVE (LENGTH_STRING(cValue) == 1): { fnPowerState(cValue) }
            }
        }
        ACTIVE (LEFT_STRING(cLine, 7) == '%1LAMP='):
        {
            fnHeard()
            cValue = RIGHT_STRING(cLine, LENGTH_STRING(cLine) - 7)
            IF (LEFT_STRING(cValue, 3) != 'ERR')
                SEND_STRING vdvDevice, "'LAMP-', ITOA(ATOI(cValue))"
        }
        ACTIVE (LEFT_STRING(cLine, 2) == '%1'):
        {
            fnHeard()
        }
    }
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
            ACTIVE (DATA.TEXT == 'POWER-ON'):
            {
                fnSend('%1POWR 1')
            }
            ACTIVE (DATA.TEXT == 'POWER-OFF'):
            {
                fnSend('%1POWR 0')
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
        fnSend('%1POWR ?')
        fnSend('%1LAMP ?')
    }
    OFFLINE:
    {
        // Many projectors drop idle PJLink sessions; reconnect quietly.
        bConnected = FALSE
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
        STACK_VAR CHAR cLine[100]
        cRx = "cRx, DATA.TEXT"
        WHILE (FIND_STRING(cRx, "$0D", 1))
        {
            cLine = REMOVE_STRING(cRx, "$0D", 1)
            cLine = LEFT_STRING(cLine, LENGTH_STRING(cLine) - 1)
            fnParse(cLine)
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
    fnSend('%1POWR ?')
    fnSend('%1LAMP ?')
}

TIMELINE_EVENT[TL_RETRY]
{
    fnConnect()
}

MODULE_NAME='Display_Comm' (DEV vdvDevice, DEV dvDevice)
(***********************************************************)
(*  85" display driver                                      *)
(*  Protocol: docs/protocols.md (ASCII, CR-terminated)      *)
(*                                                          *)
(*  Commands to vdvDevice:                                  *)
(*    PROPERTY-IP_Address,<ip>  PROPERTY-Port,<n>  REINIT   *)
(*    POWER-ON   POWER-OFF                                  *)
(*  Feedback on vdvDevice:                                  *)
(*    channel 251 online, 255 power                         *)
(*  No IP address set = RS-232 at 9600 8N1.                 *)
(***********************************************************)

DEFINE_CONSTANT

INTEGER CH_ONLINE   = 251
INTEGER CH_POWER    = 255
INTEGER MAX_MISSED  = 3
LONG    TL_POLL     = 21
LONG    TL_RETRY    = 22

DEFINE_VARIABLE

VOLATILE CHAR    cIP[15]
VOLATILE INTEGER nPort
VOLATILE INTEGER bUseIP
VOLATILE INTEGER bConnected
VOLATILE INTEGER nMissed
VOLATILE INTEGER nRetryStep
VOLATILE CHAR    cRx[512]
VOLATILE LONG    lPollTimes[] = {10000}
VOLATILE LONG    lRetryTimes[1]
VOLATILE LONG    lRetrySteps[] = {2000, 4000, 8000, 30000}

DEFINE_FUNCTION fnSend(CHAR cCmd[])
{
    IF (bUseIP && !bConnected)
        RETURN
    SEND_STRING dvDevice, "cCmd, $0D"
}

DEFINE_FUNCTION fnConnect()
{
    IF (!bUseIP || bConnected)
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

DEFINE_FUNCTION fnParse(CHAR cLine[])
{
    SELECT
    {
        ACTIVE (cLine == 'PWR=ON'):
        {
            fnHeard()
            ON[vdvDevice, CH_POWER]
        }
        ACTIVE (cLine == 'PWR=OFF'):
        {
            fnHeard()
            OFF[vdvDevice, CH_POWER]
        }
        ACTIVE (cLine == 'ERR'):
        {
            fnHeard()   // the display is alive, it just did not like the command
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
                    ACTIVE (cName == 'IP_Address,'): { cIP = cCmd; bUseIP = TRUE }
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
                fnSend('PWR ON')
            }
            ACTIVE (DATA.TEXT == 'POWER-OFF'):
            {
                fnSend('PWR OFF')
            }
        }
    }
}

DATA_EVENT[dvDevice]
{
    ONLINE:
    {
        IF (bUseIP)
        {
            bConnected = TRUE
            nRetryStep = 0
        }
        ELSE
        {
            SEND_COMMAND dvDevice, 'SET BAUD 9600,N,8,1 485 DISABLE'
        }
        fnSend('PWR?')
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
    fnSend('PWR?')
}

TIMELINE_EVENT[TL_RETRY]
{
    fnConnect()
}

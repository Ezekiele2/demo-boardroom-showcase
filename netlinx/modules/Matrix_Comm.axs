MODULE_NAME='Matrix_Comm' (DEV vdvDevice, DEV dvDevice)
(***********************************************************)
(*  5x2 HDMI matrix driver (Extron SIS-style commands)      *)
(*  Protocol: docs/protocols.md                             *)
(*                                                          *)
(*  Commands to vdvDevice:                                  *)
(*    PROPERTY-IP_Address,<ip>  PROPERTY-Port,<n>  REINIT   *)
(*    ROUTE-<input>,<output>     (input 0 clears)           *)
(*  Feedback from vdvDevice:                                *)
(*    channel 251 online                                    *)
(*    string  ROUTE-<input>,<output> on every change/poll   *)
(*  No IP address set = RS-232 at 9600 8N1.                 *)
(***********************************************************)

DEFINE_CONSTANT

INTEGER CH_ONLINE   = 251
INTEGER MAX_MISSED  = 3
INTEGER OUTPUTS     = 2
LONG    TL_POLL     = 11
LONG    TL_RETRY    = 12

DEFINE_VARIABLE

VOLATILE CHAR    cIP[15]
VOLATILE INTEGER nPort
VOLATILE INTEGER bUseIP
VOLATILE INTEGER bConnected
VOLATILE INTEGER nMissed
VOLATILE INTEGER nRetryStep
VOLATILE INTEGER nQueryOut          // output we last asked about with "<out>!"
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

DEFINE_FUNCTION fnReport(INTEGER nIn, INTEGER nOut)
{
    SEND_STRING vdvDevice, "'ROUTE-', ITOA(nIn), ',', ITOA(nOut)"
}

DEFINE_FUNCTION fnQuery(INTEGER nOut)
{
    nQueryOut = nOut
    fnSend("ITOA(nOut), '!'")
}

DEFINE_FUNCTION fnParse(CHAR cLine[])
{
    STACK_VAR INTEGER nIn
    STACK_VAR INTEGER nOut
    STACK_VAR CHAR    cWork[100]

    SELECT
    {
        // "Out2 In1 All": a route was made
        ACTIVE (LEFT_STRING(cLine, 3) == 'Out'):
        {
            fnHeard()
            cWork = cLine
            REMOVE_STRING(cWork, 'Out', 1)
            nOut = ATOI(cWork)
            REMOVE_STRING(cWork, 'In', 1)
            nIn = ATOI(cWork)
            fnReport(nIn, nOut)
        }
        // "E01" / "E10": the matrix is there but rejected a command
        ACTIVE (LEFT_STRING(cLine, 1) == 'E'):
        {
            fnHeard()
        }
        // A bare number answers our "<out>!" poll
        ACTIVE (LENGTH_STRING(cLine) && nQueryOut):
        {
            fnHeard()
            fnReport(ATOI(cLine), nQueryOut)
            IF (nQueryOut < OUTPUTS)
                fnQuery(nQueryOut + 1)
            ELSE
                nQueryOut = 0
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
        STACK_VAR INTEGER nIn
        STACK_VAR INTEGER nOut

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
            ACTIVE (cHead == 'ROUTE-'):
            {
                nIn = ATOI(cCmd)
                REMOVE_STRING(cCmd, ',', 1)
                nOut = ATOI(cCmd)
                fnSend("ITOA(nIn), '*', ITOA(nOut), '!'")
            }
            ACTIVE (DATA.TEXT == 'REINIT'):
            {
                IF (bConnected)
                    IP_CLIENT_CLOSE(dvDevice.PORT)
                nRetryStep = 0
                fnConnect()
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
        fnQuery(1)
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
    fnQuery(1)
}

TIMELINE_EVENT[TL_RETRY]
{
    fnConnect()
}

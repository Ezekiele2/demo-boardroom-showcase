"""Fake projector speaking PJLink class 1 (no password) on TCP 4352.

Power states as PJLink reports them: 0 off, 1 on, 2 cooling, 3 warming.
Warming and cooling finish after a set time, measured on the injected clock.
"""

from .core import Clock, LineServer

OFF, ON, COOLING, WARMING = 0, 1, 2, 3


class Projector(LineServer):
    name = "projector"
    default_port = 4352

    def __init__(self, clock: Clock, warm_s: float = 10, cool_s: float = 20, lamp_hours: int = 1234):
        super().__init__(delimiter=b"\r")
        self.clock = clock
        self.warm_s = warm_s
        self.cool_s = cool_s
        self.lamp_hours = lamp_hours
        self._state = OFF
        self._since = clock.now()

    def greeting(self) -> str | None:
        return "PJLINK 0"

    def _set(self, state: int) -> None:
        self._state = state
        self._since = self.clock.now()

    @property
    def state(self) -> int:
        elapsed = self.clock.now() - self._since
        if self._state == WARMING and elapsed >= self.warm_s:
            self._set(ON)
        elif self._state == COOLING and elapsed >= self.cool_s:
            self._set(OFF)
        return self._state

    def handle(self, message: str) -> str | None:
        if not message.startswith("%1") or len(message) < 6:
            return None
        command, _, arg = message[2:].partition(" ")
        prefix = f"%1{command}="
        if command == "POWR":
            return prefix + self._power(arg)
        if command == "LAMP" and arg == "?":
            lit = 1 if self.state in (ON, WARMING) else 0
            return f"{prefix}{self.lamp_hours} {lit}"
        return prefix + "ERR1"

    def _power(self, arg: str) -> str:
        state = self.state
        if arg == "?":
            return str(state)
        if state == COOLING:
            return "ERR3"  # "unavailable time": the lamp has to cool first
        if arg == "1":
            if state == OFF:
                self._set(WARMING)
            return "OK"
        if arg == "0":
            if state in (ON, WARMING):
                self._set(COOLING)
            return "OK"
        return "ERR2"

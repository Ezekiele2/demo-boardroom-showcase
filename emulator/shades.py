"""Fake shade (blinds) controller, used by the MUSE version (the MU-2300 has only 4 relays).
Protocol invented for this demo; see docs/protocols.md."""

from .core import LineServer

STATES = ("UP", "DOWN", "STOP")


class Shades(LineServer):
    name = "shades"
    default_port = 23003

    def __init__(self):
        super().__init__(delimiter=b"\r")
        self.state = "STOP"

    def handle(self, message: str) -> str | None:
        command = message.upper()
        if command != "SHADE?":
            verb, _, arg = command.partition(" ")
            if verb != "SHADE" or arg not in STATES:
                return "ERR"
            self.state = arg
        return f"SHADE={self.state}"

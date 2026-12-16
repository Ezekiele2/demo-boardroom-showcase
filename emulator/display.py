"""Fake 85" display. The protocol is invented for this demo and documented in docs/protocols.md."""

from .core import LineServer


class Display(LineServer):
    name = "display"
    default_port = 23002

    def __init__(self):
        super().__init__(delimiter=b"\r")
        self.power = False

    def handle(self, message: str) -> str | None:
        command = message.upper()
        if command == "PWR ON":
            self.power = True
        elif command == "PWR OFF":
            self.power = False
        elif command != "PWR?":
            return "ERR"
        return "PWR=ON" if self.power else "PWR=OFF"

"""Fake 5x2 HDMI matrix speaking an Extron SIS-style command set over TCP (RS-232 in the real room)."""

import re

from .core import LineServer

INPUTS = 5
OUTPUTS = 2

TIE = re.compile(r"^(\d+)\*(\d+)!$")
QUERY = re.compile(r"^(\d+)!$")


class Matrix(LineServer):
    name = "matrix"
    default_port = 23001

    def __init__(self):
        super().__init__(delimiter=b"\r")
        self.routes = {out: 0 for out in range(1, OUTPUTS + 1)}  # output -> input, 0 = nothing

    def handle(self, message: str) -> str | None:
        tie = TIE.match(message)
        if tie:
            inp, out = int(tie[1]), int(tie[2])
            if not 0 <= inp <= INPUTS or out not in self.routes:
                return "E01"
            self.routes[out] = inp
            return f"Out{out} In{inp} All"
        query = QUERY.match(message)
        if query:
            out = int(query[1])
            if out not in self.routes:
                return "E01"
            return str(self.routes[out])
        return "E10"

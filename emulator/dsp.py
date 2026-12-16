"""Fake DSP speaking a Q-SYS QRC-style protocol: JSON-RPC 2.0 messages ending in a NUL byte, TCP 1710."""

import json

from .core import LineServer

GAIN_MIN, GAIN_MAX = -100.0, 10.0


class Dsp(LineServer):
    name = "dsp"
    default_port = 1710

    def __init__(self):
        super().__init__(delimiter=b"\x00")
        self.controls = {"ProgramGain": -20, "ProgramMute": 0, "MicMute": 1}
        self.preset = 1

    @staticmethod
    def _reply(id_, result=None, error=None) -> str:
        body = {"jsonrpc": "2.0", "id": id_}
        if error is not None:
            body["error"] = error
        else:
            body["result"] = result
        return json.dumps(body, separators=(",", ":"))  # compact, as a Core sends it

    def _set(self, name, value):
        if name == "ProgramGain":
            value = max(GAIN_MIN, min(GAIN_MAX, float(value)))
            if value.is_integer():
                value = int(value)
        else:
            value = 1 if value else 0
        self.controls[name] = value

    def handle(self, message: str) -> str | None:
        try:
            request = json.loads(message)
        except json.JSONDecodeError:
            return self._reply(None, error={"code": -32700, "message": "Parse error"})
        id_ = request.get("id")
        method = request.get("method")
        params = request.get("params")

        if method == "NoOp":
            return self._reply(id_, True)
        if method == "Control.Set":
            name = params.get("Name")
            if name not in self.controls:
                return self._reply(id_, error={"code": 8, "message": "Unknown control"})
            self._set(name, params.get("Value"))
            return self._reply(id_, True)
        if method == "Control.Get":
            unknown = [n for n in params if n not in self.controls]
            if unknown:
                return self._reply(id_, error={"code": 8, "message": "Unknown control"})
            return self._reply(id_, [{"Name": n, "Value": self.controls[n]} for n in params])
        if method == "Snapshot.Load":
            bank = int(params.get("Bank", 0))
            if params.get("Name") != "Presets" or not 1 <= bank <= 4:
                return self._reply(id_, error={"code": 9, "message": "Unknown snapshot"})
            self.preset = bank
            return self._reply(id_, True)
        return self._reply(id_, error={"code": -32601, "message": "Method not found"})

"""Shared plumbing for the fake devices: a clock and a line-based TCP server."""

import asyncio
import logging
import time

log = logging.getLogger("emulator")


class Clock:
    """Monotonic seconds. Devices ask the clock instead of sleeping, so tests can fast-forward."""

    def now(self) -> float:
        return time.monotonic()


class FakeClock(Clock):
    def __init__(self, start: float = 0.0):
        self._t = start

    def now(self) -> float:
        return self._t

    def advance(self, seconds: float) -> None:
        self._t += seconds


class LineServer:
    """A TCP server that splits incoming bytes into messages on a delimiter.

    Subclasses implement handle(): one complete message in, a reply out (or None for no reply).
    Every connection keeps its own buffer, so split or batched packets are handled correctly.
    """

    name = "device"

    def __init__(self, delimiter: bytes):
        self.delimiter = delimiter

    def handle(self, message: str) -> str | None:
        raise NotImplementedError

    def greeting(self) -> str | None:
        return None

    def _send(self, writer: asyncio.StreamWriter, text: str) -> None:
        writer.write(text.encode("ascii", "replace") + self.delimiter)

    async def _client(self, reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
        peer = writer.get_extra_info("peername")
        log.info("%s: client %s connected", self.name, peer)
        hello = self.greeting()
        if hello is not None:
            self._send(writer, hello)
        buffer = b""
        try:
            while True:
                chunk = await reader.read(1024)
                if not chunk:
                    break
                buffer += chunk
                while self.delimiter in buffer:
                    raw, buffer = buffer.split(self.delimiter, 1)
                    message = raw.decode("ascii", "replace").strip()
                    if not message:
                        continue
                    try:
                        reply = self.handle(message)
                    except Exception:  # a bad command must never kill the session
                        log.exception("%s: error handling %r", self.name, message)
                        reply = "ERR"
                    log.debug("%s: %r -> %r", self.name, message, reply)
                    if reply is not None:
                        self._send(writer, reply)
                await writer.drain()
        except (ConnectionResetError, BrokenPipeError):
            pass
        finally:
            log.info("%s: client %s disconnected", self.name, peer)
            writer.close()

    async def start(self, host: str, port: int) -> asyncio.Server:
        return await asyncio.start_server(self._client, host, port)

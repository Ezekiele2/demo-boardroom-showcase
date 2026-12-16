import asyncio

from emulator.core import FakeClock, LineServer


class EchoServer(LineServer):
    def __init__(self):
        super().__init__(delimiter=b"\r")

    def handle(self, message):
        if message == "QUIET":
            return None
        return "ECHO " + message


class GreetingServer(EchoServer):
    def greeting(self):
        return "HELLO"


async def _session(server, chunks, expect_len, close_first=None):
    srv = await server.start("127.0.0.1", 0)
    port = srv.sockets[0].getsockname()[1]
    try:
        if close_first is not None:
            _, w = await asyncio.open_connection("127.0.0.1", port)
            w.write(close_first)
            await w.drain()
            w.close()
            await w.wait_closed()
        reader, writer = await asyncio.open_connection("127.0.0.1", port)
        for chunk in chunks:
            writer.write(chunk)
            await writer.drain()
            await asyncio.sleep(0.05)
        data = b""
        while len(data) < expect_len:
            data += await asyncio.wait_for(reader.read(1024), 2)
        writer.close()
        return data
    finally:
        srv.close()
        await srv.wait_closed()


def test_two_commands_in_one_packet():
    out = asyncio.run(_session(EchoServer(), [b"A\rB\r"], 14))
    assert out == b"ECHO A\rECHO B\r"


def test_command_split_across_packets():
    out = asyncio.run(_session(EchoServer(), [b"HEL", b"LO\r"], 11))
    assert out == b"ECHO HELLO\r"


def test_none_reply_sends_nothing():
    out = asyncio.run(_session(EchoServer(), [b"QUIET\rX\r"], 7))
    assert out == b"ECHO X\r"


def test_disconnect_mid_command_keeps_server():
    out = asyncio.run(_session(EchoServer(), [b"Y\r"], 7, close_first=b"PARTIAL"))
    assert out == b"ECHO Y\r"


def test_greeting_sent_on_connect():
    out = asyncio.run(_session(GreetingServer(), [], 6))
    assert out == b"HELLO\r"


def test_fake_clock_advances():
    clock = FakeClock()
    start = clock.now()
    clock.advance(10)
    assert clock.now() == start + 10

import asyncio
import json

from emulator.__main__ import run_all


async def ask(port, payload, delimiter, skip_greeting=False):
    reader, writer = await asyncio.open_connection("127.0.0.1", port)
    if skip_greeting:
        await asyncio.wait_for(reader.readuntil(delimiter), 2)
    writer.write(payload + delimiter)
    await writer.drain()
    reply = await asyncio.wait_for(reader.readuntil(delimiter), 2)
    writer.close()
    return reply[: -len(delimiter)].decode()


def test_all_devices_answer():
    async def run():
        servers = await run_all("127.0.0.1", {"matrix": 0, "display": 0, "projector": 0, "dsp": 0, "shades": 0})
        ports = {name: srv.sockets[0].getsockname()[1] for name, srv in servers.items()}
        try:
            return (
                await ask(ports["matrix"], b"1!", b"\r"),
                await ask(ports["display"], b"PWR?", b"\r"),
                await ask(ports["projector"], b"%1POWR ?", b"\r", skip_greeting=True),
                await ask(ports["dsp"], json.dumps({"jsonrpc": "2.0", "id": 1, "method": "NoOp"}).encode(), b"\x00"),
                await ask(ports["shades"], b"SHADE?", b"\r"),
            )
        finally:
            for srv in servers.values():
                srv.close()
                await srv.wait_closed()

    matrix, display, projector, dsp, shades = asyncio.run(run())
    assert matrix == "0"
    assert display == "PWR=OFF"
    assert projector == "%1POWR=0"
    assert json.loads(dsp)["result"] is True
    assert shades == "SHADE=STOP"


def test_speed_shortens_projector_timing():
    from emulator.__main__ import build_devices

    devices = build_devices(speed=5)
    assert devices["projector"].warm_s == 2
    assert devices["projector"].cool_s == 4

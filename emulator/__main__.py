"""Run all the fake devices: python -m emulator --host 0.0.0.0 [--speed 5] [--verbose]"""

import argparse
import asyncio
import logging

from .core import Clock, LineServer
from .display import Display
from .dsp import Dsp
from .matrix import Matrix
from .projector import Projector
from .shades import Shades

DEFAULT_PORTS = {"matrix": 23001, "display": 23002, "projector": 4352, "dsp": 1710, "shades": 23003}


def build_devices(speed: float = 1.0) -> dict[str, LineServer]:
    """speed > 1 shortens the projector's warm-up and cool-down, handy in a live demo."""
    return {
        "matrix": Matrix(),
        "display": Display(),
        "projector": Projector(Clock(), warm_s=10 / speed, cool_s=20 / speed),
        "dsp": Dsp(),
        "shades": Shades(),
    }


async def run_all(host: str, ports: dict[str, int], speed: float = 1.0) -> dict[str, asyncio.Server]:
    devices = build_devices(speed)
    return {name: await devices[name].start(host, port) for name, port in ports.items()}


async def _main(host: str, speed: float) -> None:
    servers = await run_all(host, DEFAULT_PORTS, speed)
    for name, srv in servers.items():
        port = srv.sockets[0].getsockname()[1]
        print(f"{name:<10} listening on {host}:{port}")
    print("Ctrl+C to stop.")
    await asyncio.gather(*(srv.serve_forever() for srv in servers.values()))


def main() -> None:
    parser = argparse.ArgumentParser(description="Fake devices for the Demo Boardroom")
    parser.add_argument("--host", default="127.0.0.1", help="address to listen on (0.0.0.0 for a controller on the LAN)")
    parser.add_argument("--speed", type=float, default=1.0, help="divide projector warm-up/cool-down times by this")
    parser.add_argument("--verbose", action="store_true", help="log every command and reply")
    args = parser.parse_args()
    logging.basicConfig(level=logging.DEBUG if args.verbose else logging.INFO, format="%(asctime)s %(message)s")
    try:
        asyncio.run(_main(args.host, args.speed))
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()

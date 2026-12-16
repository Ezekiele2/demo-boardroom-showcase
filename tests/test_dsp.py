import asyncio
import json

from emulator.dsp import Dsp


def call(dsp, method, params=None, id_=1):
    msg = {"jsonrpc": "2.0", "id": id_, "method": method}
    if params is not None:
        msg["params"] = params
    return json.loads(dsp.handle(json.dumps(msg)))


def get(dsp, name):
    return call(dsp, "Control.Get", [name])["result"][0]["Value"]


def test_set_get_gain():
    d = Dsp()
    assert get(d, "ProgramGain") == -20
    reply = call(d, "Control.Set", {"Name": "ProgramGain", "Value": -12.5}, id_=7)
    assert reply == {"jsonrpc": "2.0", "id": 7, "result": True}
    assert get(d, "ProgramGain") == -12.5


def test_gain_clamped():
    d = Dsp()
    call(d, "Control.Set", {"Name": "ProgramGain", "Value": 25})
    assert get(d, "ProgramGain") == 10
    call(d, "Control.Set", {"Name": "ProgramGain", "Value": -150})
    assert get(d, "ProgramGain") == -100


def test_mute_toggle():
    d = Dsp()
    assert get(d, "ProgramMute") == 0
    call(d, "Control.Set", {"Name": "ProgramMute", "Value": 1})
    assert get(d, "ProgramMute") == 1
    assert get(d, "MicMute") == 1
    call(d, "Control.Set", {"Name": "MicMute", "Value": 0})
    assert get(d, "MicMute") == 0


def test_get_several():
    d = Dsp()
    result = call(d, "Control.Get", ["ProgramGain", "MicMute"])["result"]
    assert result == [{"Name": "ProgramGain", "Value": -20}, {"Name": "MicMute", "Value": 1}]


def test_snapshot_load():
    d = Dsp()
    assert call(d, "Snapshot.Load", {"Name": "Presets", "Bank": 3})["result"] is True
    assert d.preset == 3


def test_noop():
    assert call(Dsp(), "NoOp", {})["result"] is True


def test_unknown_control_error():
    reply = call(Dsp(), "Control.Set", {"Name": "Nope", "Value": 1})
    assert reply["error"]["code"] == 8


def test_unknown_method_error():
    assert call(Dsp(), "Mixer.Explode", {})["error"]["code"] == -32601


def test_bad_json():
    reply = json.loads(Dsp().handle("{not json"))
    assert reply["error"]["code"] == -32700
    assert reply["id"] is None


def test_split_message_over_tcp():
    async def run():
        srv = await Dsp().start("127.0.0.1", 0)
        port = srv.sockets[0].getsockname()[1]
        reader, writer = await asyncio.open_connection("127.0.0.1", port)
        msg = json.dumps({"jsonrpc": "2.0", "id": 2, "method": "NoOp", "params": {}}).encode()
        writer.write(msg[:10])
        await writer.drain()
        await asyncio.sleep(0.05)
        writer.write(msg[10:] + b"\x00")
        await writer.drain()
        data = await asyncio.wait_for(reader.readuntil(b"\x00"), 2)
        writer.close()
        srv.close()
        await srv.wait_closed()
        return data

    data = asyncio.run(run())
    assert json.loads(data[:-1]) == {"jsonrpc": "2.0", "id": 2, "result": True}


def test_replies_are_compact_json_like_a_real_core():
    """QRC_Comm.axs looks for '"Name":"<control>","Value":' with no spaces, as a Core sends it."""
    reply = Dsp().handle(json.dumps({"jsonrpc": "2.0", "id": 1, "method": "Control.Get", "params": ["ProgramGain"]}))
    assert '"Name":"ProgramGain","Value":-20' in reply
    assert ": " not in reply and ", " not in reply

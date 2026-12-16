from emulator.shades import Shades


def test_starts_stopped():
    assert Shades().handle("SHADE?") == "SHADE=STOP"


def test_up_down_stop():
    shades = Shades()
    for state in ("UP", "DOWN", "STOP"):
        assert shades.handle(f"SHADE {state}") == f"SHADE={state}"
        assert shades.handle("SHADE?") == f"SHADE={state}"


def test_case_insensitive():
    assert Shades().handle("shade up") == "SHADE=UP"


def test_unknown():
    assert Shades().handle("SHADE LEFT") == "ERR"

from emulator.display import Display


def test_power_on_and_query():
    d = Display()
    assert d.handle("PWR?") == "PWR=OFF"
    assert d.handle("PWR ON") == "PWR=ON"
    assert d.handle("PWR?") == "PWR=ON"


def test_power_off():
    d = Display()
    d.handle("PWR ON")
    assert d.handle("PWR OFF") == "PWR=OFF"
    assert d.handle("PWR?") == "PWR=OFF"


def test_unknown_is_err():
    assert Display().handle("VOL 10") == "ERR"

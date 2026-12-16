from emulator.core import FakeClock
from emulator.projector import Projector


def make():
    clock = FakeClock()
    return clock, Projector(clock, warm_s=10, cool_s=20, lamp_hours=1234)


def test_greeting():
    _, p = make()
    assert p.greeting() == "PJLINK 0"


def test_warm_up_then_on():
    clock, p = make()
    assert p.handle("%1POWR ?") == "%1POWR=0"
    assert p.handle("%1POWR 1") == "%1POWR=OK"
    assert p.handle("%1POWR ?") == "%1POWR=3"
    clock.advance(10)
    assert p.handle("%1POWR ?") == "%1POWR=1"


def test_cool_down_then_off():
    clock, p = make()
    p.handle("%1POWR 1")
    clock.advance(10)
    assert p.handle("%1POWR 0") == "%1POWR=OK"
    assert p.handle("%1POWR ?") == "%1POWR=2"
    clock.advance(20)
    assert p.handle("%1POWR ?") == "%1POWR=0"


def test_power_on_while_cooling_is_err3():
    clock, p = make()
    p.handle("%1POWR 1")
    clock.advance(10)
    p.handle("%1POWR 0")
    assert p.handle("%1POWR 1") == "%1POWR=ERR3"
    assert p.handle("%1POWR 0") == "%1POWR=ERR3"


def test_power_on_when_already_on_is_ok():
    clock, p = make()
    p.handle("%1POWR 1")
    assert p.handle("%1POWR 1") == "%1POWR=OK"
    assert p.handle("%1POWR ?") == "%1POWR=3"


def test_lamp_hours():
    clock, p = make()
    assert p.handle("%1LAMP ?") == "%1LAMP=1234 0"
    p.handle("%1POWR 1")
    assert p.handle("%1LAMP ?") == "%1LAMP=1234 1"


def test_unknown_command_err1():
    _, p = make()
    assert p.handle("%1ABCD ?") == "%1ABCD=ERR1"


def test_not_pjlink_no_reply():
    _, p = make()
    assert p.handle("hello") is None

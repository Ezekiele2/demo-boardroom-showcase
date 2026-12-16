from emulator.matrix import Matrix


def test_route_and_query():
    m = Matrix()
    assert m.handle("2*1!") == "Out1 In2 All"
    assert m.handle("1!") == "2"


def test_clear_route():
    m = Matrix()
    m.handle("3*2!")
    assert m.handle("0*2!") == "Out2 In0 All"
    assert m.handle("2!") == "0"


def test_codec_is_input_5():
    assert Matrix().handle("5*1!") == "Out1 In5 All"


def test_bad_input():
    assert Matrix().handle("6*1!") == "E01"


def test_bad_output():
    assert Matrix().handle("1*3!") == "E01"


def test_unknown():
    assert Matrix().handle("hello") == "E10"

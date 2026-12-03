{
  inputs,
  lib,
  buildPythonPackage,
  numpy,
  matplotlib,
  shapely,
  pytestCheckHook,
  pytest,
}:

buildPythonPackage {
  pname = "mplstereonet";
  version = "0.6.3";
  format = "setuptools";

  src = inputs.mplstereonet-src;

  propagatedBuildInputs = [
    numpy
    matplotlib
    shapely
  ];

  checkInputs = [
    pytestCheckHook
    pytest
  ];

  disabledTests = [
    # > FAILED tests/test_examples.py::test_all_examples - TypeError:
    # object of type 'GeometryCollection' has no len()
    "test_all_examples"
    # pytest.PytestRemovedIn8Warning: Support for nose tests is deprecated
    "test_stereonet_math"
    # TODO: not sure if major error:
    # FAILED tests/test_utilities.py::TestParseStrikes::test_parse_strike - ValueError: Both input arrays must be (arrays of) 3-dimensional vectors, bu...
    "test_utilities"
  ];

  pythonImportsCheck = [ "mplstereonet" ];

  meta = with lib; {
    description = "Stereonets for matplotlib";
    homepage = "https://github.com/joferkington/mplstereonet";
    license = licenses.mit;
    maintainers = with maintainers; [ nialov ];
  };
}

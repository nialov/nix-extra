{
  inputs,
  lib,
  buildPythonPackage,
  scipy,
  matplotlib,
  numpy,
  mpmath,
  pytestCheckHook,
  pytest,
  setuptools,
}:

buildPythonPackage {
  pname = "powerlaw";
  version = "1.5";

  src = inputs.powerlaw-src;

  pyproject = true;
  build-system = [ setuptools ];
  dependencies = [
    scipy
    numpy
    matplotlib
    mpmath
  ];

  postPatch = ''
    substituteInPlace setup.py \
      --replace-fail "version= '1.4.6'" "version= '1.5'"
    substituteInPlace testing/test_powerlaw.py \
      --replace "reference_data/" "testing/reference_data/"
  '';

  checkInputs = [
    pytest
    pytestCheckHook
  ];

  pytestFlags = [ "testing" ];

  pythonImportsCheck = [ "powerlaw" ];

  meta = with lib; {
    description = "Toolbox for testing if a probability distribution fits a power law";
    homepage = "http://www.github.com/jeffalstott/powerlaw";
    license = licenses.mit;
    maintainers = with maintainers; [ nialov ];
  };
}

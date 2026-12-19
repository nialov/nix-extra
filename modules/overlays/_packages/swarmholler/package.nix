{
  lib,
  stdenv,
  python3,
  makeWrapper,
  aria2,
  xz,
  poppler-utils,
  inputs,
}:

let
  # duckdb is only imported when building indexes; orjson/isal are optional
  # accelerators that the sources already guard with try/except ImportError.
  python = python3.withPackages (ps: [ ps.duckdb ]);
  runtimePath = [
    aria2
    xz
    poppler-utils
  ];
in
stdenv.mkDerivation {
  pname = "swarmholler";
  version = "0-unstable-2026-12-16";
  src = inputs.swarmholler-src;

  nativeBuildInputs = [ makeWrapper ];
  buildInputs = [ python ];

  dontConfigure = true;
  dontBuild = true;

  # The program locates its sqlite indexes and downloads relative to its own
  # file (`Path(__file__).resolve().parent`), so the whole checkout has to stay
  # together in one writable directory. The package ships it read-only in
  # share/; the NixOS module copies it into the state directory on start.
  installPhase = ''
    runHook preInstall
    mkdir -p $out/share/swarmholler
    install -m755 swarmholler -t $out/share/swarmholler
    install -m644 *.py *.html *.json -t $out/share/swarmholler
    makeWrapper $out/share/swarmholler/swarmholler $out/bin/swarmholler \
      --prefix PATH : ${lib.makeBinPath runtimePath}
    # The upstream docs call the index builders with a venv python; this is the
    # same interpreter (duckdb included) with aria2c/xz on PATH.
    makeWrapper ${python}/bin/python3 $out/bin/swarmholler-python \
      --prefix PATH : ${lib.makeBinPath runtimePath}
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    $out/bin/swarmholler --help > /dev/null
    $out/bin/swarmholler-python -c 'import duckdb'
    runHook postInstallCheck
  '';

  passthru = {
    inherit python runtimePath;
  };

  meta = {
    description = "Local search engine for books and papers built from Anna's Archive dumps";
    homepage = "https://github.com/emberian/swarmholler";
    mainProgram = "swarmholler";
    platforms = lib.platforms.unix;
  };
}

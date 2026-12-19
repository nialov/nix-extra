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
stdenv.mkDerivation (finalAttrs: {
  pname = "swarmholler";
  version = "0-unstable-2026-12-16";
  src = inputs.swarmholler-src;

  # Lets SWARMHOLLER_HOME move the indexes and downloads away from the
  # directory holding the (read-only) program. Spread over 16 files, so not
  # sensible as substituteInPlace calls.
  patches = [ ./data-dir.patch ];

  nativeBuildInputs = [ makeWrapper ];
  buildInputs = [ python ];

  dontConfigure = true;
  dontBuild = true;

  postPatch = ''
        # zlib3.map_files attaches a "?mode=ro&immutable=1" URI on a connection
        # opened without uri=True, so sqlite looks for a file whose name contains
        # the query string instead. Breaks `zlib3.py map` and its unit test.
        substituteInPlace zlib3.py --replace-fail \
          'with closing(sqlite3.connect(work)) as db:' \
          'with closing(sqlite3.connect(work, uri=True)) as db:'

        # Upstream has no --version and no way to see requests in the journal.
        substituteInPlace swarmholler \
          --replace-fail \
            'from catalog_query import match_expression' \
            'from catalog_query import match_expression

    VERBOSE = False' \
          --replace-fail \
            '    args = parser.parse_args()' \
            '    args = parser.parse_args()
        VERBOSE = args.verbose' \
          --replace-fail \
            '    parser.add_argument("terms", nargs="*")' \
            '    parser.add_argument(
            "--version", action="version", version="swarmholler ${finalAttrs.version}"
        )
        parser.add_argument("-v", "--verbose", action="store_true", help="Log requests to stderr")
        parser.add_argument("terms", nargs="*")' \
          --replace-fail \
            '    def log_message(self, *args):
            pass' \
            '    def log_message(self, *args):
            if VERBOSE:
                super().log_message(*args)'
  '';

  # The program keeps its sqlite indexes next to itself unless
  # SWARMHOLLER_HOME says otherwise, and index.html always sits beside it.
  installPhase = ''
    runHook preInstall
    mkdir -p $out/share/swarmholler
    install -m755 swarmholler -t $out/share/swarmholler
    install -m644 *.py *.html *.json -t $out/share/swarmholler
    makeWrapper $out/share/swarmholler/swarmholler $out/bin/swarmholler \
      --prefix PATH : ${lib.makeBinPath runtimePath}
    # The upstream docs call the index builders with a venv python; this is the
    # same interpreter (duckdb included) with aria2c/xz on PATH and the program
    # modules importable, so `swarmholler-python -m build` works from anywhere.
    makeWrapper ${python}/bin/python3 $out/bin/swarmholler-python \
      --prefix PATH : ${lib.makeBinPath runtimePath} \
      --prefix PYTHONPATH : $out/share/swarmholler
    runHook postInstall
  '';

  doCheck = true;
  # Only aria2c changes behaviour: the suite otherwise uses loopback fixtures.
  nativeCheckInputs = [
    aria2
    xz
  ];
  checkPhase = ''
    runHook preCheck
    ${python}/bin/python3 -m unittest
    runHook postCheck
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    $out/bin/swarmholler --version | grep -qF ${finalAttrs.version}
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
})

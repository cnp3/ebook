{
  description = "CNP3";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
  };

  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      systems = inputs.nixpkgs.lib.systems.flakeExposed;

      perSystem =
        {
          pkgs,
          self',
          system,
          ...
        }:
        let
          version = inputs.self.shortRev or inputs.self.lastModifiedDate;

          tex = pkgs.texliveFull.withPackages (
            ps: with ps; [
              latex-bin
              latexmk
              epstopdf
            ]
          );

          python = pkgs.python3.override {
            packageOverrides = final: prev: {
              sphinx = prev.sphinx.overridePythonAttrs (old: {
                postPatch = (old.postPatch or "") + ''
                  substituteInPlace sphinx/builders/_epub_base.py \
                    --replace-fail \
                      "with ZipFile(epub_filename, 'w', ZIP_DEFLATED) as epub:" \
                      "with ZipFile(epub_filename, 'w', ZIP_DEFLATED, strict_timestamps=False) as epub:"
                '';
                doCheck = false;
              });
              sphinxcontrib-mscgen = prev.sphinxcontrib-mscgen.overridePythonAttrs (old: {
                patches = (old.patches or [ ]) ++ [
                  # https://github.com/sphinx-contrib/mscgen/commit/4dfa974b8b89155649c3e737e753195ae46a8645
                  # fix latex pdf output
                  # Since 2014 all builders have had the `imgpath` property, resulting in
                  # the `if hasattr(self.builder, 'imgpath'):` check being invalid.
                  # Place outputs in the same location regardless of the output format, and
                  # use the `format` variable directly when determing whether we need to go
                  # through the intermediate `.eps` file format.
                  # Remove when https://github.com/NixOS/nixpkgs/pull/602447 has landed.
                  (pkgs.fetchpatch {
                    url = "https://github.com/sphinx-contrib/mscgen/commit/4dfa974b8b89155649c3e737e753195ae46a8645.patch";
                    hash = "sha256-rFePFrzO5jN9akBGmgeY1TvIX7nhdMiFXEz9gr1f/PQ=";
                  })
                ];
              });
            };
          };

          sphinx = python.withPackages (pp: [
            pp.pyenchant
            pp.recommonmark
            pp.sphinx-rtd-theme
            pp.sphinx-book-theme
            pp.sphinxcontrib-spelling
            pp.sphinxcontrib-tikz
            pp.sphinxcontrib-mscgen
          ]);

          documentProperties = {
            name = "cnp3";
            inputs = [
              # Core derivations
              pkgs.coreutils
              pkgs.gnumake
              pkgs.pandoc
              pkgs.plantuml
              pkgs.nixpkgs-fmt
              pkgs.nixfmt
              pkgs.inkscape
              pkgs.netpbm
              pkgs.poppler-utils
              pkgs.dejavu_fonts
              pkgs.pgfplots
              pkgs.imagemagick
              pkgs.mscgen
              # Custom derivations
              tex
              sphinx

            ];
          };

          pdf = pkgs.stdenvNoCC.mkDerivation {
            name = documentProperties.name + "-pdf";
            fullname = documentProperties.name + "-" + version;
            src = inputs.self;

            nativeBuildInputs = documentProperties.inputs;

            buildPhase = ''
              sphinx-build -M latexpdf . tmp
            '';

            installPhase = ''
              install -m 0644 -vD tmp/latex/CNP3.pdf $out
            '';
          };

          epub = pkgs.stdenvNoCC.mkDerivation {
            name = documentProperties.name + "-epub";
            fullname = documentProperties.name + "-" + version;
            src = inputs.self;

            nativeBuildInputs = documentProperties.inputs;

            buildPhase = ''
              runHook preBuild

              sphinx-build -M epub . tmp -D epub_basename=CNP3

              runHook postBuild
            '';

            installPhase = ''
              runHook preInstall

              install -m 0644 -vD tmp/epub/CNP3.epub $out

              runHook postInstall
            '';
          };

          html = pkgs.stdenvNoCC.mkDerivation {
            name = documentProperties.name + "-html";
            fullname = documentProperties.name + "-" + version;
            src = inputs.self;

            nativeBuildInputs = documentProperties.inputs;

            buildPhase = ''
              runHook preBuild

              sphinx-build -b html . $out

              runHook postBuild
            '';
          };

          singlehtml = pkgs.stdenvNoCC.mkDerivation {
            name = documentProperties.name + "-html";
            fullname = documentProperties.name + "-" + version;
            src = inputs.self;

            nativeBuildInputs = documentProperties.inputs;

            buildPhase = ''
              runHook preBuild

              sphinx-build -b singlehtml . $out

              runHook postBuild
            '';
          };
        in
        {
          # nix shell, nix build
          packages = {
            inherit
              html
              pdf
              epub
              singlehtml
              ;
            default = self'.packages.pdf;
          };

          # nix develop
          devShells.default = pkgs.mkShellNoCC {
            name = documentProperties.name;
            buildInputs = documentProperties.inputs;
          };
        };
    };
}

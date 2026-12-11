{
  description = "pc-tasker — desktop Tasker editor in Native Shell (nsh): drag-and-drop profiles/tasks, Termux scripts, verified phone deployment, built-in MCP";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forAll = nixpkgs.lib.genAttrs systems;

      # ------------------------------------------------------------------
      # nsh (Native Shell, https://nsh.dev) — pinned prebuilt release.
      #
      # nsh is not yet in nixpkgs. Upstream ships a per-platform tarball
      # (`nsh-linux-<arch>.tar.gz`) holding the CLI in `bin/` and the
      # prebuilt runtimes in `runtime/`; the CLI finds its runtimes in
      # `bin/../runtime`, so the layout must be kept intact (a bare
      # `bin/nsh` copied on its own will not run `nsh run`/`nsh package`).
      #
      # Bump both entries together: version, URL and hash come from
      # `gh release view --repo longbridge/nsh` (the `digest` field of
      # the `nsh-linux-<arch>.tar.gz` asset). The Linux runtime needs
      # GTK 4.14+ / WebKitGTK 6.0 at run time (https://nsh.dev/docs/linux);
      # autoPatchelfHook patches the prebuilt binaries against the
      # libraries below so they run inside the nix dev shell.
      # ------------------------------------------------------------------
      nshRelease = {
        version = "0.9.0";
        assets = {
          "x86_64-linux" = {
            url = "https://github.com/longbridge/nsh/releases/download/v0.9.0/nsh-linux-x86_64.tar.gz";
            hash = "sha256-1v2HvtZHKZuvvoHamx9dZaA15MivQgojfChcvWMs0gA=";
          };
          "aarch64-linux" = {
            url = "https://github.com/longbridge/nsh/releases/download/v0.9.0/nsh-linux-arm64.tar.gz";
            hash = "sha256-h+R0DCmd2uwmrRQvM/k2cqxPmeNP5U19gW6SAR4f66E=";
          };
        };
      };

      mkNsh =
        pkgs: system:
        let
          asset = nshRelease.assets.${system};
        in
        pkgs.stdenv.mkDerivation {
          pname = "nsh";
          version = nshRelease.version;

          src = pkgs.fetchurl {
            url = asset.url;
            hash = asset.hash;
          };

          sourceRoot = "nsh";

          nativeBuildInputs = with pkgs; [
            autoPatchelfHook
          ];

          # Run-time libraries of the prebuilt Linux host/app binaries
          # (GTK 4 backend, WebKitGTK web views, GStreamer sound/video).
          buildInputs = with pkgs; [
            cairo
            gdk-pixbuf
            glib
            gst_all_1.gst-plugins-base
            gst_all_1.gstreamer
            gtk4
            harfbuzz
            libsoup_3
            openssl
            pango
            stdenv.cc.cc.lib
            webkitgtk_6_0
            zlib
          ];

          installPhase = ''
            runHook preInstall
            mkdir -p $out
            cp -r bin runtime $out/
            cp README.md $out/share/doc/nsh-README.md 2>/dev/null || true
            runHook postInstall
          '';

          meta = {
            description = "Native Shell CLI and prebuilt Linux runtime (pinned release tarball)";
            homepage = "https://nsh.dev";
            license = pkgs.lib.licenses.asl20;
            sourceProvenance = with pkgs.lib.sourceTypes; [ binaryNativeCode ];
            mainProgram = "nsh";
          };
        };

      # ------------------------------------------------------------------
      # xerj (https://xerj.org) — the local search engine for reference
      # coding (see docs/XERJ.md). Like nsh it is not in nixpkgs; upstream
      # ships per-platform tarballs. Bump version, URL and hash together
      # from `gh release view --repo xerj-org/xerj --json assets` (the
      # `digest` field of the tarball asset; convert hex to SRI with
      # `perl -MMIME::Base64 -e 'print encode_base64(pack("H*", $ARGV[0]),"")' <hex>`).
      # x86_64-linux uses the static musl tarball (what upstream's Linux
      # installer picks, so no library patching); aarch64-linux has no
      # musl tarball upstream, only the gnu one, hence autoPatchelfHook
      # there. The binary alone is useless without a node/data dir and
      # reference clones — `scripts/xerj.sh` owns that lifecycle.
      # ------------------------------------------------------------------
      xerjRelease = {
        version = "1.0.0-rc.105";
        assets = {
          "x86_64-linux" = {
            url = "https://github.com/xerj-org/xerj/releases/download/v1.0.0-rc.105/xerj-1.0.0-rc.105-x86_64-unknown-linux-musl.tar.gz";
            hash = "sha256-UpFxJOUG2dJeqg2DhsCU8YpZn90poXuMfAuy3ZuiEUQ=";
          };
          "aarch64-linux" = {
            url = "https://github.com/xerj-org/xerj/releases/download/v1.0.0-rc.105/xerj-1.0.0-rc.105-aarch64-unknown-linux-gnu.tar.gz";
            hash = "sha256-vQMU7Mukr9yR5xylcvaMgPfF08+e8D5dTL3g+rAHnG8=";
          };
        };
      };

      mkXerj =
        pkgs: system:
        let
          asset = xerjRelease.assets.${system};
        in
        pkgs.stdenv.mkDerivation {
          pname = "xerj";
          version = xerjRelease.version;

          # fetchurl (file hash = the release digest), not fetchzip: the
          # tarball's single top directory differs per arch, so unpack
          # into "." and glob for the binary in installPhase.
          src = pkgs.fetchurl {
            inherit (asset) url hash;
          };

          sourceRoot = ".";

          unpackPhase = ''
            runHook preUnpack
            tar -xzf $src
            runHook postUnpack
          '';

          # The aarch64 gnu binary is dynamically linked; the x86_64 musl
          # binary is static and autoPatchelfHook would have nothing to do.
          nativeBuildInputs = pkgs.lib.optionals (system == "aarch64-linux") [
            pkgs.autoPatchelfHook
          ];

          installPhase = ''
            runHook preInstall
            install -Dm755 */xerj $out/bin/xerj
            install -Dm644 */LICENSE $out/share/doc/xerj/LICENSE 2>/dev/null || true
            runHook postInstall
          '';

          meta = {
            description = "XERJ local search engine for AI agents (pinned release tarball)";
            homepage = "https://xerj.org";
            mainProgram = "xerj";
          };
        };

      pkgsFor = system: import nixpkgs { inherit system; };
    in
    {
      packages = forAll (
        system:
        let
          pkgs = pkgsFor system;
        in
        {
          nsh = mkNsh pkgs system;
          xerj = mkXerj pkgs system;
          default = self.packages.${system}.nsh;
        }
      );

      # Smoke check: the pinned CLI actually executes in the nix store
      # environment. This is the cheap "did the bump / hash / patching break
      # nsh" gate; app-level checks arrive with the app (see docs/PLAN.md).
      checks = forAll (
        system:
        let
          pkgs = pkgsFor system;
        in
        {
          nsh-smoke = pkgs.runCommand "pc-tasker-nsh-smoke" { } ''
            ${self.packages.${system}.nsh}/bin/nsh --version > $out
            grep -q "nsh" $out
          '';

          xerj-smoke = pkgs.runCommand "pc-tasker-xerj-smoke" { } ''
            ${self.packages.${system}.xerj}/bin/xerj --version > $out
            grep -q "xerj" $out
          '';
        }
      );

      devShells = forAll (
        system:
        let
          pkgs = pkgsFor system;
          nsh = self.packages.${system}.nsh;
          xerj = self.packages.${system}.xerj;
        in
        {
          default = pkgs.mkShell {
            name = "pc-tasker";

          packages = [
            # --- the app shell -------------------------------------------
            # One `nsh` executable creates, runs, type-checks (`nsh check`),
            # tests (`nsh test`) and packages the app. TSX apps need npm
            # packages never: nsh serves the `nsh` module itself.
            nsh

            # --- Rust (mixed template: TSX UI + Rust core in ext/) -------
            # The plan puts the Tasker core (XML, catalogue, validator,
            # device, MCP) in Rust crates exposed to TSX via nshm. Even for
            # a TSX-only first slice, `nsh package` linking and any
            # `cargo xtask`-style work need the toolchain. See
            # https://nsh.dev/docs/installation#for-apps-written-in-rust
            pkgs.cargo
            pkgs.rustc
            pkgs.rustfmt
            pkgs.clippy
            pkgs.clang
            pkgs.pkg-config
            pkgs.gtk4
            pkgs.webkitgtk_6_0

            # --- phone transfer + verification ---------------------------
            pkgs.android-tools # adb: device discovery, pushes, adb forward/reverse
            pkgs.jdk17 # apksigner/keytool if nsh ever packages for Android; jadx runtime

            # --- Tasker catalogue research (selective, ticket-gated) -----
            # Only for the explicitly-scoped reverse-engineering questions
            # in the wayfinder map. Findings are recorded as verified
            # facts/fixtures, never decompiled code. See AGENTS.md.
            pkgs.jadx

            # --- reference coding (XERJ) ---------------------------------
            # Local search over this repo and over shallow clones of the
            # closest prior art (in .work/ref/, never committed). The node
            # lifecycle, index prefixes and search-before-coding protocol
            # live in scripts/xerj.sh + docs/XERJ.md, not in the shell hook.
            xerj

            # --- everyday tools ------------------------------------------
            pkgs.git
            pkgs.jq
            pkgs.libxml2 # xmllint: inspecting Tasker XML fixtures
          ];

          shellHook = ''
            echo "pc-tasker dev shell"
            echo "  nsh --version                 # Native Shell CLI ($(nsh --version 2>/dev/null || echo MISSING))"
            echo "  nix flake check               # smoke-check the pinned nsh + xerj"
            echo "  adb devices                   # phone/emulator for transfer work"
            echo "  xmllint --format <file.prf.xml>   # inspect a Tasker export"
            echo "  scripts/xerj.sh node-up         # XERJ node for reference coding (docs/XERJ.md)"
            echo "  scripts/xerj.sh search nsh \"<words>\"   # search what we build against"
            echo "app/ is the bare mixed scaffold; still at the wayfinder planning stage."
            echo "The map: https://github.com/Standardised-Computing/pc-tasker/issues/1"
            echo "The plan: docs/PLAN.md — read it before writing code."
            '';
          };
        }
      );
    };
}

{
  nixConfig = {
    extra-substituters = [ "https://fedimint.cachix.org" ];
    extra-trusted-public-keys = [
      "fedimint.cachix.org-1:FpJJjy1iPVlvyv4OMiN5y9+/arFLPcnZhZVVCHCDYTs="
    ];
  };

  inputs = {
    fedimint.url = "github:fedimint/fedimint?rev=9eb6733eeb8c371c015ba1aa35f6dfc717626733";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, fedimint, flake-utils, ... }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        upstream = fedimint.devShells.${system};

        extraShells = builtins.intersectAttrs { crossWasm = null; cross = null; } upstream;

        installHook = ''
          if [ -f "$PWD/misc/git-hooks/pre-commit" ]; then
            hooks_dir="$(git rev-parse --git-path hooks)"
            mkdir -p "$hooks_dir"
            cp "$PWD/misc/git-hooks/pre-commit" "$hooks_dir/pre-commit"
            chmod +x "$hooks_dir/pre-commit"
          fi
        '';
        linkHook = ''
          export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_RUSTFLAGS="''${CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_RUSTFLAGS:-} -C link-arg=-lstdc++"
        '';
      in {
        packages = {
          wasmBundle = fedimint.packages.${system}.wasmBundle;
        };
        devShells = extraShells // {
          default = upstream.default.overrideAttrs (old: {
            shellHook = (old.shellHook or "") + linkHook + installHook;
          });

          # `nix develop .#full` adds Fedimint's own binaries for running a
          # dev federation (`just mprocs`).
          full = upstream.default.overrideAttrs (old: {
            nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [
              fedimint.packages.${system}.devimint
              fedimint.packages.${system}.gateway-pkgs
              fedimint.packages.${system}.fedimint-pkgs
              fedimint.packages.${system}.fedimint-recurringd
              fedimint.packages.${system}.fedimint-recurringdv2
            ];
            shellHook = (old.shellHook or "") + linkHook + installHook;
          });
        };

        # TODO: add `packages.fedimintd-escrow` / `packages.fedimint-escrow-cli`
        # (flakebox/crane, like fedimint's own nix/flakebox.nix) to get hermetic
        # builds, `nix bundle` release artifacts and container images.
      }
    );
}

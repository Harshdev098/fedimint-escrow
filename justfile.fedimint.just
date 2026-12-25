# workaround: https://github.com/casey/just/issues/1669
[private]
default-fedi:
  just default

# check if ulimit is set correctly
check-ulimit:
  #!/usr/bin/env bash
  if [ "$(ulimit -Sn)" -lt "1024" ]; then
      >&2 echo "⚠️  ulimit too small. Run 'ulimit -Sn 1024' to avoid problems running tests"
  fi

cargo_sort_defaults := "-w -g --order package,features,bin,lib,test,bench,dependencies,dev-dependencies,build-dependencies"
taplo_opts := "-o indent_string=\"    \""

cargo-sort-fix *ARGS="":
  cargo sort {{cargo_sort_defaults}} {{ARGS}}
  shopt -s globstar && RUST_LOG=taplo=warn taplo fmt {{taplo_opts}} -- **/Cargo.toml

cargo-sort-check *ARGS="":
  cargo sort {{cargo_sort_defaults}} --check {{ARGS}}
  shopt -s globstar && RUST_LOG=taplo=warn taplo fmt {{taplo_opts}} --check -- **/Cargo.toml

mprocs *PARAMS: check-ulimit
  ./scripts/dev/mprocs/run.sh {{PARAMS}}

# exit mprocs session
exit-mprocs:
  mprocs --ctl '{c: quit}' --server 127.0.0.1:4050

final-ci-check: ci-lint ci-clippy ci-build ci-test ci-docs

ci-lint:
  #!/usr/bin/env bash
  set -euo pipefail
  bash scripts/ci/check-fedimint-pin.sh
  env NO_STASH=true ./misc/git-hooks/pre-commit
  just crap

ci-clippy:
  #!/usr/bin/env bash
  set -euo pipefail
  cargo fetch --locked
  just clippy

ci-build:
  #!/usr/bin/env bash
  set -euo pipefail
  cargo fetch --locked
  cargo build --locked --workspace --all-targets

ci-test:
  #!/usr/bin/env bash
  set -euo pipefail
  ulimit -Sn 4096 || true
  cargo nextest run --locked --workspace
  cargo test --locked --workspace --doc

ci-docs:
  #!/usr/bin/env bash
  set -euo pipefail
  RUSTDOCFLAGS="-D warnings" cargo doc --locked --workspace --no-deps

ci-wasm:
  #!/usr/bin/env bash
  set -euo pipefail
  nix develop .#crossWasm -c cargo fetch --locked
  nix develop .#crossWasm -c cargo build --locked --lib \
    --target wasm32-unknown-unknown -p fedimint-escrow-common
  # the client may not build for the browser yet: warn, don't fail (same as CI)
  nix develop .#crossWasm -c cargo build --locked --lib \
    --target wasm32-unknown-unknown -p fedimint-escrow-client \
    || echo "warning: fedimint-escrow-client does not build for wasm yet"

ci-mobile:
  #!/usr/bin/env bash
  set -euo pipefail
  nix develop .#cross -c cargo fetch --locked
  for target in aarch64-linux-android armv7-linux-androideabi x86_64-linux-android; do
    nix develop .#cross -c cargo build --locked --lib --target "$target" \
      -p fedimint-escrow-common -p fedimint-escrow-client
  done

ci-audit:
  cargo audit || true

# build the binaries for release
r-build:
    #!/usr/bin/env bash
    set -euo pipefail
    cargo build --release --locked \
        --bin fedimintd \
        --bin fedimint-cli

# build .deb and .rpm from the binaries in target/release (needs nfpm)
package-linux version="0.0.0-dev":
  scripts/release/package-linux.sh target/release {{version}} dist-packages

# install the packages from dist-packages in clean containers (needs Docker)
test-packages:
  scripts/release/test-packages.sh dist-packages

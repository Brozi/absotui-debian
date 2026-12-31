#!/usr/bin/env bash
set -euo pipefail

# Passed automatically by Brozi/make-deb's reusable workflow
: "${DEB_PACKAGE_NAME:?Set DEB_PACKAGE_NAME to the Debian package name}"
: "${DEB_SOURCE_DIR:?Set DEB_SOURCE_DIR to the staging directory}"

# --- Package-specific settings ---
# Override BIN_NAME if the compiled binary differs from package_name (e.g. ripgrep -> rg)
BIN_NAME="${BIN_NAME:-${DEB_PACKAGE_NAME}}"
RUST_TOOLCHAIN="${RUST_TOOLCHAIN:-stable}"

# Build-time system dependencies (add C library -dev packages here as needed)
APT_PACKAGES=(build-essential pkg-config)
# APT_PACKAGES+=(libssl-dev libgit2-dev)

# Cargo build flags (drop --locked if upstream does not commit Cargo.lock;
# add --bin "${BIN_NAME}" for workspaces or --features "..." as needed)
CARGO_ARGS=(--locked --release)
# ---------------------------------

apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
  "${APT_PACKAGES[@]}"

CARGO_ENV="${CARGO_HOME:-$HOME/.cargo}/env"
if [[ -f "${CARGO_ENV}" ]]; then
  # shellcheck source=/dev/null
  source "${CARGO_ENV}"
fi

if ! command -v rustup >/dev/null 2>&1; then
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs |
    sh -s -- -y --profile minimal --default-toolchain none
  # shellcheck source=/dev/null
  source "${CARGO_ENV}"
fi

rustup toolchain install "${RUST_TOOLCHAIN}" --profile minimal

(
  cd upstream
  cargo +"${RUST_TOOLCHAIN}" build "${CARGO_ARGS[@]}"
)

rm -rf "${DEB_SOURCE_DIR}"
install -Dm755 "upstream/target/release/${BIN_NAME}" \
  "${DEB_SOURCE_DIR}/usr/bin/${BIN_NAME}"

# Optional package assets (uncomment and adjust paths per repository):
install -Dm644 "upstream/config.example.toml" \
  "${DEB_SOURCE_DIR}/usr/share/doc/${DEB_PACKAGE_NAME}/examples/config.example.toml"
install -Dm644 "upstream/linux/${BIN_NAME}.desktop" \
  "${DEB_SOURCE_DIR}/usr/share/applications/${BIN_NAME}.desktop"
install -Dm644 "upstream/linux/${BIN_NAME}.svg" \
  "${DEB_SOURCE_DIR}/usr/share/icons/hicolor/scalable/apps/${BIN_NAME}.svg"

test -x "${DEB_SOURCE_DIR}/usr/bin/${BIN_NAME}"

#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"
OUTPUT_DIR="${1:-$PROJECT_DIR/dist/arch}"
IMAGE="${ARCH_BUILD_IMAGE:-archlinux:base-devel}"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf -- "$TMP_DIR"' EXIT

fail() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

[[ -f "$PROJECT_DIR/version.mk" ]] || fail "version.mk not found in repository root: $PROJECT_DIR"
[[ -f "$PROJECT_DIR/pkg.mk" ]] || fail "pkg.mk not found. This script must run from an YeetMouse source checkout."
[[ -f "$PROJECT_DIR/pkg/arch/PKGBUILD.template" ]] || fail "pkg/arch/PKGBUILD.template not found"

if [[ -n "${CONTAINER_ENGINE:-}" ]]; then
  ENGINE="$CONTAINER_ENGINE"
elif command -v docker >/dev/null 2>&1; then
  ENGINE=docker
elif command -v podman >/dev/null 2>&1; then
  ENGINE=podman
else
  fail "Docker or Podman is required (or set CONTAINER_ENGINE)."
fi
command -v "$ENGINE" >/dev/null 2>&1 || fail "Container engine '$ENGINE' was not found in PATH."

mkdir -p "$OUTPUT_DIR" "$TMP_DIR/out"
OUTPUT_DIR="$(cd -- "$OUTPUT_DIR" && pwd)"

printf 'Building Arch packages from %s using %s (%s)\n' "$PROJECT_DIR" "$ENGINE" "$IMAGE"

"$ENGINE" run --rm \
  -v "$PROJECT_DIR:/src:ro" \
  -v "$TMP_DIR/out:/out" \
  "$IMAGE" bash -Eeuc '
    pacman -Syu --noconfirm
    pacman -S --needed --noconfirm glfw

    cat >> /etc/makepkg.conf <<"PACKAGER_EOF"
PACKAGER="dsys1100 <d@310804.xyz>"
PACKAGER_EOF

    useradd --create-home builder
    mkdir -p /build
    cp -a /src/. /build/
    chown -R builder:builder /build

    TEMPLATE=/build/pkg/arch/PKGBUILD.template
    if [[ -f "$TEMPLATE" ]]; then
      sed -i "1c\\# Maintainer: dsys1100 <d@310804.xyz>" "$TEMPLATE"

      # Do not emit the optional debug split package, even if the fork still
      # carries that stanza in its PKGBUILD template.
      awk '\''
        /^pkgname=/ {
          gsub(/\047yeetmouse-debug\047/, "", $0)
          gsub(/"yeetmouse-debug"/, "", $0)
        }
        /^package_yeetmouse-debug[[:space:]]*\(\)[[:space:]]*\{/ { skip=1; next }
        skip && /^[[:space:]]*}[[:space:]]*$/ { skip=0; next }
        !skip { print }
      '\'' "$TEMPLATE" > "$TEMPLATE.tmp"
      mv "$TEMPLATE.tmp" "$TEMPLATE"
    fi

    su builder -s /bin/bash -c "cd /build && make pkgarch"

    find /build -type f -name "*.pkg.tar.*" ! -name "*.sig" -exec cp -f -t /out/ {} +
  '

shopt -s nullglob
PKGS=("$TMP_DIR/out"/*.pkg.tar.*)
((${#PKGS[@]} > 0)) || fail "No Arch packages were produced. Check make pkgarch output."
cp -f -- "${PKGS[@]}" "$OUTPUT_DIR/"
printf 'Arch packages copied to %s:\n' "$OUTPUT_DIR"
printf '  %s\n' "${PKGS[@]##*/}"

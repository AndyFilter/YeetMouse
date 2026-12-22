#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"
mv $PROJECT_DIR/pkg/debian $PROJECT_DIR/debian
OUTPUT_DIR="${1:-$PROJECT_DIR/dist/deb}"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf -- "$TMP_DIR"' EXIT

fail() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

[[ -f "$PROJECT_DIR/version.mk" ]] || fail "version.mk not found in repository root: $PROJECT_DIR"
[[ -f "$PROJECT_DIR/debian/control" ]] || fail "debian/control not found. Extract the packaging overlay into the YeetMouse repository root."

read_make_var() {
  local name="$1"
  sed -nE "s/^[[:space:]]*${name}[[:space:]]*:?=[[:space:]]*([^[:space:]#]+).*$/\\1/p" "$PROJECT_DIR/version.mk" | head -n1 | tr -d '\r'
}

VERSION="$(read_make_var YEETMOUSE_VERSION)"
DKMS_NAME="$(read_make_var DKMS_NAME)"
[[ -n "$VERSION" ]] || fail "Could not read YEETMOUSE_VERSION from version.mk"
[[ -n "$DKMS_NAME" ]] || fail "Could not read DKMS_NAME from version.mk"
[[ "$VERSION" =~ ^[0-9][0-9A-Za-z.+:~_-]*$ ]] || fail "Unexpected upstream version: $VERSION"

for cmd in dpkg-buildpackage dpkg-architecture make; do
  command -v "$cmd" >/dev/null 2>&1 || fail "Missing '$cmd'. Install Debian packaging build dependencies."
done

mkdir -p "$OUTPUT_DIR"
OUTPUT_DIR="$(cd -- "$OUTPUT_DIR" && pwd)"
WORK_DIR="$TMP_DIR/yeetmouse"
mkdir -p "$WORK_DIR"

# Copy the checked-out repository, including uncommitted packaging changes,
# but exclude VCS metadata and previous build artifacts.
cp -a "$PROJECT_DIR/." "$WORK_DIR/"
rm -rf -- "$WORK_DIR/.git" "$WORK_DIR/dist" "$WORK_DIR/pkg/build"

# Create a fresh changelog using the version from version.mk.
DEBEMAIL="${DEBEMAIL:-d@310804.xyz}"
cat > "$WORK_DIR/debian/changelog" <<CHANGELOG
yeetmouse (${VERSION}-1) unstable; urgency=medium

  * Build split YeetMouse packages from the checked-out source.

 -- dsys1100 <$DEBEMAIL>  $(date -R)
CHANGELOG

printf 'Building YeetMouse %s (DKMS name: %s) from %s\n' "$VERSION" "$DKMS_NAME" "$PROJECT_DIR"
(
  cd "$WORK_DIR"
  dpkg-buildpackage -us -uc -b
)

shopt -s nullglob
DEBS=("$TMP_DIR"/*.deb)
((${#DEBS[@]} > 0)) || fail "dpkg-buildpackage completed without producing .deb files"
cp -f -- "${DEBS[@]}" "$OUTPUT_DIR/"
printf 'Debian packages copied to %s:\n' "$OUTPUT_DIR"
printf '  %s\n' "${DEBS[@]##*/}"

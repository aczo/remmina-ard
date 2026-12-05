#!/usr/bin/env bash
# build.sh — one-shot build of the Remmina ARD plugin.
#
# Clones Remmina at the requested release tag into ./remmina/, overlays
# the ARD plugin sources (the whole ./src directory, including its
# distro-agnostic CMakeLists.txt) onto remmina/plugins/ard, configures
# against standard system packages, and builds ONLY the
# remmina-plugin-ard target.
#
# Usage:
#   ./build.sh [VERSION]      # remmina release to build against
#                             # "1.4.44" (default), "1.4.43", "v1.4.43" …
#
# Requirements (Ubuntu 22.04 / 24.04, install via apt):
#   build-essential cmake git pkg-config
#   libgtk-3-dev libssl-dev zlib1g-dev
#   libavutil-dev libavcodec-dev libswscale-dev
#   (plus whatever Remmina's top-level configure requires — e.g.
#    libsecret-1-dev, libgstreamer1.0-dev; see Remmina's build docs)
#
# Custom sysroot / non-system packages: export the usual environment
# before running, e.g.
#   export PKG_CONFIG_PATH=/opt/prefix/lib/pkgconfig:$PKG_CONFIG_PATH
#   export CMAKE_PREFIX_PATH=/opt/prefix:$CMAKE_PREFIX_PATH
# Extra CMake options (escape hatch):
#   export CMAKE_EXTRA_FLAGS="-DWITH_FREERDP3=ON -DWinPR_DIR=..."
#
# Output:  ./build/plugins/ard/remmina-plugin-ard.so
# Re-runnable: cleans ./remmina and ./build on every run.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORKSPACE=$SCRIPT_DIR         #"$(dirname "$SCRIPT_DIR")"

VERSION="${1:-1.4.44}"
TAG="v${VERSION#v}"

PLUGIN_SRC="$WORKSPACE/src"
REMMINA_SRC="$SCRIPT_DIR/remmina"
BUILD_DIR="$SCRIPT_DIR/build"
REPO="https://gitlab.com/Remmina/Remmina.git"

die() { echo "ERROR: $*" >&2; exit 1; }

# ── preflight ─────────────────────────────────────────────────────────
[ -d "$PLUGIN_SRC" ] || die "plugin sources not found: $PLUGIN_SRC"
for c in git cmake make pkg-config; do
    command -v "$c" >/dev/null 2>&1 || die "missing tool: $c"
done
for pc in libavutil libavcodec libswscale; do
    pkg-config --exists "$pc" 2>/dev/null \
        || die "$pc.pc not found — apt install the FFmpeg -dev packages (lib${pc#lib}-dev), or point PKG_CONFIG_PATH at them"
done
echo "==> Remmina $TAG | FFmpeg swscale $(pkg-config --modversion libswscale) / avcodec $(pkg-config --modversion libavcodec) / avutil $(pkg-config --modversion libavutil)"

# ── 1. clean ──────────────────────────────────────────────────────────
rm -rf "$REMMINA_SRC" "$BUILD_DIR"

# ── 2. clone remmina at the requested release ─────────────────────────
git clone --branch "$TAG" --depth 1 "$REPO" "$REMMINA_SRC"

# ── 3. overlay the ARD plugin ─────────────────────────────────────────
# src/ carries its own CMakeLists.txt, so a plain copy is enough.
cp -a "$PLUGIN_SRC" "$REMMINA_SRC/plugins/ard"
# A fresh Remmina checkout has no ARD registration — add it:
if ! grep -q 'add_subdirectory(ard)' "$REMMINA_SRC/plugins/CMakeLists.txt"; then
    echo 'add_subdirectory(ard)' >> "$REMMINA_SRC/plugins/CMakeLists.txt"
fi

# ── 4. configure ──────────────────────────────────────────────────────
# shellcheck disable=SC2086
cmake -S "$REMMINA_SRC" -B "$BUILD_DIR" \
    -DCMAKE_BUILD_TYPE=Release \
    -DWITH_NEWS=OFF -DWITH_STATS=OFF -DWITH_TIP=OFF \
    -DWITH_MANPAGES=OFF -DWITH_ICON_CACHE=OFF -DWITH_PYTHONLIBS=OFF \
    ${CMAKE_EXTRA_FLAGS:-}

# ── 5. build only the plugin ──────────────────────────────────────────
make -C "$BUILD_DIR" remmina-plugin-ard -j"$(nproc)"

# ── 6. verify ─────────────────────────────────────────────────────────
PLUGIN_SO="$BUILD_DIR/plugins/ard/remmina-plugin-ard.so"
[ -f "$PLUGIN_SO" ] || die "expected artifact missing: $PLUGIN_SO"
if LD_LIBRARY_PATH= ldd "$PLUGIN_SO" | grep -q "not found"; then
    ldd "$PLUGIN_SO" | grep "not found" >&2
    die "unresolved dependencies — install the runtime packages or set LD_LIBRARY_PATH"
fi
echo "==> OK: $PLUGIN_SO"

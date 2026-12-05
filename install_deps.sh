#!/usr/bin/env bash
# install_deps.sh — install build dependencies for the Remmina ARD plugin.
#
# Installs, from standard Ubuntu repositories only (22.04 / 24.04).
#
# NOTE: build.sh configures the WHOLE Remmina tree (cmake -S remmina) even
# though only remmina-plugin-ard is built.  In Remmina's CMake,
# find_suggested_package() means "required but can be disabled" — the
# WITH_<PKG> option defaults to ON and then calls find_package(... REQUIRED).
# Since build.sh passes no -DWITH_*=OFF flags for these, every one of the
# packages below marked [configure] is needed to get through the cmake
# configure step on a clean system.
#
#   Toolchain (build.sh preflight + git clone / cmake / make):
#     build-essential  cmake  git  pkg-config  gettext
#
#   [configure] Remmina hard requirements (CMakeLists.txt REQUIRED):
#     libgtk-3-dev      GLib + GTK3
#     libsodium-dev     sodium
#
#   [configure] Remmina "suggested" = required-unless-disabled:
#     libssh-dev                    LIBSSH   (src + plugins)
#     libgcrypt20-dev               GCRYPT
#     libavahi-client-dev           Avahi    (client + common + ui-gtk3)
#     libavahi-common-dev
#     libavahi-ui-gtk3-dev
#     libvte-2.91-dev               VTE      (WITH_VTE=ON)
#     libayatana-appindicator3-dev  APPINDICATOR (required, FATAL if missing)
#     libjson-glib-dev              JSONGLIB (required)
#     libcurl4-openssl-dev          CURL     (required)
#     libpcre2-dev                  PCRE2    (required)
#     libvncserver-dev              LIBVNCSERVER (vnc plugin)
#     libwebkit2gtk-4.1-dev         WEBKIT2GTK   (www plugin; 4.0 on 22.04)
#     libsoup2.4-dev                LIBSOUP      (required by www plugin)
#     libspice-client-gtk-3.0-dev   Spice
#     libspice-client-glib-2.0-dev
#     libspice-protocol-dev         (spice/enums.h)
#     libsecret-1-dev               Libsecret (plugins/secret)
#
#   ARD plugin requirements (plugins/ard/CMakeLists.txt + sources):
#     libavutil-dev  libavcodec-dev  libswscale-dev   (FFmpeg, REQUIRED)
#     libpulse-dev                                (PulseAudio, REQUIRED)
#     libssl-dev                                  (OpenSSL crypto in ard_crypto.c)
#     zlib1g-dev                                  (zlib.h used by the plugin)
#
# Optional Remmina plugins whose WITH_* option defaults to OFF (FreeRDP/rdp,
# x2go, gvnc, kwallet, st, xdmcp, nx) and the python wrapper (disabled by
# build.sh via -DWITH_PYTHONLIBS=OFF) need nothing extra.
#
# Usage:  sudo ./install_deps.sh

set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: please run as root, e.g.:  sudo $0" >&2
    exit 1
fi

PKGS=(
    # ── toolchain & helpers ──────────────────────────────────────────
    build-essential
    cmake
    git
    pkg-config
    gettext                        # msgfmt for the (default-ON) translations

    # ── Remmina hard requirements ────────────────────────────────────
    libgtk-3-dev
    libsodium-dev

    # ── Remmina "suggested" packages (required unless disabled) ──────
    libssh-dev
    libgcrypt20-dev
    libavahi-client-dev
    libavahi-common-dev
    libavahi-ui-gtk3-dev
    libvte-2.91-dev
    libayatana-appindicator3-dev
    libjson-glib-dev
    libcurl4-openssl-dev
    libpcre2-dev
    libvncserver-dev
    libsecret-1-dev

    # ── ARD plugin requirements ──────────────────────────────────────
    libavutil-dev
    libavcodec-dev
    libswscale-dev
    libpulse-dev
    libssl-dev
    zlib1g-dev
)

# WebKit2GTK: 4.1 on Ubuntu 24.04+, fall back to 4.0 on 22.04.
if apt-cache show libwebkit2gtk-4.1-dev >/dev/null 2>&1; then
    PKGS+=(libwebkit2gtk-4.1-dev)
elif apt-cache show libwebkit2gtk-4.0-dev >/dev/null 2>&1; then
    PKGS+=(libwebkit2gtk-4.0-dev)
else
    echo "ERROR: neither libwebkit2gtk-4.1-dev nor libwebkit2gtk-4.0-dev found." >&2
    echo "       (Remmina's WWW plugin needs it at configure time; you could" >&2
    echo "        instead build with CMAKE_EXTRA_FLAGS=\"-DWITH_WWW=OFF\")" >&2
    exit 1
fi
# libsoup: the www plugin's FindLIBSOUP tries soup-3.0 then soup-2.4; on
# 24.04 only the 2.4 -dev package ships the linker symlink it needs.
PKGS+=(libsoup2.4-dev)

# Spice client libs (suggested → required at configure time).
PKGS+=(libspice-client-gtk-3.0-dev libspice-client-glib-2.0-dev libspice-protocol-dev)

echo "==> apt-get update"
apt-get update

echo "==> Installing ${#PKGS[@]} packages"
DEBIAN_FRONTEND=noninteractive apt-get install -y "${PKGS[@]}"

echo
echo "==> Verifying required pkg-config modules…"
FAIL=0

check_pc() {  # check_pc <module>... — OK if ANY listed module exists
    local mods=("$@") m
    for m in "${mods[@]}"; do
        if pkg-config --exists "$m" 2>/dev/null; then
            echo "    OK   $m $(pkg-config --modversion "$m")"
            return 0
        fi
    done
    echo "    MISSING: one of ${mods[*]}" >&2
    FAIL=1
}

# ARD plugin (hard)
check_pc libavutil libavcodec libswscale libpulse openssl
# Remmina configure-time requirements
check_pc libssh
check_pc vte-2.91
check_pc json-glib-1.0
check_pc libcurl
check_pc libpcre2-8
check_pc avahi-client
check_pc libvncserver
check_pc libsecret-1
check_pc spice-client-gtk-3.0
# alternatives: ayatana OR classic appindicator; webkit 4.1 OR 4.0;
# libsoup 2.4 OR 3.0 (FindLIBSOUP accepts soup-3.0 or soup-2.4)
check_pc ayatana-appindicator3-0.1 appindicator3-0.1
check_pc webkit2gtk-4.1 webkit2gtk-4.0
check_pc libsoup-2.4 libsoup-3.0

for tool in gcc make cmake git pkg-config msgfmt; do
    command -v "$tool" >/dev/null 2>&1 || { echo "    MISSING: $tool" >&2; FAIL=1; }
done

if [ "$FAIL" -ne 0 ]; then
    echo "ERROR: some dependencies are missing." >&2
    exit 1
fi

echo "==> All dependencies installed. You can now run ./build.sh"
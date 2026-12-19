# Remmina Apple Remote Desktop Plugin

Apple Remote Desktop (macOS Screen Sharing) protocol plugin for
[Remmina](https://gitlab.com/Remmina/Remmina), including the
High-Performance `enc1103` cipher transport and the SRTP H.264 (AVC)
media path (single tile). Implemented in C with local Qwen 3.8 27B;
based on the work, concepts and findings of the 
[iShareScreen](https://github.com/renegadelink/iShareScreen) project.

**What you get:** one self-contained plugin file,
`remmina-plugin-ard.so` (plus two optional icon SVGs). No bundled
libraries — it uses the target machine's own GTK, OpenSSL, zlib and
FFmpeg runtime packages. The plugin is loaded by Remmina via
`dlopen()` at startup.

![Remmina with the ARD plugin connected to a Mac: a 4K video streaming over the H.264 media path](media/remmina_ard.jpg)

*Remmina connected to a Mac via the ARD plugin — smooth video over the H.264 media path and 48kHz audio.*

## Prebuilt plugin

Two prebuilt versions of `remmina-plugin-ard.so` are provided, one for
each supported Remmina release:

- `release/1.4.43/remmina-plugin-ard.so` — for Remmina 1.4.43
- `release/1.4.44/remmina-plugin-ard.so` — for Remmina 1.4.44

Pick the one matching your Remmina version. The prebuilt binaries may
still require installing dependencies on your system — on Ubuntu, run
`sudo ./install_deps.sh` (it also pulls in the needed runtime libraries).

To use a prebuilt plugin, it is sufficient to copy it into Remmina's
user plugin directory:

    mkdir -p "$HOME/.config/remmina/plugins"
    cp release/1.4.44/remmina-plugin-ard.so "$HOME/.config/remmina/plugins/"

Then restart Remmina — the Apple Remote Desktop protocol will be
available in the protocol dropdown.

## Building from source

Prefer building yourself (e.g. your Remmina version is not covered by
the prebuilts, or you want the latest changes)? Two steps:

1. Install the build dependencies:

       sudo ./install_deps.sh

   This script was verified on **Ubuntu 24.04** and installs everything
   from standard repositories. On other distributions (or older Ubuntu
   releases) it may need some tweaking — the required packages are
   listed at the top of the script.

2. Build the plugin:

       ./build.sh

   By default it builds against Remmina 1.4.44; pass a different release
   as the first argument if needed (e.g. `./build.sh 1.4.43`). The
   result is `build/plugins/ard/remmina-plugin-ard.so` — install it as
   described in the [Prebuilt plugin](#prebuilt-plugin) section above
   (copy it into `$HOME/.config/remmina/plugins`).

Note: the build clones the Remmina source tree and needs network
access; `build/` and `remmina/` are recreated from scratch on every run.

## Remote audio (optional): libfdk-aac

Audio decoding uses the Fraunhofer FDK-AAC library, which is **not
available in the standard repositories of many distributions** (it is
non-free, so it is excluded from e.g. Ubuntu/Debian main). The plugin
loads it at runtime with `dlopen()`, so it builds and runs fine without
it — video and the GUI are unaffected, only remote audio stays off.

If you want sound, build and install libfdk-aac from source:
instructions are described in [FDK_AAC.md](FDK_AAC.md).

## License

**GPL-2.0-or-later** (with the OpenSSL linking exception Remmina plugins
carry) — the same license as the Remmina host. See `LICENSE` (GPL-2.0
text) and `LICENSE.OpenSSL` (the OpenSSL/SSLeay exception texts) for the
full license texts.

This plugin is based on the work, uses concepts and findings of the
[iShareScreen](https://github.com/renegadelink/iShareScreen) project
written in python (AGPL-3.0-or-later).

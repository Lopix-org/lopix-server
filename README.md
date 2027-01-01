# Lopix Server

Lopix Server gives X11 applications a local display on x86-64 Linux. Run
a headless display for tests, open a nested display in a window or use a
dedicated Linux seat for experimental native output.

**Development release.** Start with software rendering. Application
compatibility varies, and hardware support depends on the driver, display
and input devices. This server provides the X11 display. Window placement
and decorations require a separate window manager.

## Install

On Arch Linux, CachyOS, Debian 13, Ubuntu 24.04 and 26.04,
Fedora 44 and 45, and OpenMandriva Rock and ROME:

```sh
curl -fsSL https://lopix.org/install.sh | sh -s -- server
```

This installs only the server. To use it in your own desktop, read the
[guide for desktops](docs/desktops.md).

## Build from source

Use GNU Make and FicshScript 26.3.4.2 with its matching standard library.
Set `FICSH_ROOT` to the directory containing `std`. Set `FICSHC` to the
compiler executable if it is outside `$FICSH_ROOT/build` and your path.
Install libdrm, GBM, libxshmfence, pixman, Cairo and a monospace font.
Install `xdpyinfo` for the first connection test.

```sh
make
make check
```

## Connect your first client

Choose an unused display number and a new authority file. From the
repository root, start a server that needs no physical display.

```sh
build/lopix-server :91 --headless --software --width 1280 --height 800 \
  --auth-out "$PWD/build/X91.auth"
```

Wait for `Lopix ready on :91`. In another terminal in the same directory,
run

```sh
DISPLAY=:91 XAUTHORITY="$PWD/build/X91.auth" xdpyinfo
```

Look for vendor `Lopix` and dimensions `1280x800`. A headless display
has no visible window. Press Ctrl+C in the first terminal to stop it.
To see an application, follow the [nested display guide](docs/guide.md).

**Share the display only with trusted programs.** Clients on the same
X11 display can read the screen, observe input and access each other's
windows and selections. Run as a normal user and keep the authority
file private.

## More

- [Use the server in your own desktop](docs/desktops.md)
- [Run a visible display, choose outputs and troubleshoot](docs/guide.md)
- [Server manual](docs/lopix-server.1) and [native display checker](docs/lopix-display-check.1)
- [Contributing to Lopix Server](CONTRIBUTING.md)

## License

Copyright © 2026 Gavin X. The [MIT License](LICENSE) covers the original
code, documentation and reusable artwork. See [NOTICE](NOTICE) for
permissions covering official logos and wordmarks.

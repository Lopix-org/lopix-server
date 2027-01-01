# Lopix Server changes

## Unreleased

- Moving the pointer no longer takes the refresh away from a picture that is being painted. Windows that were dragged lost every second refresh.

## 1.0.0-alpha.4

There are now packages for Debian 13, Ubuntu 24.04 and 26.04, Fedora 44 and 45, and OpenMandriva Rock and ROME, next to Arch Linux and CachyOS.

The package now brings `libXrandr`, which `lopix-display-check` needs.

## 1.0.0-alpha.3

Lopix Server is now a package of its own, with its own releases, so any X11 desktop can use it. The [guide for desktops](docs/desktops.md) has a complete session script.

The server supports X11 clients on headless, nested and native Linux displays, with software and hardware rendering paths.

See the [server overview](README.md) for display modes and the [nested display guide](docs/guide.md) for a first session.

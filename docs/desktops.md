# Use Lopix Server in your desktop

Lopix Server is a package of its own. Any desktop or window manager for X11
can start it instead of Xorg. It places no windows and draws no title bars,
so your window manager keeps that job.

Output on a real screen is **experimental**. Offer it beside your normal
session until it works on the hardware of your users.

## Install it

On Arch Linux, CachyOS, Debian 13, Ubuntu 24.04 and 26.04,
Fedora 44 and 45, and OpenMandriva Rock and ROME:

```sh
curl -fsSL https://lopix.org/install.sh | sh -s -- server
```

Add `composite` to the command for [Lopix Composite](https://github.com/Lopix-org/lopix-composite),
which is optional. In your own package, depend on `lopix-server`. The server has its own versions and
releases, and doesn't need any other part of Lopix.

## Try your window manager

From an X11 session, open the server in a window.

```sh
lopix-server :92 --nested --auth-out /tmp/X92.auth
```

Wait for `Lopix ready on :92`. Start your window manager in a second terminal.

```sh
DISPLAY=:92 XAUTHORITY=/tmp/X92.auth your-window-manager
```

For automatic tests, use `--headless --software` instead of `--nested`.
That needs no screen and no graphics card.

## Start a session

This script starts the server on the screen, waits until it is ready and runs
your desktop. When the desktop ends, the server ends too.

```sh
#!/bin/sh
# your-session [SERVER OPTIONS...]
set -eu
[ $# -gt 0 ] || set -- --native /dev/dri/card0
number=20
while [ -e /tmp/.X11-unix/X$number ]; do number=$((number + 1)); done
folder=$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/your-session.XXXXXX")
lopix-server :$number "$@" --no-reset --auth-out "$folder/auth" >"$folder/log" 2>&1 &
server=$!
trap 'kill $server 2>/dev/null || :; wait $server || :; rm -rf "$folder"' EXIT
trap 'exit 1' HUP INT TERM
until grep -q "^Lopix ready on :$number" "$folder/log" 2>/dev/null; do
    kill -0 $server 2>/dev/null || { cat "$folder/log" >&2; exit 1; }
    sleep 0.1
done
export DISPLAY=:$number XAUTHORITY="$folder/auth"
# lopix-composite &
your-window-manager
```

The server takes the screen and the input devices through libseat, so it runs
as the user, without root. A computer with two graphics cards can have its
screen on another card than `card0`. Look in `/dev/dri`.

For the login screen, put an entry in `/usr/share/wayland-sessions`, **not** in
`/usr/share/xsessions`. Login managers start Xorg first for everything in
`xsessions`, and then two servers want the same screen.

```ini
[Desktop Entry]
Type=Application
Name=Your desktop (Lopix Server)
Exec=/usr/bin/your-session
DesktopNames=YourDesktop
```

Leave a way back to a text console while you test. Ctrl+Alt+F1 to
Ctrl+Alt+F12 switch between them.

## Good to know

- `man lopix-server` lists every option, such as the monitor size, the
  keyboard layout and the renderer.
- Monitors are set up with RandR, so `xrandr` and your own settings program work.
- `lopix-display-check` tests the output of a single monitor.
- Something that works on Xorg and not here is a bug.
  [Report it](https://github.com/Lopix-org/lopix-server/issues) with the log
  and the program.

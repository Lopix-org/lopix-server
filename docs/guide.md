# Run an X11 application in a window

A nested Lopix display is a window on your current X11 display.
Programs you start inside it see their own screen, keyboard and pointer.
Use this mode to try an application without changing the host's monitor
configuration.

## Start the display

[Build the server](../README.md) and install libX11 and `xmessage`.
Use a terminal with access to a 24-bit TrueColor X11 display. Keep the
parent's `DISPLAY` and `XAUTHORITY` values in this terminal.

From the repository root, choose an unused number and a new file for
the nested display.

```sh
build/lopix-server :92 --nested --software --width 960 --height 600 \
  --auth-out "$PWD/build/X92.auth"
```

Wait for `Lopix ready on :92`. In a second terminal in the same directory,
open a message box inside that window.

```sh
DISPLAY=:92 XAUTHORITY="$PWD/build/X92.auth" xmessage 'Hello, Lopix'
```

Click **okay** to close the message. To try another X11 client, replace
`xmessage 'Hello, Lopix'` with its command. Point each client at the
nested display. Changing the display alone does not isolate files, the
network or session services. Use a disposable environment for untrusted
software.

Press Ctrl+C in the first terminal when finished. A clean shutdown removes
the temporary authority file and frees the display number.

## Adjust the display

| Goal | What to change at startup |
| --- | --- |
| Run without a host X11 display | Replace `--nested` with `--headless`. |
| Set a virtual refresh rate | Add `--refresh 75` for 75 Hz. |
| Select a keyboard layout | Add `--layout de` or `--layout 'us(intl)'`. Named layouts require libxkbcommon and system XKB data. |
| Keep changes after the last client exits | Add `--no-reset`. Normally the display restores the startup layout. |
| Compare rendering paths | Start with `--software`. Omit it to allow automatic device selection. |

For two virtual monitors, replace both size options with one `--output` per
monitor. This places an 800 × 600 screen to the left of
a 640 × 480 screen. The last pair in each argument gives the physical size
in millimeters.

```sh
build/lopix-server :93 --headless --software --auth-out "$PWD/build/X93.auth" \
  --output HDMI-1,800x600+0+0,270x203 --output DP-1,640x480+800+0,217x163
```

In a second terminal, run the following to check the arrangement.

```sh
DISPLAY=:93 XAUTHORITY="$PWD/build/X93.auth" xrandr --query
```

## Resolve common problems

- **Display number in use** — Choose another number. Update both client
  variables to match the server's startup message. Leave active display
  locks and sockets alone.
- **Cannot create private authority file** — Provide a fresh path in a
  directory you own. An explicit `--auth-out` path must not already exist.
- **Cannot open the nested host** — Verify the parent session works with
  `xdpyinfo` before launching Lopix. Check that the first terminal still
  has the parent's credentials.
- **Client opens elsewhere** — Check the client's environment. Some
  programs reuse an existing instance through the session bus. Use
  `xmessage` or `xdpyinfo` to check the display independently.

## Native output

`--native` takes control of displays and input on a Linux seat. Use a
dedicated test session outside your desktop, with libseat, libinput,
libudev and an accessible DRM card. Leave a way to return to a console.
Ctrl+Alt+F1 through Ctrl+Alt+F12 can switch virtual terminals. Locking the
desktop leaves other console logins active, so sign out of them when done.

Run `make build/lopix-display-check` to build a single-monitor diagnostic.
The [checker manual](lopix-display-check.1) explains how to use it on an
existing native display. A successful software or virtual display test
cannot establish the behavior of your physical monitor.

## Native mouse input

Once a relative mouse is active, a separate reader can collect motion and
button reports while the server waits for a frame. Reports keep their
libinput timestamps. Games using XI 2.1 or later can receive raw reports
immediately on an idle connection. The X11 thread still applies cursor
movement, confinement, grabs and window events in order.

A device change, another kind of input, a full queue or pending output on
the connection can defer delivery to the X11 thread. Older clients and
recorded sessions use ordered delivery throughout. Nested displays use
the host's input path.

Run `make input-devices INPUT_CLIENTS=mouse` to test this on an isolated
display. The client reads raw motion and buttons while a simulated
renderer waits for the client's next X request.

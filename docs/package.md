# Lopix Server

Lopix Server provides a local X11 display. To try it without taking over
a monitor, choose an unused display number and run as a normal user.

```sh
lopix-server :91 --headless --software
```

Wait for the startup line. In another terminal, set `DISPLAY` and
`XAUTHORITY` to the values it reports, then run `xdpyinfo`. A headless
display has no visible window. Press Ctrl+C in the server terminal
when finished.

Keep the authority file private. Applications sharing this display can
observe the screen and input. Admit only trusted applications.

See `man lopix-server` for nested and native modes. The optional
`man lopix-display-check` covers the native display diagnostic.

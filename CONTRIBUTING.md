# Contributing to Lopix Server

Follow the [build instructions](README.md). Run `make check` for compiler
checks and `make test` for unit tests. Some targets can use the host GPU.
To exercise isolated software displays, use `make test-software` with
Bubblewrap, system X11 clients and libraries, SDL3 and software graphics
drivers. Keep integration tests separate from your everyday desktop.

Describe how to reproduce the original behavior, what changed and which
checks you ran. Identify the display mode and rendering path for graphics
changes. Use synthetic data for screenshots and omit authority files and
other private session data from reports.

## Protocol sources

Base protocol changes on published specifications, declarative wire
formats, public interfaces and observations from independently written
clients. Keep other X server implementations out of the development
process. Use Xorg and Xvfb only as separate, black-box comparison targets.

| Area | Public references |
| --- | --- |
| Connection setup, requests, events and errors | [X11 core protocol](https://www.x.org/releases/X11R7.7/doc/xproto/x11protocol.html), [XCB XML descriptions](https://xcb.freedesktop.org/) |
| Extensions and input | [X.Org protocol documentation](https://www.x.org/releases/current/doc/), [X Input 2](https://www.x.org/releases/current/doc/inputproto/XI2proto.txt), [XKB](https://xorg.freedesktop.org/archive/X11R7.7/doc/kbproto/xkbproto.html), public xorgproto headers |
| Window management and data exchange | [ICCCM](https://www.x.org/releases/current/doc/xorg-docs/icccm/icccm.html), [EWMH](https://specifications.freedesktop.org/wm/latest/), [Xdnd](https://wiki.freedesktop.org/Specifications/XDND/) |
| Rendering and display devices | [Khronos registries](https://registry.khronos.org/), [Linux KMS](https://docs.kernel.org/gpu/drm-kms.html), [DRM userspace API](https://docs.kernel.org/gpu/drm-uapi.html), public libdrm, libinput and libseat headers |

Add an independent client test for new protocol behavior. If sources
disagree, explain the difference and show the expected wire behavior
in the test. For example, Lopix uses DRI3 minor opcodes 10 and 11 for
ImportSyncobj and FreeSyncobj. Those values match the XCB definitions,
public header and observed client requests despite a numbering
discrepancy in the protocol appendix.

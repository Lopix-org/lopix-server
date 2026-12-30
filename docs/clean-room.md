# Implementation provenance

Lopix Server is an independent X11 implementation in FicshScript.
Protocol contributions must use published specifications, declarative
wire formats, public interfaces and observations from independently
written clients. Keep other X server implementations outside the
development process. Xorg and Xvfb may be used as separate, black-box
comparison targets.

## Sources for contributors

| Area | Public references |
| --- | --- |
| Connection setup, requests, events and errors | [X11 core protocol](https://www.x.org/releases/X11R7.7/doc/xproto/x11protocol.html), [XCB XML descriptions](https://xcb.freedesktop.org/) |
| Extensions and input | [X.Org protocol documentation](https://www.x.org/releases/current/doc/), [X Input 2](https://www.x.org/releases/current/doc/inputproto/XI2proto.txt), [XKB](https://xorg.freedesktop.org/archive/X11R7.7/doc/kbproto/xkbproto.html), public xorgproto headers |
| Window management and data exchange | [ICCCM](https://www.x.org/releases/current/doc/xorg-docs/icccm/icccm.html), [EWMH](https://specifications.freedesktop.org/wm/latest/), [Xdnd](https://wiki.freedesktop.org/Specifications/XDND/) |
| Rendering and display devices | [Khronos registries](https://registry.khronos.org/), [Linux KMS](https://docs.kernel.org/gpu/drm-kms.html), [DRM userspace API](https://docs.kernel.org/gpu/drm-uapi.html), public libdrm, libinput and libseat headers |

Where sources disagree, describe the difference and add a small client
test that demonstrates the intended wire behavior. For instance, Lopix
uses DRI3 minor opcodes 10 and 11 for ImportSyncobj and FreeSyncobj.
Those values match the XCB definitions, public header and observed
client requests despite a numbering discrepancy in the protocol appendix.

## Disclosure

On 29 December 2026, an investigator disassembled parts of an installed
Xorg binary while investigating a Steam web helper crash. This departed
from the boundary above. The author of the Lopix fix did not receive
those Xorg findings. The fix for the valuator mask in XI2 button events
was based on the client crash, the public X Input 2 protocol and
`XI2proto.h`.

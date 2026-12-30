# Contributing to Lopix Server

Read the [implementation provenance and source guidelines](docs/clean-room.md)
before working on the protocol. Use the published interfaces and add an
independent client test for new behavior.

Follow the [build instructions](README.md). Run `make check` for compiler
checks and `make test` for unit tests. Some targets can use the host GPU.
To exercise isolated software displays, use `make test-software` with
Bubblewrap, system X11 clients and libraries, SDL3 and software graphics
drivers. Keep integration tests separate from your everyday desktop.

Describe how to reproduce the original behavior, what changed and which
checks you ran. Identify the display mode and rendering path for graphics
changes. Use synthetic data for screenshots and omit authority files and
other private session data from reports.

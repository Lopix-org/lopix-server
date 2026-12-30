# Contributing to Lopix Server

Follow the [source register](docs/clean-room.md). Base protocol changes on public specifications, public headers and observations from independent clients. Include an isolated client test for new protocol behavior.

Use the compiler and prerequisites in the [build guide](README.md). Run
the relevant tests in a disposable environment. Keep your own X11 session,
session bus, files and hardware separate from integration tests.

```sh
make -j4
make -j4 test
```

Keep each change focused. Explain the behavior that changed, how to
reproduce it, which checks passed and what remains untested. For a UI
change, include a screenshot made with sample data.

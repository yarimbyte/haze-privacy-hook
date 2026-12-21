# Contributing

## How a change gets in

1. Open an issue first, unless the change is small. A security problem goes through [SECURITY.md](SECURITY.md).
2. Branch from `develop`: `feature/<name>`, `fix/<name>` or `chore/<name>`.
3. Open a pull request against `develop`. It is merged as one commit when the tests pass on every system.

`main` is what people install, so it only takes `develop`, at a release. Nobody pushes to either branch directly.

A release: a pull request to `develop` sets `VERSION` and turns "Unreleased" in `CHANGELOG.md` into that version, then
a pull request takes `develop` into `main` with a merge commit. The tag `v<version>` and the GitHub release are made
from that commit automatically.

## Rules

- The code is POSIX `sh` and `awk`, with no other dependency. It has to run on macOS, Linux and Git for Windows.
- A new kind of finding goes into `hooks/privacy-scan.awk` and nowhere else: `stop_rules()` for what stops a
  commit, `check()` for what only warns.
- Every change in behaviour comes with a test in `tests/run.sh`. Run them with `sh tests/run.sh`; one part runs
  with `sh tests/run.sh rules`.
- Use fictional values only: `owner@example.com`, `host.example.ts.net`, `192.0.2.x`, VKN `1000000000`,
  TCKN `10000000146`. A test value that would trip the scan is built at run time, so the file itself passes.
  CI scans the whole package with its own rules.
- Install the hook in your clone first: `sh install.sh`.
- `README.md` and `docs/INSTALL.md` have Turkish versions in `docs/`; change both languages together.
- Contributions are accepted under the Apache License 2.0, as in `LICENSE`.

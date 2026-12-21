# Changelog

Versions follow semantic versioning. The version is in `VERSION` and in the git tag (`v0.1.0`).

## Unreleased

Nothing yet.

## 0.1.0

First version.

- Scans staged lines, file names, binary files and the commit message, in ordinary and merge commits.
- Stops on values from a local denylist, Turkish tax and identity numbers (VKN, TCKN) and Tailscale host names.
- Warns on private addresses, MAC addresses, email addresses outside the example domains and binary files.
- Installs per repository, keeps the hooks that are already there and puts them back on uninstall.

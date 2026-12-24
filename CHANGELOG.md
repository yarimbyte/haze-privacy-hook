# Changelog

Versions follow semantic versioning. The version is in `VERSION` and in the git tag (`v0.1.0`).

## Unreleased

## 0.1.4

The scan is unchanged.

- The README links the other projects, YouTube and Instagram.
- The 0.1.3 note says only that very long lines are scanned faster.

## 0.1.3

- A very long line, such as minified code or an embedded image, is scanned much faster. Some of 1 MB or less took
  about 20 seconds or more, mostly on a Mac. What the scan finds is unchanged.

## 0.1.2

The scan is unchanged.

- The README shows a stopped commit as a picture.
- Comments in the code say why each rule is there.

## 0.1.1

The scan is unchanged.

- README and installation guide, in English and Turkish.
- Changes go through `develop`; a release makes its tag and GitHub release by itself.

## 0.1.0

First version.

- Scans staged lines, file names, binary files and the commit message, in ordinary and merge commits.
- Stops on values from a local denylist, Turkish tax and identity numbers (VKN, TCKN) and Tailscale host names.
- Warns on private addresses, MAC addresses, email addresses outside the example domains and binary files.
- Installs per repository, keeps the hooks that are already there and puts them back on uninstall.

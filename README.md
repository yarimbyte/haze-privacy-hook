# haze-privacy-hook

[![Tests](https://github.com/yarimbyte/haze-privacy-hook/actions/workflows/test.yml/badge.svg)](https://github.com/yarimbyte/haze-privacy-hook/actions/workflows/test.yml)

[Türkçe](docs/README.tr.md)

Git hooks that stop a commit when it holds personal data: your name, a customer, your address, an identity number.

Secret scanners look for passwords and keys. They do not know that a name in a test file is your customer. You do, so
you write such values into a list that stays on your computer, and the hooks check every commit against it.

```text
$ git commit -m "Add config"
privacy: STOP config.txt:1: denylist line 1: v*** (9 chars)
privacy: warning config.txt:2: private network address 192.168.*.*
privacy: 1 denylist entr(ies) loaded

Commit stopped: 1 finding(s) on 1 line(s) or file name(s).
```

It is plain `sh` and `awk`: nothing to install besides git, no network connection. It runs on macOS, Linux and Windows
(Git for Windows).

## Quick start

```sh
git clone https://github.com/yarimbyte/haze-privacy-hook.git ~/haze-privacy-hook
mkdir -p ~/.config/haze-privacy-hook
echo "Voldemort" >> ~/.config/haze-privacy-hook/denylist.txt
cd path/to/your-repository
sh ~/haze-privacy-hook/install.sh
```

Settings, updating, removing and use with Husky: [installation guide](docs/INSTALL.md).

## What it checks

It reads the lines a commit adds, the names of new and renamed files, the commit message and the text inside binary
files.

| Finding | Result |
|---|---|
| A value from your denylist, as a whole word | Stops |
| Turkish tax number (VKN) or identity number (TCKN) with valid check digits, on a line that names one | Stops |
| Tailscale host name (`*.ts.net`) | Stops |
| Private network or Tailscale IPv4 address | Warns |
| MAC address of a real device | Warns |
| Email address outside example domains such as `example.com` | Warns |
| Binary file | Warns; its content is searched only for what stops a commit |

- Letter case does not matter, and Turkish letters match their plain forms: `ÇINAR` and `cinar` are the same.
- Findings are masked, so the full value does not end up in your terminal or a log.
- In a merge, findings in files only warn: those lines were checked in their own commits.
- To let a line through, write `privacy-allow` in it.

## What it does not do

It is a safety net against mistakes, not a barrier. `git commit --no-verify` skips it, commits made before the install
are not checked, and `git rebase` or `git cherry-pick` can bring in unscanned lines. It does not look for passwords or
keys, so use a secret scanner next to it. The full list is in [SECURITY.md](SECURITY.md).

## Documentation

| | English | Türkçe |
|---|---|---|
| Introduction | [README.md](README.md) | [docs/README.tr.md](docs/README.tr.md) |
| Installation | [docs/INSTALL.md](docs/INSTALL.md) | [docs/INSTALL.tr.md](docs/INSTALL.tr.md) |

[CONTRIBUTING.md](CONTRIBUTING.md), [SECURITY.md](SECURITY.md) and [CHANGELOG.md](CHANGELOG.md) are in English.

## License

[Apache License 2.0](LICENSE)

# Security

## Reporting

Report a problem privately with GitHub's "Report a vulnerability" button on the Security tab of this
repository, not in a public issue. Never include a real personal value: rebuild the case with a fictional one.

Worth reporting: a value the rules promise to stop that gets through, a finding that prints a full value, an
install or uninstall that loses another hook, and anything that makes the scan pass without running.

Fixes go into the latest version only.

## What it does not do

- It is a safety net against mistakes, not a barrier: `git commit --no-verify` skips it, and commits made
  before the install are not checked.
- git does not run these hooks for every new commit: what `git cherry-pick`, `git am` and `git rebase` bring in
  can go unscanned.
- In a merge, findings in files only warn, also in lines you typed while resolving a conflict. The merged branch
  may come from someone without the hook.
- The author's name and email, branch and tag names, and the content of Git LFS files are not scanned.
- It is not a scanner for passwords, tokens or keys. Use a secret scanner next to it.
- A hook that runs after the scan can still change the commit; what it adds is not scanned.
- Findings are masked but not empty: the first character and the length of a denylist value, and the first
  digits of a number or address, are shown in the terminal.

It makes no network connections. The denylist stays on your computer; keep it out of every repository.

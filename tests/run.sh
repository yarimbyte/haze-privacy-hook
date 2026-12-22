#!/bin/sh
# shellcheck disable=SC2016,SC2088,SC2317,SC2329
# git reads GIT_EDITOR as a shell command, so the quotes in it are meant.
# shellcheck disable=SC2089,SC2090
# Tests of install.sh and the hooks, through real commits in throw-away repositories:
#   sh tests/run.sh           every part, at the same time
#   sh tests/run.sh <part>    one part: install, settings, denylist, files, message, merge, rules
# Needs only sh, git and awk. Only fictional values; everything that would trip the scan is built at run
# time, so this file passes the scan itself. Touches no repository or setting outside its temporary folder.

set -u
unset CDPATH
pkg=$(cd "$(dirname "$0")/.." && pwd) || exit 1
parts="install settings denylist files message merge rules"
root=$(mktemp -d) || exit 1
root=$(cd "$root" && pwd -P)
trap 'chmod -R u+rwx "$root" 2>/dev/null; rm -rf "$root"' EXIT
trap 'exit 1' INT TERM

# Without a part this file starts itself once for each part; each run has its own folder and settings.
if [ $# -eq 0 ]; then
    for p in $parts; do
        (sh "$pkg/tests/run.sh" "$p" > "$root/$p.log" 2>&1; echo $? > "$root/$p.exit") &
    done
    wait
    bad=0
    for p in $parts; do
        echo "== $p"; cat "$root/$p.log"
        [ "$(cat "$root/$p.exit")" = 0 ] || bad="$bad $p"
    done
    echo
    if [ "$bad" = 0 ]; then echo "all parts passed"; exit 0; fi
    echo "failed parts:${bad#0}"; exit 1
fi
case " $parts " in *" $1 "*) part=$1 ;; *) echo "parts: $parts" >&2; exit 2 ;; esac

# When the tests run from a git hook, git's own variables point at that repository.
for v in $(env | sed -n 's/^\(GIT_[A-Z0-9_]*\)=.*/\1/p'); do unset "$v"; done
unset XDG_CONFIG_HOME
# The user's git settings and denylist must neither change the results nor be touched.
HOME="$root/home"; mkdir -p "$HOME"
GIT_CONFIG_NOSYSTEM=1; GIT_CONFIG_GLOBAL="$HOME/.gitconfig"
export HOME GIT_CONFIG_NOSYSTEM GIT_CONFIG_GLOBAL
git config --global user.name test
git config --global user.email test@example.invalid
git config --global commit.gpgsign false
git config --global core.autocrlf false
git config --global init.defaultBranch main

passed=0; failed=0; skipped=0; n=0; out=""; code=0
ok() { passed=$((passed + 1)); echo "ok   $1"; }
fail() { failed=$((failed + 1)); echo "FAIL $1"; printf 'exit %s: %s\n' "$code" "$out" | sed 's/^/     /'; }
skip() { skipped=$((skipped + 1)); echo "skip $1"; }
# Keeps the output and the exit code of a command for the checks below.
run() { out=$("$@" 2>&1); code=$?; }
has() { printf '%s\n' "$out" | grep -qE -- "$1"; }

# is <name> <command...>: the command succeeds.
is() { t=$1; shift; if "$@"; then ok "$t"; else fail "$t"; fi; }
# About the last run: stops / warns <name> <regex>, silent <name>, hides <name> <regex>, shows <name> <regex>.
stops() { if [ "$code" -ne 0 ] && has "$2"; then ok "$1"; else fail "$1"; fi; }
warns() { if [ "$code" -eq 0 ] && has "$2" && ! has STOP; then ok "$1"; else fail "$1"; fi; }
silent() { if [ "$code" -eq 0 ] && ! has privacy; then ok "$1"; else fail "$1"; fi; }
hides() { if has "$2"; then fail "$1"; else ok "$1"; fi; }
shows() { if has "$2"; then ok "$1"; else fail "$1"; fi; }

new_repo() { git init -q "$1" && (cd "$1" && echo seed > README.md && git add -A && git commit -q -m seed); }
install() { run sh "$pkg/install.sh" "$@"; }
# Commits what is staged; a stopped commit is cleaned up.
try() {
    run git commit -q "$@"
    if [ "$code" -ne 0 ]; then git reset -q --hard HEAD; git clean -fdq; fi
}
stage() { printf '%b' "$2" > "$1"; git add -- "$1"; }
# add <printf %b text> [file] [message]: the text as a new file in one commit.
add() {
    n=$((n + 1))
    stage "${2:-case$n.txt}" "$1\n"
    try -m "${3:-case $n}"
}
deny() { printf '%b' "$1" > "$denylist"; }
# The text as UTF-16, written as printf %b escapes.
utf16() { printf '%s' "$1" | sed 's/./&\\0000/g'; }

# Check digits computed here, independently of the hook's awk.
digit() { printf '%s' "$1" | cut -c "$2"; }
vkn() {
    s=0; i=1
    while [ $i -le 9 ]; do
        t=$((($(digit "$1" $i) + 10 - i) % 10))
        if [ $t -eq 9 ]; then s=$((s + 9)); else
            j=$i; while [ $j -lt 10 ]; do t=$((t * 2)); j=$((j + 1)); done
            s=$((s + t % 9))
        fi
        i=$((i + 1))
    done
    echo "$1$(((10 - s % 10) % 10))"
}
tckn() {
    odd=0; even=0; i=1
    while [ $i -le 9 ]; do
        if [ $((i % 2)) -eq 1 ]; then odd=$((odd + $(digit "$1" $i))); else even=$((even + $(digit "$1" $i))); fi
        i=$((i + 1))
    done
    d10=$((((odd * 7 - even) % 10 + 10) % 10))
    echo "$1$d10$(((odd + even + d10) % 10))"
}
# The same number with a wrong last digit.
wrong() { l=${#1}; echo "$(printf '%s' "$1" | cut -c "1-$((l - 1))")$((($(digit "$1" "$l") + 1) % 10))"; }

# Put together from pieces, so that the scan does not stop the commit of this file.
vkn=$(vkn 987654321); tckn=$(tckn 987654321)
tailnet="box.fictional-tailnet.ts"".net"
private="10.1"".2.3"; net="192.168"".50.0"; lan="192.168"".50.7"; lan2="192.168"".51.7"; cgnat="100.1""00.1.2"
mac="0c-00-""00-00-00-01"
mail="ali""@fictional-mail.com"
denylist="$HOME/.config/haze-privacy-hook/denylist.txt"
mkdir -p "$(dirname "$denylist")"
# The denylist most tests use: a byte order mark, CRLF, Turkish letters, spaces around an entry, a short entry.
denytext='\0357\0273\0277# comment\r\nTuğrul Çınar\r\n  Örnek İşçi Sokağı  \r\nab\r\n'

repo="$root/repo with space"; new_repo "$repo"; cd "$repo" || exit 1
if [ "$part" != install ]; then
    install
    [ "$code" -eq 0 ] || { fail 'setup: install'; exit 1; }
    [ "$part" = settings ] || deny "$denytext"
fi

# ---- install and uninstall ----
part_install() {
h="$repo/.git/hooks"; mkdir -p "$h"
printf '#!/bin/sh\necho "own pre-commit $0 $#"\nexit ${OWN_EXIT:-0}\n' > "$h/pre-commit"
printf '#!/bin/sh\necho "own commit-msg $(cat "$1")"\n' > "$h/commit-msg"
printf '#!/bin/sh\necho "own pre-push"\n' > "$h/pre-push"
chmod +x "$h/pre-commit" "$h/commit-msg" "$h/pre-push"
# Checksums of every hook, to prove later that uninstall puts back exactly this.
find "$h" -type f -exec cksum {} \; | sort > "$root/before"
install
is 'install: succeeds' [ "$code" -eq 0 ]
shows 'install: says which hooks it kept' 'kept your pre-commit'
is 'install: core.hooksPath stays unset' [ -z "$(git config --get core.hooksPath)" ]
add 'plain'
is 'install: the earlier hooks still run after the scan' [ "$code" -eq 0 ]
shows 'install: pre-commit runs from its folder without arguments' 'own pre-commit .*/hooks/.* 0$'
shows 'install: commit-msg gets the message file' 'own commit-msg case'
add "host $tailnet"
stops 'install: a finding stops the commit' 'Tailscale host name'
hides 'install: the earlier hook does not run on a stopped commit' 'own pre-commit'
OWN_EXIT=7; export OWN_EXIT; add 'plain'; unset OWN_EXIT
is 'install: the earlier hook can still stop the commit' [ "$code" -ne 0 ]
find "$h" -type f -exec cksum {} \; | sort > "$root/first"
install
find "$h" -type f -exec cksum {} \; | sort > "$root/second"
is 'install: a second run changes nothing' cmp -s "$root/first" "$root/second"
echo old > "$h/privacy-hook/privacy-scan.awk"; install
is 'install: a second run refreshes the copy' cmp -s "$pkg/hooks/privacy-scan.awk" "$h/privacy-hook/privacy-scan.awk"
mkdir -p sub/dir; cd sub/dir || exit 1; install --uninstall; cd "$repo" || exit 1
find "$h" -type f -exec cksum {} \; | sort > "$root/after"
is 'uninstall: every hook file is as before, also from a subfolder' cmp -s "$root/before" "$root/after"
is 'uninstall: the restored hook is executable' [ -x "$h/pre-commit" ]
install --uninstall
is 'uninstall: without an install changes nothing' [ "$code" -eq 0 ]

install; printf '#!/bin/sh\necho replaced\n' > "$h/pre-commit"
install
stops 'install: refuses when another tool replaced the hook' 'Nothing was changed'
install --uninstall
stops 'uninstall: a hook replaced later stays and is named' 'changed after the install and stays'
is 'uninstall: the replaced hook is untouched' grep -q replaced "$h/pre-commit"
is 'uninstall: the earlier hook is not lost' grep -q 'own pre-commit' "$h/pre-commit.before-privacy-hook"
rm -f "$h"/pre-commit* "$h/commit-msg"
install; mv "$h/pre-commit" "$h/pre-commit.legacy"; install --uninstall
stops "uninstall: a copy of ours kept by another tool is named" 'pre-commit.legacy'
is 'uninstall: the scan that copy calls stays' [ -f "$h/privacy-hook/VERSION" ]
rm -f "$h/pre-commit.legacy"; install --uninstall
is 'uninstall: complete once the copy is gone' [ ! -e "$h/privacy-hook" ]
install; rm -rf "$h/privacy-hook"; add 'plain'
stops 'stub: a missing copy of the scan stops the commit' 'is missing, so the scan cannot run'
install --uninstall
mkdir "$h/privacy-hook"; echo mine > "$h/privacy-hook/notes"; install
stops 'install: a foreign privacy-hook folder is left alone' 'is not ours'
rm -rf "$h/privacy-hook"
is 'install: the refused run left no hook behind' [ ! -e "$h/pre-commit" ]

# Hook folders outside the git directory are refused.
shared="$root/shared"; mkdir "$shared"; git config core.hooksPath "$shared"; install
stops 'install: a shared core.hooksPath is refused' 'Nothing was changed'
is 'install: the shared folder stays empty' [ -z "$(ls -A "$shared")" ]
shows 'install: the refusal names the command to call instead' "pre-commit:  sh '.*/hooks/pre-commit'"
mkdir .githooks; git config core.hooksPath .githooks; install
stops 'install: a hook folder in the working tree is refused' 'Nothing was changed'
is 'install: that folder stays empty' [ -z "$(ls -A .githooks)" ]
printf '#!/bin/sh\nsh "%s/hooks/pre-commit" "$@" || exit 1\n' "$pkg" > .githooks/pre-commit; chmod +x .githooks/pre-commit
stage called.txt "host $tailnet\\n"; try -m called
stops 'install: the scan works when called from such a hook' 'called\.txt:1: Tailscale host name'
rm -rf .githooks; mkdir .git/own; git config core.hooksPath .git/own; install; add "host $tailnet"
stops 'install: a core.hooksPath inside the git directory works' 'Tailscale host name'
is 'install: core.hooksPath is not changed' [ "$(git config --get core.hooksPath)" = .git/own ]
install --uninstall; is 'uninstall: that folder is empty again' [ -z "$(ls -A .git/own)" ]
rm -rf .git/own; install; add "host $tailnet"
stops 'install: a folder inside the git directory is created when missing' 'Tailscale host name'
install --uninstall; git config core.hooksPath .git/../made; install
stops 'install: a missing folder that leads out of the git directory is refused' 'Nothing was changed'
git config --unset core.hooksPath
install; git config core.hooksPath "$shared"; install --uninstall; git config --unset core.hooksPath
is 'uninstall: finds the install after core.hooksPath was set' [ ! -e "$h/privacy-hook" ]

# Hooks that lead to each other.
printf '#!/bin/sh\necho "own hook"\n' > "$h/pre-commit"; chmod +x "$h/pre-commit"
printf '#!/bin/sh\nexec "$(git rev-parse --git-dir)/hooks/pre-commit"\n' > "$h/pre-merge-commit"; chmod +x "$h/pre-merge-commit"
git checkout -q -b clean; stage merged.txt "host $tailnet\\n"; git commit -q --no-verify -m clean; git checkout -q -
install; run git merge -q --no-ff --no-edit clean
warns "install: a clean merge whose own hook calls pre-commit only warns" 'merged\.txt:1: Tailscale host name'
git reset -q --hard HEAD~1; install --uninstall; rm -f "$h/pre-merge-commit"
if ln -s pre-commit "$h/pre-merge-commit" 2>/dev/null && [ -L "$h/pre-merge-commit" ]; then
    install; run git merge -q --no-ff --no-edit clean
    warns 'install: a pre-merge-commit linked to pre-commit still runs' 'merged\.txt:1: Tailscale host name'
    shows 'install: and reaches the earlier hook' 'own hook'
    git reset -q --hard HEAD~1; install; install --uninstall
    is 'uninstall: the link is back' [ "$(readlink "$h/pre-merge-commit")" = pre-commit ]
else
    skip 'install: a linked hook (this system makes no symbolic links)'
fi
rm -f "$h/pre-merge-commit" "$h/pre-commit"

install; echo 'echo added' >> "$h/pre-commit"; install
stops 'install: a line added to our hook is not overwritten' 'was edited after the install'
install --uninstall
stops 'uninstall: a line added to our hook is not deleted' 'was edited after the install'
is 'uninstall: the edited hook still has its line' grep -q 'echo added' "$h/pre-commit"
add 'plain'; is 'uninstall: the edited hook still works' [ "$code" -eq 0 ]
rm -f "$h/pre-commit"; install --uninstall

# Another tool renames our hook, installs its own and calls ours.
install; mv "$h/pre-commit" "$h/pre-commit.legacy"
printf '#!/bin/sh\necho tool\nexec "$(dirname "$0")/pre-commit.legacy" "$@"\n' > "$h/pre-commit"; chmod +x "$h/pre-commit"
echo old > "$h/privacy-hook/privacy-scan.awk"; install
shows 'install: an update goes in front of a tool that calls our old hook' 'kept your pre-commit'
is 'install: and refreshes the scan' cmp -s "$pkg/hooks/privacy-scan.awk" "$h/privacy-hook/privacy-scan.awk"
add "host $tailnet"; stops 'install: the scan runs in front of that tool' 'STOP .*Tailscale host name'
add 'plain'; is 'install: hooks that lead back to each other end' [ "$code" -eq 0 ]
is 'install: the tool runs once' [ "$(printf '%s\n' "$out" | grep -c '^tool')" -eq 1 ]
rm -f "$h/pre-commit.legacy"; install --uninstall; rm -f "$h/pre-commit"
install; cp "$h/pre-commit" "$h/pre-commit.bak"; printf '#!/bin/sh\necho other\n' > "$h/pre-commit"; install
add "host $tailnet"; stops 'install: a backup of our hook does not stand in for the scan' 'STOP .*Tailscale host name'
rm -f "$h/pre-commit.bak"; install --uninstall; rm -f "$h/pre-commit"

# A commit that a merge hook makes in another repository is not part of the merge.
new_repo "$root/other"; (cd "$root/other" && sh "$pkg/install.sh" >/dev/null && stage nested.txt "host $tailnet\\n")
printf '#!/bin/sh\nunset GIT_DIR GIT_INDEX_FILE GIT_WORK_TREE GIT_PREFIX\ncd "%s/other" && git commit -q -m nested\n' "$root" > "$h/pre-merge-commit"; chmod +x "$h/pre-merge-commit"
install; run git merge -q --no-ff --no-edit clean
stops 'install: a commit in another repository during a merge stops' 'STOP nested\.txt:1: Tailscale host name'
git reset -q --hard HEAD; install --uninstall; rm -f "$h/pre-merge-commit"

# core.hooksPath leading into another repository's git directory.
install; git config core.hooksPath "$root/other/.git/hooks"; install --uninstall; git config --unset core.hooksPath
is "uninstall: another repository's install stays" [ -f "$root/other/.git/hooks/privacy-hook/VERSION" ]
is 'uninstall: and this one is removed' [ ! -e "$h/privacy-hook" ]
git clone -q --bare "$root/other" "$root/bare.git"; git -C "$root/bare.git" worktree add -q tree HEAD 2>/dev/null
cd "$root/bare.git/tree" || exit 1; mkdir .githooks; git config core.hooksPath .githooks; install
stops 'install: a checkout inside a bare repository is still a checkout' 'Nothing was changed'
git config --unset core.hooksPath; install; add "host $tailnet"
stops 'install: works in a worktree of a bare repository' 'STOP .*Tailscale host name'
cd "$repo" || exit 1

# Hooks, folders and shells that are set up in unusual ways.
printf '#!/bin/sh\necho own\n' > "$h/pre-commit"; chmod -x "$h/pre-commit"
if [ ! -x "$h/pre-commit" ]; then install; shows 'install: a hook that is not executable is not said to run' 'not executable'; install --uninstall
else skip 'install: a hook that is not executable (this system has no such bit)'; fi
rm -f "$h/pre-commit"
CDPATH=.; export CDPATH; mkdir -p k; cp -r "$pkg/hooks" "$pkg/install.sh" "$pkg/VERSION" k/; run sh k/install.sh
is 'install: works with CDPATH exported' [ "$code" -eq 0 ]
rm -rf k; add 'plain'; silent 'install: commits work with CDPATH exported'; unset CDPATH
sh "$pkg/install.sh" --uninstall >/dev/null 2>&1

new_repo "$root/lib"; git -c protocol.file.allow=always submodule --quiet add "$root/lib" sub-repo >/dev/null 2>&1; git commit -q -m submodule
cd sub-repo || exit 1; install; add "host $tailnet"
stops 'install: works inside a submodule' 'Tailscale host name'
cd "$repo" || exit 1
run sh -c 'cd "$1" && sh "$2/install.sh"' sh "$root" "$pkg"
stops 'install: outside a repository it refuses' 'inside a git repository'
run sh "$pkg/install.sh" --wrong
is 'install: an unknown option is refused' [ "$code" -eq 2 ]
git worktree add -q "$root/tree" -b tree; cd "$root/tree" || exit 1; install
add "host $tailnet"
stops 'install: works from a linked worktree' 'Tailscale host name'
cd "$repo" || exit 1; git worktree remove --force "$root/tree"
}

# ---- no denylist, settings, email ----
part_settings() {
add "plain text\nowner@example.com"; silent 'no denylist: a clean line commits quietly'
add "host = $tailnet"; stops 'no denylist: generic rules still stop' 'Tailscale host name'
shows 'no denylist: a finding says so' 'no denylist file'

# ---- settings ----
rm -f "$denylist"; install; shows 'settings: the installer says there is no denylist yet' 'no denylist yet.*denylist.txt'
deny 'gizli proje\n'; install; shows 'settings: the installer names the denylist it found' '^denylist: .*denylist.txt'
XDG_CONFIG_HOME="$root/xdg"; export XDG_CONFIG_HOME; add 'Gizli Proje'; unset XDG_CONFIG_HOME
stops 'settings: XDG_CONFIG_HOME does not move the denylist' 'denylist line 1:'
rm -f "$denylist"
printf 'gizli proje\n' > "$HOME/own list.txt"
git config privacyhook.denylist '~/own list.txt'
add 'Gizli Proje'; stops 'settings: privacyhook.denylist with ~ and a space is read' 'denylist line 1:'
git config privacyhook.denylist "$root/none.txt"
add 'plain'; stops 'settings: a configured denylist that does not exist stops' 'does not exist'
git config --unset privacyhook.denylist
add "lan $lan"; warns 'settings: without a test network every private address warns' 'private network address 192\.168\.\*\.\*'
git config privacyhook.testNetwork "$net/24"
add "lan $lan"; silent 'settings: an address in privacyhook.testNetwork passes silently'
add "lan $lan2"; warns 'settings: an address next to the test network warns' 'private network address'
git config privacyhook.testNetwork "$net"
add 'plain'; stops 'settings: a test network that is not a range stops' 'testNetwork is not an IPv4 range'
git config --unset privacyhook.testNetwork

# ---- email addresses: warning only ----
add "contact = $mail"
warns 'email: outside the example domains warns' 'email address outside the example domains: a\*\*\* \('
hides 'email: the address is not shown' 'fictional-mail'
add 'owner@example.com, ali@kovan.example, x@sub.example.org\na@b.test c@d.invalid e@f.localhost\nfrom noreply@github.com no-reply@service.dev 123+someone@users.noreply.github.com\n@decorator app.route'
silent 'email: reserved domains and no-reply addresses pass silently'

}

# ---- denylist with Turkish folding ----
part_denylist() {
add 'Owner: TUGRUL CINAR'
stops 'denylist: ASCII upper case matches a Turkish entry' 'denylist line 2:'
hides 'denylist: the value is not shown' '[uU][gG][rR][uU][lL]|[cC][iI][nN][aA][rR]'
shows 'denylist: the value is masked' 't\*\*\* \(12 chars\)'
shows 'denylist: a hit prints the loaded entry count' '2 denylist entr\(ies\) loaded, 1 under 3 characters ignored'
add 'nothing here'; silent 'denylist: a clean commit prints nothing'
add 'Sahip: TUĞRUL ÇINAR'; stops 'denylist: Turkish upper case matches' 'denylist line 2:'
add 'adres: ornek isci sokagi no 1'; stops 'denylist: dotted capital I and s/g fold' 'denylist line 3:'
add 'adres: O\0314\0210rnek I\0314\0207s\0314\0247c\0314\0247i sokag\0314\0206i'
stops 'denylist: combining marks are dropped' 'denylist line 3:'
add 'about this'; silent 'denylist: entries under 3 characters are ignored'

deny '# short entry\nali\n'
add 'valid alias\nnormalize'; silent 'denylist: a word inside a longer word passes'
add 'çalı\néali'; silent 'denylist: Turkish and other letters count as letters'
add "Ali'nin notu"; stops 'denylist: punctuation ends the word' 'denylist line 2:'
add 'ALİ geldi'; stops 'denylist: the word at line start in upper case' 'denylist line 2:'
while IFS='|' read -r text name; do
    add "$text"; stops "denylist: $name" 'denylist line 2:'
done <<'CASES'
Ali\0342\0200\0231nin notu|a typographic apostrophe ends the word (U+2019)
\0342\0200\0234Ali\0342\0200\0235 dedi|typographic quotes end the word (U+201C, U+201D)
Ali\0302\0240geldi|a no-break space ends the word (U+00A0)
\0302\0253Ali\0302\0273|guillemets end the word (U+00AB, U+00BB)
x\0342\0200\0257Ali\0343\0200\0200y|narrow and ideographic spaces end the word (U+202F, U+3000)
x\0357\0274\0210Ali\0357\0274\0211y|fullwidth parentheses end the word (U+FF08, U+FF09)
x\0342\0210\0222Ali|a minus sign ends the word (U+2212)
Ali\0342\0201\0242x|an invisible operator ends the word (U+2062)
Al\0302\0255i geldi|a soft hyphen inside the word is dropped (U+00AD)
\0357\0273\0277Ali geldi|a BOM before the word is dropped (U+FEFF)
A\0342\0200\0213li geldi|a zero-width space inside the word is dropped (U+200B)
Al\0342\0201\0240i geldi|a word joiner inside the word is dropped (U+2060)
CASES
add 'v\0342\0200\0213ali'; silent 'denylist: a zero-width space inside a longer word keeps it whole'
deny 'ali\0302\0240\n\0302\0240ab\0342\0200\0211\n'
add "Ali'nin notu"
stops 'denylist: an entry with a trailing no-break space matches' 'denylist line 1:'
shows 'denylist: an entry short after trimming is ignored' '1 denylist entr\(ies\) loaded, 1 under 3 characters ignored'
deny 'Nâzım Sokak\n'
add 'adres: Na\0314\0202zim sokak'; stops 'denylist: a decomposed circumflex is dropped' 'denylist line 1:'

deny "\\0377\\0376$(utf16 'Tugrul')"
add 'plain text'; stops 'denylist: UTF-16 stops with a save-as-UTF-8 message' 'not saved as UTF-8 \(it holds NUL bytes'
hides 'denylist: the UTF-16 content is not printed' 'ugrul'
deny '#\nTu\0360rul\n'
add 'plain text'; stops 'denylist: Windows-1254 stops with the line number' 'invalid UTF-8 on line 2'
hides 'denylist: the Windows-1254 content is not printed' 'rul'
deny 'one value\rTuğrul Çınar\r'
add 'plain text'; stops 'denylist: CR-only line endings stop' 'CR only, the old Mac format'
deny 'Москва\n'
add 'Москва'; stops 'denylist: another script matches' 'denylist line 1:'
shows 'denylist: a masked value counts characters and keeps the first one whole' 'М\*\*\* \(6 chars\)'
rm -f "$denylist"; mkdir "$denylist"
add 'plain text'; stops 'denylist: a folder at its path stops' 'is a folder, not a file'
rmdir "$denylist"; deny "$denytext"; chmod 000 "$denylist"
if cat "$denylist" >/dev/null 2>&1; then
    skip 'denylist: an unreadable file stops (this system or user ignores chmod)'
else
    add 'plain text'; stops 'denylist: an unreadable file stops' 'cannot be read'
fi
chmod 600 "$denylist"
}

# ---- file names, binary files, diff settings, speed ----
part_files() {
add plain 'notes tuğrul çınar.txt'
stops 'file name: a denylist hit in an added name stops' '\(file name\): denylist line 2'
hides 'file name: the name is not shown' 'ugrul|cinar|çınar'
shows 'file name: the name is masked' 'file name hidden'
add plain "$tailnet.txt"; stops 'file name: a Tailscale name stops' '\(file name\): Tailscale host name'
stage plain.txt 'one\ntwo\nthree\n'; git commit -q -m plain
git mv plain.txt "$tailnet.md"; try -m rename
stops 'file name: a rename to a bad name stops' '\(file name\): Tailscale host name'
add "host $tailnet" 'my notes.txt'; stops 'file name: a name with a space is reported' 'my notes\.txt:1: Tailscale'
hides 'file name: without a trailing TAB' "my notes\\.txt$(printf '\t')"

bin() { stage "$1" "$2"; try -m "binary $1"; }
only='binary file, only the stop rules were checked'
bin blob.bin '\0000\0001\0002 x Tuğrul Çınar y \0000'; stops 'binary: a denylist value stops' 'denylist line 2.*\(binary content\)'
bin clean.bin '\0000\0001\0002\0003\0000'; warns 'binary: an added file warns' "clean\\.bin: $only"
bin ts.bin "\\0000\\0001host=$tailnet\\0000"; stops 'binary: a Tailscale name stops' 'Tailscale host name.*\(binary content\)'
bin vkn.bin "\\0000\\0001vkn=$vkn\\0000"; stops 'binary: a VKN stops' 'VKN with a valid check digit.*\(binary content\)'
bin utf16.bin "\\0377\\0376$(utf16 "host=$tailnet")"; stops 'binary: a value saved as UTF-16 stops' 'Tailscale host name.*\(binary content\)'
bin twice.bin "\\0000\\0001a $tailnet b $tailnet\\0000"
is 'binary: a finding is reported once per file' [ "$(printf '%s\n' "$out" | grep -c 'Tailscale host name')" -eq 1 ]
bin clean.bin '\0000\0011\0011\0000'; warns 'binary: a clean modified file warns' "clean\\.bin: $only"
bin clean.bin '\0000\0002 Tuğrul Çınar \0000'; stops 'binary: a value in a modified file stops' 'clean\.bin: denylist line 2.*\(binary content\)'
deny '# short and long\nali\nTuğrul Çınar\n'
bin short.bin '\0000\0007Ali\0003\0000 ali \0000'; warns 'binary: an entry under 5 characters is not used' "short\\.bin: $only"
bin long.bin '\0000\0005x Tuğrul Çınar\0177y\0000'; stops 'binary: an entry of 5+ characters in a printable run stops' 'long\.bin: denylist line 3'
bin runs.bin "\\0000vkn\\0001$vkn\\0000"; warns 'binary: a control byte ends a printable run' "runs\\.bin: $only"
bin utf16vkn.bin "\\0377\\0376$(utf16 "vkn $vkn")"; stops 'binary: UTF-16 text is one run' 'VKN with a valid check digit'
deny "$denytext"

# A user's diff settings must not change what is scanned.
printf '*.hid diff=hide\n' > .git/info/attributes
git config diff.hide.textconv 'true'; git config diff.noprefix true; git config diff.mnemonicPrefix true
add "host $tailnet" x.hid; stops 'diff settings: textconv and prefix settings hide nothing' 'x\.hid:1: Tailscale host name'
git config --unset diff.hide.textconv; git config --unset diff.noprefix; git config --unset diff.mnemonicPrefix
rm .git/info/attributes
stage copied.txt 'one\ntwo\nthree\nfour\nfive\n'; git commit -q -m copied
git config diff.renames copies; cp copied.txt "$tailnet.txt"; echo six >> copied.txt; git add -A; try -m copy
stops 'diff settings: the name of a copied file is scanned' '\(file name\): Tailscale host name'
git config --unset diff.renames; git config diff.interHunkContext 10
stage hunks.txt '1\n2\n3\n4\n5\n6\n'; git commit -q -m hunks
stage hunks.txt "1 x\\n2\\n3\\n4\\n5\\n$tailnet\\n"; try -m hunks
stops 'diff settings: the line number is right with interHunkContext' 'hunks\.txt:6: Tailscale host name'
git config --unset diff.interHunkContext

# Long lines, as in minified code or an embedded image. big <text>: the diff of a line that repeats it to 1 MB.
big() {
    printf 'diff --git a/big.txt b/big.txt\nnew file mode 100644\n--- /dev/null\n+++ b/big.txt\n@@ -0,0 +1 @@\n+vkn '
    text=$1 awk 'BEGIN { s = ENVIRON["text"]; while (length(s) < 1048576) s = s s; print s }'
}
# The scan has to stay linear, whatever the line is full of. "ali" is on the denylist, but not inside a word.
printf 'ali\n' > "$root/short.txt"
git config privacyhook.denylist "$root/short.txt"
for text in '123 ' '123,' 'şığ ' 'Ab1dE/2gHi+7kLmN9pQ/rS' 'validate '; do
    big "$text" > "$root/big.diff"
    start=$(date +%s)
    out=$(sh "$pkg/hooks/pre-commit" --stdin < "$root/big.diff" 2>&1); code=$?
    took=$(($(date +%s) - start))
    if [ "$code" -eq 0 ] && [ "$took" -lt 15 ]; then ok "performance: 1 MB of '$text' is scanned in seconds ($took s)"; else fail "performance: 1 MB of '$text' ($took s)"; fi
done
git config --unset privacyhook.denylist
# The scan reads a long line in pieces of about 4096 bytes. One value on each line, at every place around the
# first cut.
{
    printf 'diff --git a/cut.txt b/cut.txt\nnew file mode 100644\n--- /dev/null\n+++ b/cut.txt\n@@ -0,0 +1,80 @@\n'
    value=$tailnet awk 'BEGIN {
        for (i = 4040; i < 4120; i++) { s = sprintf("%" i "s", ""); gsub(/  /, "x ", s); print "+" s " " ENVIRON["value"] " " s }
    }'
} > "$root/cut.diff"
run sh "$pkg/hooks/pre-commit" --stdin < "$root/cut.diff"
is 'long line: a value at a cut is found' [ "$(printf '%s\n' "$out" | grep -c 'STOP cut\.txt:[0-9]*: Tailscale host name')" -eq 80 ]

}

# ---- commit message ----
part_message() {
add plain '' "Point at $tailnet"; stops 'commit-msg: a Tailscale name stops' 'commit message:1: Tailscale host name'
add plain '' 'Ask Tuğrul Çınar'; stops 'commit-msg: a denylist value stops' 'commit message:1: denylist line 2'
m=0; msg() { m=$((m + 1)); stage msg.txt "plain $m\\n"; }
nl='
'
scissors='# ------------------------ >8 ------------------------'
pair="# Please enter the commit message for your changes. Lines starting${nl}# with '#' will be ignored, and an empty message aborts the commit."
msg; try -m subject -m "# $tailnet"; stops "commit-msg: a '#' line in -m is scanned" 'commit message:3: Tailscale'
msg; try -m "subject$nl$nl$scissors$nl# Do not modify or remove the line above.$nl$tailnet"
stops 'commit-msg: a typed scissors line hides nothing' 'commit message:5: Tailscale'
msg; try -m "subject$nl$nl$pair$nl# owner $tailnet here"
stops "commit-msg: git's template typed into -m hides nothing" 'commit message:5: Tailscale'
# In an editor git's template lists untracked files under '#' lines that cleanup strips: they pass.
cat > "$root/editor.sh" <<'EDITOR'
{ printf '%s\n' "$PRIVACY_TEST_TEXT"; cat "$1"; } > "$1.tmp" && mv "$1.tmp" "$1"
EDITOR
GIT_EDITOR="sh '$root/editor.sh'"; PRIVACY_TEST_TEXT=subject; export GIT_EDITOR PRIVACY_TEST_TEXT
untracked() { echo x > "$tailnet.txt"; msg; }
untracked; try; silent "commit-msg: git's editor template passes"
git config core.commentChar ';'; untracked; try; silent "commit-msg: a core.commentChar ';' template passes"; git config --unset core.commentChar
git config commit.cleanup whitespace; untracked; try; stops "commit-msg: cleanup whitespace keeps '#' lines, so they are scanned" 'commit message:.*Tailscale'
PRIVACY_TEST_TEXT="subject$nl$pair$nl# owner $tailnet here"; msg; try
stops "commit-msg: a typed 'will be ignored' does not override git's 'will be kept'" 'commit message:4: Tailscale'
git config --unset commit.cleanup
PRIVACY_TEST_TEXT=subject; untracked; try --cleanup=scissors; silent 'commit-msg: a --cleanup=scissors template passes'
PRIVACY_TEST_TEXT="subject$nl# owner $tailnet here"; msg; try --cleanup=scissors
stops "commit-msg: --cleanup=scissors scans the '#' lines above the scissors" 'commit message:2: Tailscale'
PRIVACY_TEST_TEXT=subject; rm -f "$tailnet.txt"
stage old.txt "host $tailnet\\n"; git commit -q --no-verify -m old; stage old.txt 'host gone\n'; try -v
silent 'commit-msg: the diff of a verbose commit passes'
unset GIT_EDITOR PRIVACY_TEST_TEXT
}

# ---- merges: lines from the merged branch only warn ----
part_merge() {
main=$(git symbolic-ref --short HEAD)
stage conflict.txt 'base\n'; git commit -q -m base
git checkout -q -b side; stage conflict.txt "side $tailnet\\n"; git commit -q --no-verify -m side
git checkout -q "$main"; stage conflict.txt 'main change\n'; git commit -q -m main
run git merge -q side; is 'merge: the test merge conflicts' [ "$code" -ne 0 ]
stage conflict.txt "side $tailnet\\n"; try --no-edit
warns 'merge: a finding only warns' 'warning \(merge, not stopped\) conflict\.txt:1: Tailscale'
git checkout -q -b side2; stage "$tailnet.txt" 'side\n'; git commit -q --no-verify -m side2
git checkout -q "$main"; stage "$tailnet.txt" 'main\n'; git commit -q --no-verify -m main2
run git merge -q side2; stage "$tailnet.txt" 'resolved\n'; try -m "Resolve with $tailnet"
stops 'merge: a value typed into the merge message stops' 'STOP commit message:1: Tailscale'
run git merge -q side2; stage "$tailnet.txt" 'resolved\n'; try --no-edit
warns 'merge: a conflicted file name in the merge message only warns' 'warning \(merge, not stopped\) commit message:[0-9]+: Tailscale'
git checkout -q -b side3; stage clean-merge.txt "host $tailnet\\n"; git commit -q --no-verify -m side3
git checkout -q "$main"; run git merge -q --no-ff --no-edit side3
warns 'merge: a clean merge is scanned and only warns' 'warning \(merge, not stopped\) clean-merge\.txt:1: Tailscale'
git reset -q --hard HEAD~1; run git merge -q --no-ff -m "Merge notes for $tailnet" side3
stops 'merge: a value typed into a clean merge message stops' 'STOP commit message:1: Tailscale'
git reset -q --hard HEAD; git branch -q "$tailnet" side3; run git merge -q --no-ff --no-edit "$tailnet"
stops "merge: a value in the merged branch's name stops" 'STOP commit message:1: Tailscale'
git reset -q --hard HEAD

}

# ---- Tailscale, VKN, TCKN, privacy-allow, addresses ----
part_rules() {
add 'url = https://haze.example.ts.net/api\nbase example.ts.net'; silent 'ts.net: example.ts.net passes'
add "ok\\nstill ok\\nurl = https://$tailnet/"; stops 'ts.net: a real-looking host stops' "case$n\\.txt:3: Tailscale host name: b\\*\\*\\*\\.ts\\.net"
hides 'ts.net: the host is not shown' 'fictional-tailnet'
add "VKN: $vkn"; stops 'VKN: a valid number with a keyword stops' 'VKN with a valid check digit'
hides 'VKN: the number is not shown' "$vkn"
add "Vergi No = $vkn"; stops 'VKN: the Vergi No keyword' 'VKN with'
add "TIN $vkn"; stops 'VKN: TIN as a word' 'VKN with'
add "vkn: $(wrong "$vkn")"; silent 'VKN: a wrong check digit passes'
add "string id $vkn"; silent 'VKN: without a keyword it passes'
add 'vkn 1000000000\ntax_id = 2000000002\nvergi 3000000003'; silent 'VKN: the fictional series passes'
for k in 'tckn:' 'Kimlik no:' 'T.C. No' 'tc_kimlik='; do
    add "$k $tckn"; stops "TCKN: the keyword '$k' stops" 'TCKN with valid check digits'
done
add "tckn: $(wrong "$tckn")"; silent 'TCKN: a wrong check digit passes'
add 'tckn 10000000146'; silent 'TCKN: the fictional one passes'
add "vkn $vkn host $tailnet"; stops 'summary: two findings on one line are counted apart' '2 finding\(s\) on 1 line\(s\)'

add "$tailnet  # privacy-allow\\nVKN $vkn privacy-allow"; silent 'privacy-allow skips the line'
add "gateway $private"; warns 'private IPv4: warns' 'private network address 10\.1\.\*\.\*'
add 'doc 192.0.2.10\nbuild 10.0.19041.1'; silent 'private IPv4: documentation ranges and versions pass silently'
add "peer $cgnat"; warns 'CGNAT: a Tailscale address warns' 'Tailscale \(CGNAT\) address 100\.100\.\*\.\*'
add 'peer 100.128.0.1\npeer 100.63.255.1\nrange 100.64.0.0/10'; silent 'CGNAT: outside the range and CIDR notation pass silently'
add "mac $mac"; warns 'MAC: a universally administered address warns' 'MAC address \(not locally administered\): 0c-00-00:'
add '02:00:00:00:00:01\naa:bb:cc:dd:ee:ff\n00:00:00:00:00:00\n01:00:5e:00:00:01\nat 12:30:45'; silent 'MAC: local, group, placeholder addresses and times pass silently'

mkdir "$root/no-repo"; cd "$root/no-repo" || exit 1; run sh "$pkg/hooks/pre-commit"
stops 'a failing git diff stops' 'git diff --cached failed'
}

"part_$part"
cd "$root" || exit 1
echo "passed $passed, failed $failed, skipped $skipped"
[ "$failed" -eq 0 ]

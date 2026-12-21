# Sourced by pre-commit, pre-merge-commit and commit-msg: reads the settings and runs the shared awk rules
# (privacy-scan.awk). POSIX sh; the caller sets hook_dir.
#
# Settings, from git config (any level):
#   privacyhook.denylist     path of the denylist; default ~/.config/haze-privacy-hook/denylist.txt
#   privacyhook.testNetwork  an IPv4 range (a.b.c.d/n) whose addresses never warn; default none
#
# No file at the default path: only the generic rules run. Anything that would make the scan silently match
# nothing stops the commit instead: a configured path with no file, a folder or an unreadable file, a file
# with NUL bytes (UTF-16) or invalid UTF-8 (Windows-1254).

denylist_error=""
if ! denylist=$(git config --type=path --get privacyhook.denylist); then
    # Exit 1 is "not set"; anything else is a setting git cannot read, asked again below for its message.
    git config --get privacyhook.denylist >/dev/null 2>&1 && denylist_error="cannot be read from privacyhook.denylist"
    denylist=""
fi
configured=$denylist
# One fixed place: a path that depends on a shell profile would differ between a terminal and a GUI client.
[ -n "$denylist" ] || denylist="${HOME:-}/.config/haze-privacy-hook/denylist.txt"
[ -n "$configured$denylist_error" ] || [ -n "${HOME:-}" ] || denylist_error="cannot be found (HOME is not set)"
if [ -n "$denylist_error" ]; then
    :
elif [ -d "$denylist" ]; then
    denylist_error="is a folder, not a file"
elif [ -e "$denylist" ] && ! cat "$denylist" >/dev/null 2>&1; then
    denylist_error="cannot be read (check its permissions)"
elif [ ! -e "$denylist" ]; then
    if [ -n "$configured" ]; then
        denylist_error="does not exist (privacyhook.denylist points at it)"
    else
        denylist=""
    fi
fi

denylist_nul=0
if [ -n "$denylist" ] && [ -z "$denylist_error" ] && ! LC_ALL=C tr -d '\000' < "$denylist" | cmp -s - "$denylist"; then
    denylist_nul=1
fi
test_net=$(git config --get privacyhook.testNetwork) || test_net=""

# privacy_scan <diff|msg> <merge 0|1> <blobs 0|1> < input; findings go to stderr, exit 1 stops.
# For msg the caller may set PRIVACY_COMMENT, PRIVACY_EDITOR and PRIVACY_STRIP (see privacy-scan.awk).
privacy_scan() {
    if [ -n "$denylist_error" ]; then
        echo "privacy: STOP: the denylist $denylist $denylist_error. Fix it (a UTF-8 text file), then commit again." >&2
        echo "The scan does not run until then." >&2
        return 1
    fi
    PRIVACY_MODE=$1 PRIVACY_MERGE=$2 PRIVACY_BLOBS=$3 PRIVACY_DENYLIST=$denylist PRIVACY_NUL=$denylist_nul \
        PRIVACY_TEST_NET=$test_net LC_ALL=C awk -f "$hook_dir/privacy-scan.awk" >&2
}

# privacy_scan_staged <merge 0|1>: the staged changes (pre-commit, pre-merge-commit). The options pin the
# diff's form: a user's diff.noprefix, diff.mnemonicPrefix, diff.submodule, diff.renames, diff.interHunkContext
# or textconv filter must not change what is scanned.
privacy_scan_staged() {
    tmp=$(mktemp) || { echo "privacy: could not create a temporary file; commit stopped." >&2; return 1; }
    trap 'rm -f "$tmp"' EXIT
    if ! git -c core.quotepath=off diff --cached --no-color --no-ext-diff --no-textconv --submodule=short \
        --src-prefix=a/ --dst-prefix=b/ --full-index -M -U0 --inter-hunk-context=0 --diff-filter=ACMRT > "$tmp"; then
        echo "privacy: git diff --cached failed; commit stopped (the scan could not run)." >&2
        return 1
    fi
    privacy_scan diff "$1" 1 < "$tmp"
}

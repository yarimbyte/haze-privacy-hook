# Privacy scan rules shared by hooks/pre-commit, hooks/pre-merge-commit and hooks/commit-msg.
# A new kind of finding is added here and nowhere else: stop_rules() for what stops a commit, check() for
# what only warns.
# Runs under LC_ALL=C, so every string is bytes; the UTF-8 literals below are matched byte for byte.
# Input comes from the environment (ENVIRON, so no escape processing of Windows paths):
#   PRIVACY_MODE      diff: a unified diff (git diff -U0 [--full-index]); msg: a commit message file
#   PRIVACY_DENYLIST  denylist path, empty when there is none
#   PRIVACY_NUL       1 when the denylist holds NUL bytes (checked by the shell: awk strings and NUL do not mix)
#   PRIVACY_MERGE     1 while a merge is being committed: findings are reported as warnings (in a commit
#                     message only on the lines git generated, see git_line)
#   PRIVACY_BLOBS     1 when staged blobs can be read with git cat-file (binary files get the stop rules)
#   PRIVACY_COMMENT   msg: git's comment string (core.commentChar), empty when unknown ("auto")
#   PRIVACY_EDITOR    msg: 1 when git opened an editor for the message (git sets GIT_EDITOR=: otherwise)
#   PRIVACY_STRIP     msg: 1 when commit.cleanup strips comment lines (cleanup strip, or default in an editor)
#   PRIVACY_TEST_NET  an IPv4 range (a.b.c.d/n) whose addresses never warn, empty for none
# Exit 1 when the commit has to stop.

# Dropped before matching: combining marks (dot above, diaeresis, cedilla, breve, circumflex: decomposed
# I, o/u, s/c, g, a/i/u) and invisible characters that can sit inside a word (U+FEFF BOM, U+00AD soft
# hyphen, U+200B-U+200D zero-width space and joiners, U+2060 word joiner). Non-ASCII punctuation and
# spaces become an ASCII space, so they end a word: U+00A0-U+00BF (NBSP, guillemets, middle dot),
# U+2000-U+203F (typographic quotes, dashes, ellipsis, thin spaces, U+202F), U+205F-U+206F (medium
# space, invisible operators), U+2212 (minus), U+3000 and fullwidth punctuation U+FF00-U+FF0F and
# U+FF1A-U+FF20. Turkish letters (lead bytes \303 \304 \305) stay letters.
function fold(s) {
    gsub(/\314\207|\314\210|\314\247|\314\206|\314\202/, "", s)
    gsub(/\357\273\277|\302\255|\342\200[\213-\215]|\342\201\240/, "", s)
    gsub(/\302[\240-\277]|\342\200[\200-\277]|\342\201[\237-\257]|\342\210\222|\343\200\200|\357\274[\200-\217]|\357\274[\232-\240]/, " ", s)
    gsub("İ", "i", s); gsub("ı", "i", s); gsub("Î", "i", s); gsub("î", "i", s)
    gsub("Ş", "s", s); gsub("ş", "s", s); gsub("Ğ", "g", s); gsub("ğ", "g", s)
    gsub("Ü", "u", s); gsub("ü", "u", s); gsub("Û", "u", s); gsub("û", "u", s)
    gsub("Ö", "o", s); gsub("ö", "o", s); gsub("Ç", "c", s); gsub("ç", "c", s)
    gsub("Â", "a", s); gsub("â", "a", s)
    return tolower(s)
}
# The whole line folded, and in part[1..parts] the same text in pieces. Taking one value after another from a
# long line, or replacing in it, takes quadratic time (in macOS' awk split() by a pattern too), so the rules
# read the pieces. A piece ends after a character that no value they look for can hold, so none is cut in two:
# also after a slash behind a letter or a plus sign, which embedded base64 is full of (behind a digit it can be
# an address range).
function fold_line(text,    n, i, k, f) {
    n = length(text); parts = 0; f = ""
    for (i = 1; i <= n; i += k) {
        k = piece
        while (i + k <= n && !match(substr(text, i + k, piece), /[^A-Za-z0-9._%+:@\/\200-\377-]|[A-Za-z+]\//)) k += piece
        k = i + k <= n ? k + RSTART + RLENGTH - 1 : n - i + 1
        part[++parts] = fold(substr(text, i, k)); f = f part[parts]
    }
    return f
}
# Characters in a UTF-8 string (continuation bytes not counted).
function chars(s) { gsub(/[\200-\277]/, "", s); return length(s) }
# The first character, whole, and the length.
function mask(s,    c, i) {
    c = substr(s, 1, 1)
    for (i = 2; substr(s, i, 1) ~ /[\200-\277]/; i++) c = c substr(s, i, 1)
    return c "*** (" chars(s) " chars)"
}
# A letter or digit in folded text; any non-ASCII byte left after fold() counts as part of a letter.
function wordch(c) { return c != "" && (c ~ /[a-z0-9]/ || c ~ /[\200-\377]/) }
# The entry occurs with a word boundary on each side where the entry itself starts or ends with a letter
# or digit: entry "ali" hits "ali@", "Ali'nin" but not "valid", "alias", "çalı".
# Read in overlapping windows, because an entry can hold spaces and so lie across two pieces: a window has the
# entries that start in its stretch of the text, and the character on each side of them.
function deny_hit(f, v,    n, i, w, off, p, vl, b, a) {
    if (!index(f, v)) return 0
    vl = length(v); n = length(f)
    for (i = 1; i <= n; i += piece) {
        w = (i > 1 ? substr(f, i - 1, 1) : " ") substr(f, i, piece + vl)
        off = 1
        while ((p = index(substr(w, off + 1), v)) > 0) {
            p += off
            if (p > piece + 1) break
            b = substr(w, p - 1, 1)
            a = substr(w, p + vl, 1)
            if ((!wordch(substr(v, 1, 1)) || !wordch(b)) && (!wordch(substr(v, vl, 1)) || !wordch(a))) return 1
            off = p
        }
    }
    return 0
}
# 1 when the bytes are valid UTF-8. A denylist in another encoding would load and then match nothing.
function utf8_ok(s,    i, n, c, k, need) {
    n = length(s); i = 1
    while (i <= n) {
        c = ord[substr(s, i, 1)]
        if (c < 128) { i++; continue }
        if (c >= 194 && c <= 223) need = 1
        else if (c >= 224 && c <= 239) need = 2
        else if (c >= 240 && c <= 244) need = 3
        else return 0
        for (k = 1; k <= need; k++) { c = ord[substr(s, i + k, 1)]; if (c < 128 || c > 191) return 0 }
        i += need + 1
    }
    return 1
}
# The check digit of a Turkish tax number (VKN, 10 digits). One in ten random numbers passes it, which is why
# stop_rules() also asks for a keyword on the line.
function vkn_ok(d,    i, t, sum) {
    sum = 0
    for (i = 1; i <= 9; i++) {
        t = (substr(d, i, 1) + 10 - i) % 10
        sum += (t == 9) ? 9 : (t * 2 ^ (10 - i)) % 9
    }
    return (10 - sum % 10) % 10 == substr(d, 10, 1) + 0
}
# The two check digits of a Turkish identity number (TCKN, 11 digits, never starting with 0).
function tckn_ok(d,    i, odd, even, all) {
    if (substr(d, 1, 1) == "0") return 0
    odd = 0; even = 0; all = 0
    for (i = 1; i <= 9; i += 2) odd += substr(d, i, 1)
    for (i = 2; i <= 8; i += 2) even += substr(d, i, 1)
    if (((odd * 7 - even) % 10 + 10) % 10 != substr(d, 10, 1) + 0) return 0
    for (i = 1; i <= 10; i++) all += substr(d, i, 1)
    return all % 10 == substr(d, 11, 1) + 0
}
# An IPv4 address as one number, so that a range is a division.
function ip_num(ip,    o) {
    split(ip, o, ".")
    return ((o[1] * 256 + o[2]) * 256 + o[3]) * 256 + o[4]
}
# Reads "a.b.c.d/n" into netsize and netbase; 0 when it is not an IPv4 range.
function read_net(v,    p, o, i) {
    if (v !~ /^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+\/[0-9]+$/) return 0
    split(v, p, "/"); split(p[1], o, ".")
    for (i = 1; i <= 4; i++) if (o[i] + 0 > 255) return 0
    if (p[2] + 0 > 32) return 0
    netsize = 2 ^ (32 - p[2]); netbase = int(ip_num(p[1]) / netsize)
    return 1
}
# What kind of address this is when it says something about a network; empty for every other address.
function ip_kind(ip,    o) {
    split(ip, o, ".")
    if (o[1] > 255 || o[2] > 255 || o[3] > 255 || o[4] > 255) return ""
    if (netsize && int(ip_num(ip) / netsize) == netbase) return ""
    if (o[1] == 10) return "private network address"
    if (o[1] == 172 && o[2] >= 16 && o[2] <= 31) return "private network address"
    if (o[1] == 192 && o[2] == 168) return "private network address"
    if (o[1] == 100 && o[2] >= 64 && o[2] <= 127) return "Tailscale (CGNAT) address"
    return ""
}
# Reserved test domains (RFC 2606/6761) and no-reply service addresses pass.
function reserved_mail(a,    at, local, dom) {
    at = index(a, "@"); local = substr(a, 1, at - 1); dom = substr(a, at + 1)
    if (dom ~ /(^|\.)example\.(com|org|net)$/ || dom ~ /\.(example|test|invalid|localhost)$/) return 1
    if (local ~ /^no-?reply$/ || dom ~ /(^|\.)users\.noreply\.github\.com$/) return 1
    return 0
}
# A MAC address worth a warning: universally administered unicast (second hex digit 0/4/8/c), not an
# obvious placeholder. Locally administered (2/6/a/e, e.g. 02:00:00:..., aa:bb:...) and group addresses
# (odd digit) pass.
function real_mac(m,    sep, n) {
    sep = substr(m, 3, 1)
    if (substr(m, 6, 1) != sep || substr(m, 9, 1) != sep || substr(m, 12, 1) != sep || substr(m, 15, 1) != sep) return 0
    if (substr(m, 2, 1) !~ /[048c]/) return 0
    n = m; gsub(/-/, ":", n)
    return n != "00:00:00:00:00:00" && n != "00:11:22:33:44:55"
}

# Findings. quiet mode only counts (used to decide whether a file name has to be masked). During a merge
# a stop becomes a warning, in the commit message only on a line git wrote itself (gitline, scan_msg).
function finding(kind, what) {
    if (quiet) { qhits++; return }
    if (kind == "stop" && merge && (mode != "msg" || gitline)) kind = "merge"
    if (kind == "stop") {
        stops++
        if (!(where in stopped)) { stopped[where] = 1; stoplocs++ }
        print "privacy: STOP " where ": " what
    } else if (kind == "merge") {
        warns++
        print "privacy: warning (merge, not stopped) " where ": " what
    } else {
        warns++
        print "privacy: warning " where ": " what
    }
}
# The rules that stop a commit, on the line fold_line() read last (f). once != "" (binary content): each
# finding is reported once per file, with once appended (keys in seen[], cleared by the caller), and only with
# denylist entries of 5 or more characters (a shorter one turns up in random bytes too often).
function stop_rules(f, once,    s, i, k, h, d, nn, runs, numbers) {
    for (i = 1; i <= nd; i++) {
        if (once != "" && denyc[i] < 5) continue
        if (deny_hit(f, deny[i])) report(once, "d" i, "denylist line " denyln[i] ": " mask(deny[i]))
    }
    numbers = f ~ /vkn|tckn|vergi|kimlik|tax[ _-]?id|(^|[^a-z])tin([^a-z]|$)|(^|[^a-z])t\.?c\.?[ _-]*(no|kimlik)/
    for (k = 1; k <= parts; k++) {
        s = part[k]
        while (match(s, /[a-z0-9-]+(\.[a-z0-9-]+)*\.ts\.net/)) {
            h = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
            if (s ~ /^[a-z0-9-]/) continue
            if (h == "example.ts.net" || substr(h, length(h) - 14) == ".example.ts.net") continue
            report(once, "", "Tailscale host name: " substr(h, 1, 1) "***.ts.net")
        }
        nn = numbers ? split(part[k], runs, /[^0-9]+/) : 0
        for (i = 1; i <= nn; i++) {
            d = runs[i]
            if (length(d) == 10 && d !~ /^[1-9]00000000[0-9]$/ && vkn_ok(d)) report(once, "", "VKN with a valid check digit: " substr(d, 1, 2) "********")
            if (length(d) == 11 && d !~ /^[1-9]0000000[0-9][0-9][0-9]$/ && tckn_ok(d)) report(once, "", "TCKN with valid check digits: " substr(d, 1, 2) "*********")
        }
    }
}
# A finding that stops. In binary content the same one is printed once per file.
function report(once, key, what) {
    if (once == "") { finding("stop", what); return }
    if (key == "") key = what
    if (key in seen) return
    seen[key] = 1; finding("stop", what " " once)
}
# Every rule on one line of text: first what stops, then what only warns.
function check(text,    f, k) {
    f = fold_line(text)
    # The way out for a line that has to stay as it is.
    if (index(f, "privacy-allow")) return
    stop_rules(f, "")
    for (k = 1; k <= parts; k++) warn_rules(part[k])
}
# What only warns, on one piece of a line. Each loop cuts off what it has read, so a second value on the same
# line is found too.
function warn_rules(f,    s, h, before, ip, o, kind, m) {
    s = f
    while (match(s, /[a-z0-9._%+-]+@[a-z0-9-]+(\.[a-z0-9-]+)*\.[a-z][a-z]+/)) {
        h = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
        if (s ~ /^[a-z0-9-]/ || reserved_mail(h)) continue
        finding("warn", "email address outside the example domains: " mask(h))
    }
    s = f
    while (match(s, /[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+/)) {
        before = RSTART > 1 ? substr(s, RSTART - 1, 1) : ""
        ip = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
        # Part of a longer dotted number (a version), or a CIDR range in documentation.
        if (before ~ /[0-9.]/ || s ~ /^\.?[0-9]/ || s ~ /^\/[0-9]/) continue
        kind = ip_kind(ip)
        if (kind != "") { split(ip, o, "."); finding("warn", kind " " o[1] "." o[2] ".*.*") }
    }
    s = f
    while (match(s, /[0-9a-f][0-9a-f][:-][0-9a-f][0-9a-f][:-][0-9a-f][0-9a-f][:-][0-9a-f][0-9a-f][:-][0-9a-f][0-9a-f][:-][0-9a-f][0-9a-f]/)) {
        before = RSTART > 1 ? substr(s, RSTART - 1, 1) : ""
        m = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
        if (before ~ /[0-9a-f:-]/ || s ~ /^[0-9a-f:-]/) continue
        if (real_mac(m)) finding("warn", "MAC address (not locally administered): " substr(m, 1, 8) ":**:**:**")
    }
}
# Staged binary content: the stop rules (denylist entries of 5+ characters, *.ts.net, VKN/TCKN) on the
# printable runs of the raw bytes, folded like text, each finding once per file. As in strings(1), every
# byte below 0x20 except TAB, and 0x7F, ends a run (a line here). Read twice: as is, then with NUL bytes
# dropped first (ASCII text saved as UTF-16). No privacy-allow and no warnings inside binary content.
function scan_blob(hash,    cmd, line, k) {
    if (hash !~ /^[0-9a-f]+$/ || hash ~ /^0+$/) return
    if (system("git cat-file -e " hash " 2>/dev/null") != 0) { finding("stop", "could not read the staged binary content"); return }
    split("", seen)
    for (k = 1; k <= 2; k++) {
        cmd = "git cat-file blob " hash " | " (k == 2 ? "tr -d '\\000' | " : "") "tr '\\000-\\010\\012-\\037\\177' '[\\n*]'"
        while ((cmd | getline line) > 0) stop_rules(fold_line(line), "(binary content)")
        if (close(cmd) != 0) finding("stop", "could not read the staged binary content")
    }
}
# Called once a file's diff header is complete: the file name itself, then binary content.
function finish_file(    shown) {
    if (!pending) return
    pending = 0
    quiet = 1; qhits = 0; where = ""; check(path); quiet = 0
    shown = qhits ? "<file name hidden: " mask(path) ">" : path
    if (added || renamed) { where = shown " (file name)"; check(path) }
    where = shown
    if (binary) {
        if (blobs) scan_blob(newhash)
        finding("warn", blobs ? "binary file, only the stop rules were checked" : "binary file, not scanned")
    }
    label = shown
}

BEGIN {
    mode = ENVIRON["PRIVACY_MODE"]; denylist = ENVIRON["PRIVACY_DENYLIST"]
    merge = ENVIRON["PRIVACY_MERGE"] == "1"; blobs = ENVIRON["PRIVACY_BLOBS"] == "1"
    # Every rule here counts bytes. An awk that counts characters even under LC_ALL=C would miss values.
    if (length("\304\260") != 2 || length(sprintf("%c", 200)) != 1) {
        print "privacy: STOP: this awk does not work on bytes under LC_ALL=C, so the scan cannot run. Use gawk or mawk."
        encerr = 1
        exit 1
    }
    piece = 4096; netsize = 0
    if (ENVIRON["PRIVACY_TEST_NET"] != "" && !read_net(ENVIRON["PRIVACY_TEST_NET"])) {
        print "privacy: STOP: privacyhook.testNetwork is not an IPv4 range such as 192.0.2.0/24."
        encerr = 1
        exit 1
    }
    for (i = 1; i < 256; i++) ord[sprintf("%c", i)] = i
    nd = 0; short = 0; n = 0; bad = ""
    if (denylist != "") {
        if (ENVIRON["PRIVACY_NUL"] == "1") bad = "is not saved as UTF-8 (it holds NUL bytes, e.g. UTF-16)"
        while (bad == "" && (got = (getline line < denylist)) > 0) {
            n++
            if (n == 1 && substr(line, 1, 3) == "\357\273\277") line = substr(line, 4)
            if (!utf8_ok(line)) { bad = "is not saved as UTF-8 (invalid UTF-8 on line " n ", e.g. Windows-1254)"; break }
            sub(/\r$/, "", line)
            if (index(line, "\r")) { bad = "has a line ending inside line " n " (CR only, the old Mac format)"; break }
            sub(/^[ \t]+/, "", line); sub(/[ \t]+$/, "", line)
            if (line == "" || substr(line, 1, 1) == "#") continue
            # Trimmed again after fold(): a trailing NBSP or thin space is an ASCII space by then.
            v = fold(line); sub(/^[ \t]+/, "", v); sub(/[ \t]+$/, "", v)
            if (chars(v) < 3) { short++; continue }
            deny[++nd] = v; denyln[nd] = n; denyc[nd] = chars(v)
        }
        if (bad == "" && got < 0) bad = "could not be read"
        close(denylist)
    }
    if (bad != "") {
        print "privacy: STOP: the denylist " denylist " " bad "."
        print "Open it in an editor and save it as UTF-8 with ordinary line endings, then commit again. The scan does not run until then."
        encerr = 1
        exit 1
    }
    if (mode == "msg") {
        where = "commit message"; cc = ENVIRON["PRIVACY_COMMENT"]; ccl = length(cc)
        editor = ENVIRON["PRIVACY_EDITOR"] == "1"; strip = ENVIRON["PRIVACY_STRIP"] == "1"
    }
}

mode == "msg" { msg[++nmsg] = $0; sub(/\r$/, "", msg[nmsg]); next }
/^diff --git / {
    finish_file()
    pending = 1; header = 1; added = 0; renamed = 0; binary = 0; newhash = ""
    rest = substr($0, 12); k = (length(rest) - 5) / 2
    path = rest
    if (substr(rest, 1, 2) == "a/" && k == int(k) && k > 0 && substr(rest, k + 3) == " b/" substr(rest, 3, k)) path = substr(rest, 3, k)
    next
}
header && /^new file mode / { added = 1; next }
header && /^rename to / { renamed = 1; path = substr($0, 11); next }
header && /^copy to / { renamed = 1; path = substr($0, 9); next }
header && /^index / { newhash = $2; sub(/^[0-9a-f]*\.\./, "", newhash); next }
header && /^Binary files / { binary = 1; next }
# git ends a name holding a space with a TAB on the ---/+++ lines.
header && /^\+\+\+ / { p = substr($0, 5); sub(/\t$/, "", p); if (substr(p, 1, 2) == "b/") p = substr(p, 3); path = p; next }
/^@@ / {
    header = 0; finish_file()
    if (match($0, /\+[0-9]+/)) ln = substr($0, RSTART + 1, RLENGTH - 1) + 0
    next
}
header { next }
/^\+/ { line = substr($0, 2); sub(/\r$/, "", line); where = label ":" ln; check(line); ln++ }

# The commit message, read whole. Comment lines are skipped only when git strips them. The template is
# trusted only in an editor (with -m, -F or --no-edit every line was typed or generated, never a
# template) and only as git's full sentence pair: "<c> Please enter the commit message for your changes.
# Lines starting" followed by "<c> with '<c>' will be ignored" (strip) or "... will be kept" (keep; it wins
# when both are present). git's scissors pair without either sentence is --cleanup=scissors: comment
# lines above the scissors stay, so they are scanned. A template saying none of this (another language)
# leaves commit.cleanup to decide. Otherwise (-m, -F, --no-edit, cleanup whitespace or verbatim,
# core.commentChar auto) comment lines stay in the commit and are scanned. Everything from git's scissors
# line down is skipped, but only in an editor and only when git's next line follows it, so a scissors
# line typed into the message hides nothing.
function is_scissors(i) {
    return msg[i] == cc " ------------------------ >8 ------------------------" && msg[i + 1] == cc " Do not modify or remove the line above."
}
# During a merge only the "<c> Conflicts:" block with its "<c><TAB>file" lines is a warning: those
# files already passed the scan on their own commits. Everything else stops, the default subject too:
# the branch names in it were chosen by a person and no hook ever scanned them.
function git_line(i) {
    if (ccl && msg[i] == cc " Conflicts:") { inconf = 1; return 1 }
    if (inconf && ccl && substr(msg[i], 1, ccl + 1) == cc "\t") return 1
    inconf = 0
    return 0
}
function scan_msg(    i, ign, kept, cut) {
    if (ccl && editor) for (i = 1; i <= nmsg; i++) {
        if (msg[i] == cc " Please enter the commit message for your changes. Lines starting") {
            if (index(msg[i + 1], cc " with '" cc "' will be ignored") == 1) ign = 1
            if (index(msg[i + 1], cc " with '" cc "' will be kept") == 1) kept = 1
        }
        if (is_scissors(i)) cut = 1
    }
    if (kept) strip = 0
    else if (ign) strip = 1
    else if (cut) strip = 0
    for (i = 1; i <= nmsg; i++) {
        if (ccl && editor && is_scissors(i)) break
        gitline = git_line(i)
        if (ccl && strip && substr(msg[i], 1, ccl) == cc) continue
        where = "commit message:" i; check(msg[i])
    }
    gitline = 0
}

END {
    if (encerr) exit 1
    if (mode == "msg") scan_msg()
    finish_file()
    if (stops || warns) {
        if (denylist == "") print "privacy: no denylist file, only the generic rules ran"
        else print "privacy: " nd " denylist entr(ies) loaded" (short ? ", " short " under 3 characters ignored" : "")
    }
    if (stops) {
        print ""
        print "Commit stopped: " stops " finding(s) on " stoplocs " line(s) or file name(s)."
        print "Replace each value with a fictional one (owner@example.com, host.example.ts.net, 192.0.2.x,"
        print "VKN 1000000000) or keep it out of git, then commit again. A line that has to stay as it is"
        print "can carry the word privacy-allow."
        exit 1
    }
}

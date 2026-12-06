#!/usr/bin/env python3
# tools/leak_scan.py
# ============================================================
# As Above, So Below. As Within, So Without.
# The Future Dictates the Past and the Past is Always Present.
# ============================================================

"""leak_scan.py -- counts-only gate against secrets and absolute paths entering git.

    python tools/leak_scan.py [--staged | --worktree] [--untracked | --no-untracked] [--root DIR]
                              [--names-file FILE] [--json]

Ported from IndiOSINT's tools/leak_scan.py (GhostMan612/IndiOSINT, fetched via
`gh api` 6 Dec 2026). The FamilySearch ARK / person-ID checks were dropped --
this repo has no FamilySearch surface -- and the patterns were adapted to this
repo's secret shapes: keystore passwords (storePassword / keyPassword), Firebase
and Play service-account JSON (forbidden paths plus a service-account JSON
`type` marker), google-services.json, key.properties / local.properties, .env
files, and API-key shapes including Stripe live/test keys. The counts-only
report shape, the added-lines-only scope, and the fail-closed exit codes are
unchanged from the IndiOSINT gate.

What is scanned (added lines only -- a line you did not touch is not your leak):
  --staged     the index against HEAD. This is what .githooks/pre-commit uses.
  --worktree   the working tree against HEAD (staged and unstaged tracked changes).
  --untracked  files git neither tracks nor ignores, whole.
  default      --staged plus untracked files. File paths are scanned too.
  Binary files and untracked files over 1 MB are skipped and counted. There is
  no third-party source tree in this repo, so there is no skip prefix: every
  tracked path is authored here.

What counts as a hit
  forbidden path          a path the repository must never track: keystores and
                          key.properties, google-services.json, service-account
                          JSON in any of its names, .env files, secrets files,
                          the local leak-gate cache and local Firebase tooling.
  full real-name          a phrase from the optional local names file (tools/.cache/leak_names.txt, gitignored, one name per
                          line, `#` comments) on an added line or in a path. Never silenced by an allow marker.
  absolute path           a drive-letter path (also with doubled backslashes), a user-home path (Users or home), or a Git
                          Bash mount of a user profile. Paths under ALLOWED_PATH_ROOTS -- this project and the read-only
                          reference repositories named in AGENTS.md / RULES.md -- are not hits.
  api key shape / private key block / credential assignment / authorization header literal / email address
                          (example.* , localhost, noreply and similar addresses excepted)
  A credential assignment is a quoted 8+ character literal after password|secret|api_key|token|passphrase|psk|
  bearer (or an UPPER_SNAKE ..._PASSWORD|..._PASSPHRASE|... assignment, quoted or bare). An Authorization header
  carrying a literal Bearer token of 6+ characters is a hit on its own; dynamic `Bearer $value` / `Bearer {token}`
  forms and placeholders (`Bearer <JWT>`) are not.
  service-account json    a service-account JSON `type` marker on an added line: a key body pasted into source
                          rather than its file. The key files themselves are caught by forbidden path.
  NOT seen: a bare high-entropy string with no credential word near it, a secret split across lines, history (only
  added lines are read, so a leak already committed is not found), and any name that is not in the optional list.

The matched strings are NEVER printed. Output is category counts plus file:line locations. A deliberately synthetic example
line can carry `leak-scan: allow` in a comment to silence the pattern and ID categories on that line.

Exit 0: clean. Exit 1: at least one hit (block the commit). Exit 2: the scan itself could not run -- the pre-commit hook
treats that as a block too, because a gate that fails open is not a gate.

The CI backstop (the same scan over the committed diff, `--base`) is applied separately in .github/workflows -- the
token on this VM cannot touch workflow files, so that half is a patch for Glenn to apply, not part of this port.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
from collections import defaultdict

MIN_NAME_LEN = 4
MAX_UNTRACKED_BYTES = 1_000_000
MAX_LOCATIONS = 6
DEFAULT_NAMES_FILE = os.path.join("tools", ".cache", "leak_names.txt")
ALLOW = re.compile(r"leak-scan:\s*allow", re.I)

# Paths git must never track: every secret shape .gitignore already names (keystores, key.properties,
# google-services.json, service-account JSON in all its spellings, .env / secrets files), plus the local
# leak-gate cache and the local-only Firebase tooling dir. A path here blocks even a force-add.
FORBIDDEN_PATHS = re.compile(
    r"(^|/)\.env(\..*)?$"
    r"|\.env$"
    r"|(^|/)secrets\.json$"
    r"|(^|/)credentials\.json$"
    r"|(^|/)secrets/"
    r"|(?i:(^|/)[^/]*service-account[^/]*\.json$)"
    r"|(?i:(^|/)serviceAccountKey\.json$)"
    r"|firebase-adminsdk-[^/]*\.json$"
    r"|(?i:(^|/)firebase[-_]key\.json$)"
    r"|(?i:(^|/)firebase-service-key\.json$)"
    r"|(?i:(^|/)play-key\.json$)"
    r"|(^|/)google-services\.json$"
    r"|(?i:(^|/)key\.properties$)"
    r"|(?i:(^|/)local\.properties$)"
    r"|(?i:\.(jks|keystore|p12|pfx|pem)$)"
    r"|^tools/\.cache/"
    r"|^tools/local/")

# Absolute paths that are not a leak: this project and the read-only reference repositories AGENTS.md / RULES.md name.
ALLOWED_PATH_ROOTS = re.compile(
    r"[A-Za-z]:[\\/]{1,2}(?:Recovery for All|venv-hub|pathfinder_god|Sovereign Nodes"
    r"|sovereign_mantle|sovereign_tagger|Sovereign-Atlas-Engine|Metro IntelliTrip|vision engine)(?![\w-])"
    r"|/[a-z]/(?:Recovery for All|venv-hub|pathfinder_god|sovereign_mantle|sovereign_tagger|Sovereign-Atlas-Engine"
    r"|vision engine)(?![\w-])")
_ABS_PATH = re.compile(
    r"(?<![\w\\?])[A-Za-z]:[\\/]{1,2}[\w$%.~-]"                     # drive-letter path, also with doubled backslashes
    # (`?` excluded: a regex inline-flag group such as `(?i:\b` has the same letter-colon-backslash shape)
    r"|(?<![\w.])/(?:Users|home)/[\w.-]+/"                          # user-home path on macOS / Linux
    r"|(?<![\w.])/[a-z]/(?:Users|Windows)\b")                       # Git Bash drive mount of a user profile / system dir

_BENIGN_EMAIL_DOMAIN = re.compile(
    r"@(?:example\.(?:com|org|net)|localhost|invalid|test|users\.noreply\.github\.com)\b|noreply@anthropic\.com", re.I)
_EMAIL = re.compile(r"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}")


def _abs_path_in(text):
    """True when the line holds an absolute path that is not under an allowed project or reference root."""
    for m in _ABS_PATH.finditer(text):
        if not ALLOWED_PATH_ROOTS.match(text, m.start()):
            return True
    return False


def _email_in(text):
    return any(not _BENIGN_EMAIL_DOMAIN.search(m.group(0)) for m in _EMAIL.finditer(text))


PATTERNS = {
    "api key shape": re.compile(
        r"sk-[A-Za-z0-9]{20,}|sk_(?:live|test)_[A-Za-z0-9]{16,}|AIza[0-9A-Za-z_-]{20,}|ghp_[A-Za-z0-9]{20,}"
        r"|github_pat_[A-Za-z0-9_]{20,}|glpat-[A-Za-z0-9_-]{20,}|xox[abprs]-[A-Za-z0-9-]{10,}|AKIA[0-9A-Z]{16}"),
    "private key block": re.compile(r"-----BEGIN [A-Z ]*PRIVATE KEY-----"),
    # A quoted literal after a credential word, or an UPPER_SNAKE env/properties assignment (case-sensitive on purpose:
    # a camelCase Kotlin identifier such as `authToken = buildToken()` is code, not a stored secret).
    # The credential words include storePassword/keyPassword (this repo's release-signing shape), passphrase/psk/bearer.
    # The leading boundary also accepts `_`, so an UPPER_SNAKE component such as `..._PASSPHRASE` matches; a letter
    # before the word still excludes camelCase code.
    "credential assignment": re.compile(
        r"(?i:(?:^|[^A-Za-z])(?:password|secret|api[_-]?key|token|storePassword|keyPassword|passphrase|psk|bearer)"
        r"\b\s*[:=]\s*[\"'][^\"']{8,}[\"'])"
        r"|\b[A-Z][A-Z0-9_]*(?:PASSWORD|SECRET|API_KEY|TOKEN|PASSPHRASE|PSK|BEARER)\s*=\s*[\"'][^\"']{8,}[\"']"
        r"|\b[A-Z][A-Z0-9_]*(?:PASSWORD|SECRET|API_KEY|TOKEN|PASSPHRASE|PSK|BEARER)\s*=\s*[^\s\"'$%{(<]{8,}"),
    # A hardcoded `Authorization: Bearer ...` header literal. The token minimum is 6, not 8: the two
    # literals this was written for are 6 characters. Dynamic forms (`Bearer $value`, `Bearer {token}`, `Bearer %s`)
    # do not match -- the character right after `Bearer ` is not a token character -- and neither does a placeholder
    # (`Bearer <JWT>`). The `Authorization` anchor keeps prose such as "Bearer credential must be nonempty" out.
    "authorization header literal": re.compile(
        r"(?i:authorization[\"']?\s*[:,]\s*[\"']?bearer\s+[A-Za-z0-9._~+/-]{6,})"),
    # A service-account JSON body pasted into source: the `"type"` field set to the service-account value.
    # The key files themselves are caught by forbidden path; this catches the pasted-body shape.
    "service-account json": re.compile(r'"type"\s*:\s*"service_account"'),
}
# Checks that need more than one regex: a function of the line, true when it holds a hit.
LINE_CHECKS = {
    "absolute path": _abs_path_in,
    "email address": _email_in,
}
CATEGORIES = ("forbidden path", "full real-name") + tuple(PATTERNS) + tuple(LINE_CHECKS)


def norm(text):
    return " ".join(text.split()).casefold()


def load_names(path):
    """(compiled phrase patterns, count skipped as too short). Names are matched, never printed."""
    patterns, skipped = [], 0
    try:
        with open(path, encoding="utf-8", errors="replace") as fh:
            lines = fh.read().splitlines()
    except OSError:
        return [], 0
    seen = set()
    for raw in lines:
        flat = norm(raw)
        if not flat or flat.startswith("#") or flat in seen:
            continue
        seen.add(flat)
        if len(flat) < MIN_NAME_LEN:
            skipped += 1
            continue
        patterns.append(re.compile(r"(?<![^\W\d_])" + re.escape(flat) + r"(?![^\W\d_])"))
    return patterns, skipped


# --- git ---------------------------------------------------------------------------------------------------------

def git(root, *args):
    return subprocess.run(["git", "-C", root, "-c", "core.quotepath=off", *args], capture_output=True, text=True,
                          encoding="utf-8", errors="replace")


def parse_added(diff_text):
    """(path, line number, text) for every added line of a `git diff -U0` listing."""
    added, path, lineno, in_header = [], None, 0, True
    for line in diff_text.splitlines():
        if line.startswith("diff --git "):
            in_header = True
            path = None
        elif in_header and line.startswith("+++ "):
            name = line[4:].split("\t")[0]
            path = None if name == "/dev/null" else (name[2:] if name.startswith("b/") else name)
        elif line.startswith("@@"):
            in_header = False
            m = re.search(r"\+(\d+)", line)
            lineno = int(m.group(1)) - 1 if m else 0
        elif not in_header and line.startswith("+") and path:
            lineno += 1
            added.append((path, lineno, line[1:]))
    return added


def collect(root, staged, worktree, untracked, base=None):
    """The added lines to scan, plus what was skipped."""
    added, stats = [], {"files": 0, "untracked_files": 0, "binary": 0, "oversize": 0}
    diff_args = ["diff", "-U0", "--no-color", "--no-ext-diff", "-M", "--diff-filter=ACMR"]
    if staged or worktree or base:
        target = [base, "HEAD"] if base else (["HEAD"] if worktree else ["--cached"])
        done = git(root, *diff_args, *target)
        if done.returncode not in (0, 1):
            raise RuntimeError("git diff failed")
        added += parse_added(done.stdout)
        listing = git(root, "diff", "--name-only", "--diff-filter=ACMR", "-M", *target)
        if listing.returncode != 0:
            raise RuntimeError("git diff --name-only failed")
        for p in listing.stdout.splitlines():
            stats["files"] += 1
            added.append((p, 0, p))                               # the path itself is scanned
    if untracked:
        listing = git(root, "ls-files", "--others", "--exclude-standard", "-z")
        if listing.returncode != 0:
            raise RuntimeError("git ls-files failed")
        for rel in [p for p in listing.stdout.split("\0") if p]:
            full = os.path.join(root, rel)
            try:
                if os.path.getsize(full) > MAX_UNTRACKED_BYTES:
                    stats["oversize"] += 1
                    continue
                with open(full, "rb") as fh:
                    raw = fh.read()
            except OSError:
                continue
            if b"\0" in raw[:8000]:
                stats["binary"] += 1
                continue
            stats["untracked_files"] += 1
            added.append((rel, 0, rel))
            for n, text in enumerate(raw.decode("utf-8", "replace").splitlines(), 1):
                added.append((rel, n, text))
    return added, stats


# --- scan --------------------------------------------------------------------------------------------------------

def scan(added, name_patterns):
    """{category: [(path, line), ...]} for the lines in `added`. Real strings are used for matching and then dropped."""
    hits = defaultdict(set)
    for path, n, text in added:
        if n == 0 and FORBIDDEN_PATHS.search(path):
            hits["forbidden path"].add((path, 0))
        if name_patterns:
            flat = norm(text)
            if any(p.search(flat) for p in name_patterns):
                hits["full real-name"].add((path, n))
        if n == 0 or ALLOW.search(text):
            continue
        for label, rx in PATTERNS.items():
            if rx.search(text):
                hits[label].add((path, n))
        for label, check in LINE_CHECKS.items():
            if check(text):
                hits[label].add((path, n))
    return {label: sorted(places) for label, places in hits.items() if places}


def render(hits, names_count, names_skipped, stats, scope):
    lines = ["leak_scan: scope=%s" % scope]
    if names_count:
        lines.append("  names: %d loaded from the local names file (never printed)%s" % (
            names_count, "; %d too short to use" % names_skipped if names_skipped else ""))
    else:
        lines.append("  names: none loaded (optional %s absent or empty) -- only the pattern checks ran" % (
            DEFAULT_NAMES_FILE.replace(os.sep, "/")))
    lines.append("  scanned: %d changed file(s), %d untracked file(s); skipped %d binary, %d over 1 MB" % (
        stats["files"], stats["untracked_files"], stats["binary"], stats["oversize"]))
    total = 0
    for label in CATEGORIES:
        places = hits.get(label, [])
        total += len(places)
        where = "   at " + ", ".join("%s:%d" % p if p[1] else p[0] for p in places[:MAX_LOCATIONS]) if places else ""
        more = " (+%d more)" % (len(places) - MAX_LOCATIONS) if len(places) > MAX_LOCATIONS else ""
        lines.append("  %-22s %3d%s%s" % (label, len(places), where, more))
    lines.append("result: %d hit location(s) -- %s" % (total, "BLOCK" if total else "clean"))
    if total:
        lines.append("  fix the lines; a deliberately synthetic example may carry `leak-scan: allow` (never for a real name)")
    return lines, total


def main(argv=None):
    ap = argparse.ArgumentParser(description="Counts-only scan for private identifiers, secrets and absolute paths in "
                                             "what is about to be committed.")
    ap.add_argument("--root", default=os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    mode = ap.add_mutually_exclusive_group()
    mode.add_argument("--staged", action="store_true", help="only the staged diff (the pre-commit hook)")
    mode.add_argument("--worktree", action="store_true", help="the working tree against HEAD instead of the index")
    mode.add_argument("--base", help="CI: scan committed additions from this full commit SHA to HEAD")
    ap.add_argument("--untracked", dest="untracked", action="store_true", default=None, help="also scan untracked files")
    ap.add_argument("--no-untracked", dest="untracked", action="store_false")
    ap.add_argument("--names-file", default=None, help="local-only names list (default: %s under --root)" % (
        DEFAULT_NAMES_FILE.replace(os.sep, "/")))
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args(argv)
    if args.base and not re.fullmatch(r"(?:[0-9a-fA-F]{40}|[0-9a-fA-F]{64})", args.base):
        print("leak_scan: invalid CI base commit", file=sys.stderr)
        return 2
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="replace")
    untracked = (not args.staged) if args.untracked is None else args.untracked
    names_path = args.names_file or os.path.join(args.root, DEFAULT_NAMES_FILE)
    try:
        added, stats = collect(args.root, not args.worktree and not args.base, args.worktree, untracked, args.base)
        name_patterns, names_skipped = load_names(names_path)
        hits = scan(added, name_patterns)
    except (RuntimeError, OSError, subprocess.SubprocessError) as exc:
        print("leak_scan: could not run (%s)" % type(exc).__name__, file=sys.stderr)
        return 2
    scope = ("committed-range" if args.base else ("worktree" if args.worktree else "staged")) + ("+untracked" if untracked else "")
    lines, total = render(hits, len(name_patterns), names_skipped, stats, scope)
    if args.json:
        print(json.dumps({"scope": scope, "names": len(name_patterns), "stats": stats, "total": total,
                          "hits": {k: ["%s:%d" % p for p in v] for k, v in hits.items()}}, indent=2, sort_keys=True))
    else:
        print("\n".join(lines))
    return 1 if total else 0


if __name__ == "__main__":
    sys.exit(main())

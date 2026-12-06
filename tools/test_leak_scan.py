#!/usr/bin/env python3
# tools/test_leak_scan.py
# ============================================================
# As Above, So Below. As Within, So Without.
# The Future Dictates the Past and the Past is Always Present.
# ============================================================

"""Synthetic-only tests for tools/leak_scan.py (no real values; every leak string is assembled at runtime).

Run from the repository root:  python tools/test_leak_scan.py     (or: python -m pytest tools/test_leak_scan.py)

Ported from IndiOSINT's tools/test_leak_scan.py (same shape, same harness):
unit checks over `leak_scan.scan`, end-to-end staged scans in a scratch repo,
and a hook test that proves a seeded fake secret fails BOTH the pre-commit
hook and a direct scan run. The FamilySearch cases were dropped with the
checks they covered; the keystore / service-account / .env cases are new.
"""

import contextlib
import io
import os
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import leak_scan as ls  # noqa: E402

REPO_ROOT = os.path.dirname(HERE)

# Assembled at runtime so this file never holds a real-looking ID, path, key or address on one source line.
ABS_USER = "C:" + "\\" + "Users" + "\\" + "someone" + "\\" + "notes.txt"
ABS_DOUBLED = "C:" + "\\\\" + "Users" + "\\\\" + "someone"
ABS_ALLOWED = "C:" + "\\" + "Recovery for All" + "\\" + "tools" + "\\" + "leak_scan.py"
ABS_REF = "C:" + "\\" + "sovereign_mantle" + "\\" + "tools"
ABS_REF_SPACED = "C:" + "\\" + "Metro IntelliTrip" + "\\" + "README.md"
ABS_UNIX_HOME = "/" + "home/" + "someone/" + "project"
ABS_GITBASH = "/" + "c/" + "Users/" + "someone"
REAL_EMAIL = "someone@" + "realdomain.net"
BENIGN_EMAIL = "someone@" + "example.com"
NOREPLY = "12345+user@" + "users.noreply.github.com"
API_KEY = "sk-" + "A" * 24
SK_LIVE = "sk_live_" + "B" * 24
SK_TEST = "sk_test_" + "B" * 24
GLPAT = "glpat-" + "C" * 24
PRIVATE_KEY = "-----BEGIN " + "RSA PRIVATE KEY-----"
CRED = "pass" + "word = '" + "hunter2hunter2" + "'"
CRED_ENV = "RELEASE_STORE_" + "PASSWORD=" + "abcdef123456"
# Recovery shapes: release-signing passwords, a pasted service-account JSON marker, and a hardcoded
# Authorization Bearer literal (Kotlin and Python spellings). All synthetic, assembled at runtime.
STORE_PW = "storePassword = '" + "synthetic-store-pass-0123456789" + "'"
KEY_PW = "keyPassword = '" + "synthetic-key-pass-0123456789" + "'"
SERVICE_MARKER = '"type"' + ': "service_' + 'account"'
PSK_CONST = "private const val " + "DATA_PATH_PASSPHRASE = \"" + "synthetic-passphrase-0123456789" + "\""
PSK_SNAKE = "wifi_psk = \"" + "synthetic-psk-0123456789" + "\""
BEARER_ASSIGN = "bearer = \"" + "synthetic-bearer-0123456789" + "\""
AUTH_KT = ".header(\"Authorization\", \"Bearer " + "synth-" + "K" * 8 + "\")"
AUTH_PY = "headers={\"Authorization\": \"Bearer " + "synth-" + "P" * 8 + "\"}"
AUTH_DYNAMIC = "create(\"Authorization\", \"Bearer \" + token)"
AUTH_PLACEHOLDER = "Authorization: Bearer <JWT>"
NAME = "Zzyzx " + "Qwertyuiop"


def hits_for(text, path="docs/example.md", names=None):
    """Category set found when `text` is one added line of `path`."""
    found = ls.scan([(path, 1, text)], names or [])
    return set(found)


def test_absolute_paths():
    assert hits_for(ABS_USER) == {"absolute path"}
    assert hits_for(ABS_DOUBLED) == {"absolute path"}
    assert hits_for(ABS_UNIX_HOME) == {"absolute path"}
    assert hits_for(ABS_GITBASH) == {"absolute path"}
    assert hits_for("run " + ABS_ALLOWED) == set()                                 # this project
    assert hits_for("read-only: " + ABS_REF) == set()                              # a reference repository
    assert hits_for("read-only: " + ABS_REF_SPACED) == set()                       # a reference repository with a space
    assert hits_for("copy " + ABS_ALLOWED + " to " + ABS_USER) == {"absolute path"}   # one bad path spoils the line
    assert hits_for("https://example.org/docs/page") == set()                      # a URL is not a drive path
    assert hits_for("curl http://localhost:8080/api") == set()
    assert hits_for("rx = re.compile(r'(?i:" + "\\" + "bword" + "\\" + "b)')") == set()   # inline-flag group, not a drive path


def test_email_secrets_and_credentials():
    assert hits_for(REAL_EMAIL) == {"email address"}
    assert hits_for(BENIGN_EMAIL) == set()
    assert hits_for(NOREPLY) == set()
    assert hits_for("key=" + API_KEY) == {"api key shape"}
    assert hits_for("key=" + SK_LIVE) == {"api key shape"}
    assert hits_for("key=" + SK_TEST) == {"api key shape"}
    assert hits_for("tok" + "en=" + GLPAT) == {"api key shape"}
    assert hits_for(PRIVATE_KEY) == {"private key block"}
    assert hits_for(CRED) == {"credential assignment"}
    assert hits_for(CRED_ENV) == {"credential assignment"}
    assert hits_for("password = " + "'$" + "{env}'") == set()                      # short or interpolated: not a literal
    assert hits_for("const val TOKEN_TTL = 3600") == set()
    assert hits_for("val authToken = buildToken(session)") == set()                # camelCase code is not a stored secret


def test_service_account_and_keystore_shapes():
    assert hits_for(SERVICE_MARKER) == {"service-account json"}            # a key body pasted into source
    assert hits_for(STORE_PW) == {"credential assignment"}                 # release-signing shape
    assert hits_for(KEY_PW) == {"credential assignment"}
    # the property reads in android/app/build.gradle.kts are lookups, not literals
    assert hits_for('keyPassword = keystoreProperties.getProperty("keyPassword") as String?') == set()
    assert hits_for('storePassword = keystoreProperties.getProperty("storePassword") as String?') == set()


def test_passphrase_psk_bearer_and_auth_header():
    assert hits_for(PSK_CONST) == {"credential assignment"}
    assert hits_for(PSK_SNAKE) == {"credential assignment"}
    assert hits_for(BEARER_ASSIGN) == {"credential assignment"}
    assert hits_for(AUTH_KT) == {"authorization header literal"}           # Kotlin spelling
    assert hits_for(AUTH_PY) == {"authorization header literal"}           # Python spelling
    assert hits_for(AUTH_DYNAMIC) == set()                                 # a variable token is not a literal
    assert hits_for(AUTH_PLACEHOLDER) == set()                             # a placeholder is not a literal
    assert hits_for("headers = {'Authorization': f'Bearer {token}'}") == set()
    assert hits_for("require(value.isNotBlank()) { \"Bearer credential must be nonempty.\" }") == set()


def test_allow_marker_silences_patterns_but_not_names():
    line = ABS_USER + "  # leak-scan: allow"
    assert hits_for(line) == set()
    assert hits_for("key=" + API_KEY + "  # leak-scan: allow") == set()
    pats = [ls.re.compile(r"(?<![^\W\d_])" + ls.re.escape(ls.norm(NAME)) + r"(?![^\W\d_])")]
    assert hits_for(NAME + "  # leak-scan: allow", names=pats) == {"full real-name"}


def test_forbidden_paths():
    bad = ["android/key.properties", "android/app/key.properties", "local.properties",
           "android/app/google-services.json", "fastlane/play-service-account.json",
           "keys/serviceAccountKey.json", "firebase-adminsdk-abc123.json", "firebase-service-key.json",
           "firebase_key.json", "play-key.json", ".env", ".env.local", "config/.env",
           "secrets.json", "app/secrets/keys.txt", "credentials.json",
           "app/release.jks", "debug.keystore", "certs/x.p12", "certs/x.pem",
           "tools/.cache/leak_names.txt", "tools/local/claim.mjs"]
    for p in bad:
        assert set(ls.scan([(p, 0, p)], [])) == {"forbidden path"}, p
    ok = ["docs/WORK_LOG.md", "tools/leak_scan.py", ".githooks/pre-commit", "android/app/build.gradle.kts",
          "lib/services/meeting_finder_service.dart", "firebase.json", "firestore.rules"]
    for p in ok:
        assert ls.scan([(p, 0, p)], []) == {}, p


def test_names_file_loading_and_matching():
    with tempfile.TemporaryDirectory() as d:
        f = os.path.join(d, "names.txt")
        with open(f, "w", encoding="utf-8") as fh:
            fh.write("# comment\n\n" + NAME + "\nab\n" + NAME.upper() + "\n")
        pats, skipped = ls.load_names(f)
        assert len(pats) == 1 and skipped == 1                                    # duplicate folded, short one skipped
        assert hits_for("met " + NAME.lower() + " today", names=pats) == {"full real-name"}
        assert hits_for("met " + NAME + "x today", names=pats) == set()            # whole-phrase match only
        assert set(ls.scan([("notes/" + NAME.replace(" ", "_") + ".md", 0, "notes/" + NAME + ".md")], pats)) == {
            "full real-name"}                                                      # a file path is scanned for names
        assert ls.load_names(os.path.join(d, "missing.txt")) == ([], 0)


def test_parse_added_line_numbers():
    # `git diff -U0` shape: no context lines, one `@@` header per hunk
    diff = ("diff --git a/x.md b/x.md\n--- a/x.md\n+++ b/x.md\n@@ -1,0 +10,2 @@\n+one\n+two\n@@ -5 +20 @@\n-old\n+three\n"
            "diff --git a/y.md b/y.md\n--- /dev/null\n+++ b/y with space.md\t\n@@ -0,0 +1 @@\n+only\n")
    assert ls.parse_added(diff) == [("x.md", 10, "one"), ("x.md", 11, "two"), ("x.md", 20, "three"),
                                    ("y with space.md", 1, "only")]
    assert ls.parse_added("diff --git a/g b/g\n--- a/g\n+++ /dev/null\n@@ -1 +0,0 @@\n-gone\n") == []


def _git(root, *args):
    done = subprocess.run(["git", "-C", root, "-c", "commit.gpgsign=false", *args], capture_output=True, text=True)
    assert done.returncode == 0, done.stderr
    return done


def _run(root, *args):
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        code = ls.main(["--root", root, *args])
    return code, out.getvalue()


def _scratch_repo_with_gate(d):
    """A scratch repo holding the real gate files, with the hook activated. Returns the repo dir."""
    _git(d, "init", "-q")
    _git(d, "config", "user.email", "t@example.com")
    _git(d, "config", "user.name", "t")
    os.makedirs(os.path.join(d, "tools"))
    shutil.copy(os.path.join(REPO_ROOT, "tools", "leak_scan.py"), os.path.join(d, "tools", "leak_scan.py"))
    os.makedirs(os.path.join(d, ".githooks"))
    hook = os.path.join(d, ".githooks", "pre-commit")
    shutil.copy(os.path.join(REPO_ROOT, ".githooks", "pre-commit"), hook)
    os.chmod(hook, 0o755)
    # NOTE: the hook is activated with `-c core.hooksPath=.githooks` on the
    # commit commands below, not with a persistent `git config core.hooksPath`:
    # this VM's git wrapper (hatch-git) rewrites .git/config on every
    # invocation and drops keys it did not write itself, so the persistent
    # setting does not survive here (verified 6 Dec 2026: the key lands in
    # .git/config.untrusted.*). The `-c` form exercises the identical tracked
    # hook file through the identical git machinery; on a normal git the
    # documented one-time `git config core.hooksPath .githooks` persists.
    return d


def _git_commit(root, *args):
    done = subprocess.run(["git", "-C", root, "-c", "commit.gpgsign=false", "-c", "core.hooksPath=.githooks",
                           "commit", *args], capture_output=True, text=True)
    return done


def test_end_to_end_staged_scan_in_a_scratch_repo():
    with tempfile.TemporaryDirectory() as d:
        _git(d, "init", "-q")
        _git(d, "config", "user.email", "t@example.com")
        _git(d, "config", "user.name", "t")
        with open(os.path.join(d, "clean.md"), "w", encoding="utf-8") as fh:
            fh.write("nothing private here\n")
        _git(d, "add", "clean.md")
        code, out = _run(d, "--staged")
        assert code == 0 and "clean" in out, out
        _git(d, "commit", "-q", "-m", "scratch base")                              # --worktree needs a HEAD to diff against

        with open(os.path.join(d, "leaky.md"), "w", encoding="utf-8") as fh:
            fh.write("line one\n" + CRED + "\n" + ABS_USER + "\n" + REAL_EMAIL + "\n")
        _git(d, "add", "leaky.md")
        code, out = _run(d, "--staged")
        assert code == 1 and "BLOCK" in out, out
        for secret in (CRED, ABS_USER, REAL_EMAIL, "someone", "Users", "hunter2hunter2"):
            assert secret not in out, "the report must never print a matched string"
        assert "leaky.md:2" in out and "leaky.md:3" in out and "leaky.md:4" in out

        # JSON mode is counts and locations only
        code, out = _run(d, "--staged", "--json")
        assert code == 1 and "hunter2hunter2" not in out and '"total": 3' in out, out

        # an unstaged leak is outside --staged
        with open(os.path.join(d, "later.md"), "w", encoding="utf-8") as fh:
            fh.write(CRED + "\n")
        _git(d, "reset", "-q", "leaky.md")
        code, out = _run(d, "--staged", "--no-untracked")
        assert code == 0, out
        code, out = _run(d, "--no-untracked", "--worktree")
        assert code == 0, out                                                      # untracked files are not in a diff
        code, out = _run(d, "--untracked")
        assert code == 1 and "credential assignment" in out, out


def test_end_to_end_hook_blocks_leaky_commit():
    """The seeded fake secret must fail BOTH the hook and a direct scan run."""
    with tempfile.TemporaryDirectory() as d:
        _scratch_repo_with_gate(d)
        with open(os.path.join(d, "clean.md"), "w", encoding="utf-8") as fh:
            fh.write("nothing private here\n")
        _git(d, "add", "clean.md")
        done = _git_commit(d, "-q", "-m", "clean base")                            # the hook runs and passes here
        assert done.returncode == 0, done.stdout + done.stderr

        with open(os.path.join(d, "leaky.md"), "w", encoding="utf-8") as fh:
            fh.write("line one\n" + STORE_PW + "\n")
        _git(d, "add", "leaky.md")
        # Direct scan run first: the seeded secret must fail it.
        code, out = _run(d, "--staged")
        assert code == 1 and "BLOCK" in out and "credential assignment" in out, out
        assert "synthetic-store-pass" not in out, "the report must never print a matched string"
        # Then the hook: the commit itself must be refused.
        done = _git_commit(d, "-m", "leaky")
        assert done.returncode != 0, done.stdout + done.stderr
        count = _git(d, "rev-list", "--count", "HEAD").stdout.strip()
        assert count == "1", "the leaky commit must not exist"
        assert "synthetic-store-pass" not in done.stdout + done.stderr


def test_end_to_end_names_file_and_forbidden_path():
    with tempfile.TemporaryDirectory() as d:
        _git(d, "init", "-q")
        names = os.path.join(d, "names.txt")
        with open(names, "w", encoding="utf-8") as fh:
            fh.write(NAME + "\n")
        os.makedirs(os.path.join(d, "android"))
        with open(os.path.join(d, "android", "key.properties"), "w", encoding="utf-8") as fh:
            fh.write("hello " + NAME + "\n")
        _git(d, "add", "-f", os.path.join("android", "key.properties"))
        code, out = _run(d, "--staged", "--names-file", names)
        assert code == 1 and NAME not in out and "forbidden path" in out and "full real-name" in out, out


def test_scan_that_cannot_run_exits_two():
    with tempfile.TemporaryDirectory() as d:
        err = io.StringIO()
        with contextlib.redirect_stderr(err):
            code, _ = _run(os.path.join(d, "does-not-exist"), "--staged")
        assert code == 2 and "could not run" in err.getvalue()


def test_repo_ignores_the_local_names_cache():
    with open(os.path.join(REPO_ROOT, ".gitignore"), encoding="utf-8") as fh:
        rules = [line.strip() for line in fh]
    assert "tools/.cache/" in rules


def main():
    tests = [(n, f) for n, f in sorted(globals().items()) if n.startswith("test_") and callable(f)]
    failed = 0
    for name, fn in tests:
        try:
            fn()
            print("  ok   - " + name)
        except AssertionError as exc:
            failed += 1
            print("  FAIL - %s: %s" % (name, str(exc).splitlines()[0] if str(exc) else "assertion"))
        except Exception as exc:  # noqa: BLE001 - report any harness error as a failure
            failed += 1
            print("  FAIL - %s: %s" % (name, type(exc).__name__))
    print("%d passed, %d failed" % (len(tests) - failed, failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())

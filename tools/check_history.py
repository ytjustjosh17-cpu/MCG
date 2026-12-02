#!/usr/bin/env python3
"""R16: nothing private or secret may enter git history.

check_rules.py checks the files as they are now. This checks the commits
themselves, because a pushed commit stays public even after a later commit
removes what it added:

- the author and committer email of each commit must be a no-reply one;
- the commit message and every added line must hold no private word (the
  untracked .git/sol-private.txt list), no email address (except no-reply
  ones), no phone number and no key, token or password;
- no file of a forbidden kind is ever added (signing keys, key files, .env,
  builds, override.cfg);
- no branch or tag name holds a private word, an email or a phone number
  (names are public once pushed too).

The patterns are shared with R12, R13 and R17 (private_words.py). The
checker files themselves spell out key patterns, so only the key rules skip
them; their words, emails and phone numbers are checked like any file.

Usage:
  python3 tools/check_history.py            commits not yet on any remote
  python3 tools/check_history.py A..B       a range (the pre-push hook)
  python3 tools/check_history.py --all      the whole history (CI)

Exit code 1 lists each problem with its commit; private words are never
printed, only which list line matched.
"""
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import private_words as pw  # noqa: E402

FORBIDDEN_PATH = re.compile(r"(?i)(\.keystore|\.jks|\.p12|\.pfx|\.pem|\.key|\.env|\.exe|\.pck|\.apk|/override\.cfg|^override\.cfg|sol-private\.txt|github_secrets)$")
# The checkers spell out key patterns on purpose: only the key rules skip
# them. Private words, emails and phone numbers are checked there too.
SELF = ("tools/check_rules.py", "tools/check_history.py", "tools/check_release.py", "tools/private_words.py")


def git(*args):
    return subprocess.run(["git", "-C", ROOT] + list(args), capture_output=True, text=True, errors="replace").stdout


def scan_text(text, words, where, out, keys=True):
    for i, rx in enumerate(words, 1):
        if rx.search(text):
            out.append("%s: private word (line %d of sol-private.txt)" % (where, i))
    if keys:
        for rx, what in pw.TEXT_SECRET_RES:
            if rx.search(text):
                out.append("%s: %s" % (where, what))
    for e in pw.EMAIL_RE.findall(text):
        if not pw.email_ok(e) and not e.lower().endswith((".png", ".gd", ".md")):
            out.append("%s: email address %s" % (where, e))
    for rx in pw.PHONE_RES:
        if rx.search(text):
            out.append("%s: phone number" % where)


def ref_names(rng):
    """Branch and tag names are public once pushed, like commits. The
    pre-push hook passes the names being pushed (SOL_PUSH_REFS); otherwise
    every local and remote branch and tag is checked."""
    names = os.environ.get("SOL_PUSH_REFS", "").split()
    if not names:
        names = git("for-each-ref", "--format=%(refname)", "refs/heads", "refs/tags", "refs/remotes").split()
    out = []
    for n in names:
        for p in ("refs/heads/", "refs/tags/", "refs/remotes/origin/", "refs/remotes/"):
            if n.startswith(p):
                n = n[len(p):]
                break
        if n and n != "HEAD":
            out.append(n)
    return sorted(set(out))


def commits(rng):
    if rng == "--all":
        args = ["--all"]
    elif rng:
        args = [rng]
    else:
        args = ["HEAD", "--not", "--remotes"]
    return [c for c in git("rev-list", *args).split() if c]


def main():
    rng = sys.argv[1] if len(sys.argv) > 1 else ""
    words = [pw.word_re(w) for w in pw.load(ROOT)]
    out = []
    for name in ref_names(rng):
        scan_text(name, words, "a branch or tag name", out, keys=False)
    shas = commits(rng)
    for sha in shas:
        short = sha[:8]
        meta = git("show", "-s", "--format=%an%x00%ae%x00%cn%x00%ce%x00%B", sha).split("\x00")
        if len(meta) >= 5:
            an, ae, cn, ce, msg = meta[:5]
            for who, e in (("author", ae), ("committer", ce)):
                if not pw.email_ok(e):
                    out.append("%s: %s email is not a no-reply address (set GitHub's 'Keep my email private')" % (short, who))
            scan_text(an + "\n" + cn + "\n" + msg, words, short + " message", out)
        for line in git("show", "--format=", "--name-status", "--no-renames", sha).splitlines():
            parts = line.split("\t")
            if len(parts) >= 2 and parts[0] in ("A", "M") and FORBIDDEN_PATH.search(parts[-1]):
                out.append("%s: forbidden file %s" % (short, parts[-1]))
        cur = ""
        added = []
        for line in git("show", "--format=", "-U0", "--no-color", "--no-renames", sha).splitlines():
            if line.startswith("+++ "):
                cur = line[6:] if line.startswith("+++ b/") else ""
            elif line.startswith("+") and not line.startswith("+++") and cur:
                added.append((cur, line[1:]))
        for path, text in added:
            scan_text(text, words, "%s %s" % (short, path), out, keys=path not in SELF)
    seen = set()
    uniq = [o for o in out if not (o in seen or seen.add(o))]
    if uniq:
        print("R16 history check failed (%d problem(s) in %d commit(s) checked):" % (len(uniq), len(shas)))
        for o in uniq[:200]:
            print("  " + o)
        print("A pushed commit stays public. Fix it before pushing (amend or rebase), never after.")
        return 1
    print("History check passes (R16): %d commit(s) and the branch and tag names, no private details, secrets or key files." % len(shas))
    return 0


if __name__ == "__main__":
    sys.exit(main())

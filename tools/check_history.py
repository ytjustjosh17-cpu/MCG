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
  builds, override.cfg).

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

NOREPLY = ("noreply@anthropic.com", "@users.noreply.github.com", "noreply@github.com", "@example.com", "@example.org")
SECRET_RES = [
    (re.compile(r"-----BEGIN [A-Z ]*PRIVATE KEY-----"), "private key"),
    (re.compile(r"\bgh[pousr]_[A-Za-z0-9]{30,}"), "GitHub token"),
    (re.compile(r"\bgithub_pat_[A-Za-z0-9_]{30,}"), "GitHub token"),
    (re.compile(r"\bAKIA[0-9A-Z]{16}\b"), "AWS key"),
    (re.compile(r"\bAIza[0-9A-Za-z_-]{35}\b"), "Google key"),
    (re.compile(r"\bxox[abprs]-[A-Za-z0-9-]{10,}"), "Slack token"),
    (re.compile(r"\bsk-(ant-)?[A-Za-z0-9_-]{24,}"), "API key"),
    (re.compile(r"(?i)\b(password|passwd|secret|api_?key|token)\s*[:=]\s*[\"'][^\"'\s$]{8,}[\"']"), "password or key in text"),
    (re.compile(r"[A-Za-z0-9+/]{400,}={0,2}"), "long base64 blob (a key or keystore?)"),
]
EMAIL_RE = re.compile(r"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}")
PHONE_RES = [
    re.compile(r"(?<![\w.])(\+44\s?7\d{3}|07\d{3})\s?\d{3}\s?\d{3}(?!\d)"),   # UK mobile
    re.compile(r"(?<![\w.+])\+[1-9]\d{1,2}[\s-]?\d{3,4}[\s-]?\d{3,4}[\s-]?\d{2,4}(?![\w.])"),   # international
]
FORBIDDEN_PATH = re.compile(r"(?i)(\.keystore|\.jks|\.p12|\.pfx|\.pem|\.key|\.env|\.exe|\.pck|\.apk|/override\.cfg|^override\.cfg|sol-private\.txt|github_secrets)$")
# Patterns that name these things on purpose (the rules themselves).
SELF = ("tools/check_rules.py", "tools/check_history.py")


def git(*args):
    return subprocess.run(["git", "-C", ROOT] + list(args), capture_output=True, text=True, errors="replace").stdout


def private_words():
    common = git("rev-parse", "--git-common-dir").strip() or ".git"
    if not os.path.isabs(common):
        common = os.path.join(ROOT, common)
    p = os.path.join(common, "sol-private.txt")
    if not os.path.exists(p):
        return []
    return [w.strip().lower() for w in open(p, encoding="utf-8").read().split("\n") if w.strip() and not w.startswith("#")]


def word_res(words):
    return [re.compile(r"(?i)(?<![A-Za-z0-9_])" + re.escape(w) + r"(?![A-Za-z0-9_])") for w in words]


def email_ok(e):
    e = e.lower()
    return any(e.endswith(n) or e == n.lstrip("@") for n in NOREPLY)


def scan_text(text, words, where, out):
    for i, rx in enumerate(words, 1):
        if rx.search(text):
            out.append("%s: private word (line %d of sol-private.txt)" % (where, i))
    for rx, what in SECRET_RES:
        if rx.search(text):
            out.append("%s: %s" % (where, what))
    for e in EMAIL_RE.findall(text):
        if not email_ok(e) and not e.lower().endswith((".png", ".gd", ".md")):
            out.append("%s: email address %s" % (where, e))
    for rx in PHONE_RES:
        if rx.search(text):
            out.append("%s: phone number" % where)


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
    words = word_res(private_words())
    out = []
    shas = commits(rng)
    for sha in shas:
        short = sha[:8]
        meta = git("show", "-s", "--format=%an%x00%ae%x00%cn%x00%ce%x00%B", sha).split("\x00")
        if len(meta) >= 5:
            an, ae, cn, ce, msg = meta[:5]
            for who, e in (("author", ae), ("committer", ce)):
                if not email_ok(e):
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
            elif line.startswith("+") and not line.startswith("+++") and cur and cur not in SELF:
                added.append((cur, line[1:]))
        for path, text in added:
            scan_text(text, words, "%s %s" % (short, path), out)
    seen = set()
    uniq = [o for o in out if not (o in seen or seen.add(o))]
    if uniq:
        print("R16 history check failed (%d problem(s) in %d commit(s) checked):" % (len(uniq), len(shas)))
        for o in uniq[:200]:
            print("  " + o)
        print("A pushed commit stays public. Fix it before pushing (amend or rebase), never after.")
        return 1
    print("History check passes (R16): %d commit(s), no private details, secrets or key files." % len(shas))
    return 0


if __name__ == "__main__":
    sys.exit(main())

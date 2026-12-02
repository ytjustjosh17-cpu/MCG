"""Where the private word list comes from (R13, R16, R17).

The words (owner's name, email, business ...) are never written into the
repo. They come from, in this order:
  1. the SOL_PRIVATE_WORDS environment variable (one per line, or commas):
     the GitHub repo Secret in CI, the cloud environment in a session;
  2. the untracked file sol-private.txt in git's common dir (.git/).

If SOL_REQUIRE_WORDS=1 (the git hooks and the release job set it) and no
list is found, the caller stops: a check without the list would quietly let
a name through, which is how one got pushed before.
"""
import os
import re
import subprocess
import sys


def _common_dir(root):
    try:
        out = subprocess.run(["git", "-C", root, "rev-parse", "--git-common-dir"],
                             capture_output=True, text=True, timeout=10)
        d = out.stdout.strip()
        if out.returncode == 0 and d:
            return d if os.path.isabs(d) else os.path.join(root, d)
    except Exception:
        pass
    return os.path.join(root, ".git")


def load(root):
    words = []
    env = os.environ.get("SOL_PRIVATE_WORDS", "")
    for part in env.replace(",", "\n").split("\n"):
        if part.strip() and not part.strip().startswith("#"):
            words.append(part.strip().lower())
    p = os.path.join(_common_dir(root), "sol-private.txt")
    if os.path.exists(p):
        for line in open(p, encoding="utf-8").read().split("\n"):
            if line.strip() and not line.startswith("#"):
                words.append(line.strip().lower())
    seen = set()
    words = [w for w in words if not (w in seen or seen.add(w))]
    if not words and os.environ.get("SOL_REQUIRE_WORDS") == "1":
        print("STOP: the private word list is missing, so names and emails can't be checked.")
        print("Set SOL_PRIVATE_WORDS (repo Secret / cloud environment) or write .git/sol-private.txt")
        print("(one word per line: names, emails, business). Nothing was pushed or published.")
        sys.exit(1)
    return words


# ---- shared patterns (R12, R13, R16, R17 all use these) ----------------------

# Keys, tokens and passwords. The last two are only for text in git (R12,
# R16): a built app holds long base64 runs and password words by nature.
SECRET_RES = [
    (re.compile(r"-----BEGIN [A-Z ]*PRIVATE KEY-----"), "private key"),
    (re.compile(r"\bgh[pousr]_[A-Za-z0-9]{30,}"), "GitHub token"),
    (re.compile(r"\bgithub_pat_[A-Za-z0-9_]{30,}"), "GitHub token"),
    (re.compile(r"\bAKIA[0-9A-Z]{16}\b"), "AWS key"),
    (re.compile(r"\bAIza[0-9A-Za-z_-]{35}\b"), "Google key"),
    (re.compile(r"\bxox[abprs]-[A-Za-z0-9-]{10,}"), "Slack token"),
    (re.compile(r"\bsk-(ant-)?[A-Za-z0-9_-]{24,}"), "API key"),
]
TEXT_SECRET_RES = SECRET_RES + [
    (re.compile(r"(?i)\b(password|passwd|secret|api_?key|token)\s*[:=]\s*[\"'][^\"'\s$]{8,}[\"']"), "password or key in text"),
    (re.compile(r"[A-Za-z0-9+/]{400,}={0,2}"), "long base64 blob (a key or keystore?)"),
]
EMAIL_RE = re.compile(r"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}")
EMAIL_OK = ("noreply@anthropic.com", "@users.noreply.github.com", "noreply@github.com", "@example.com", "@example.org")
PHONE_RES = [
    re.compile(r"(?<![\w.])(\+44\s?7\d{3}|07\d{3})\s?\d{3}\s?\d{3}(?!\d)"),   # UK mobile
    re.compile(r"(?<![\w.+])\+[1-9]\d{1,2}[\s-]?\d{3,4}[\s-]?\d{3,4}[\s-]?\d{2,4}(?![\w.])"),   # international, with a +
]


def email_ok(e):
    e = e.lower()
    return any(e.endswith(n) or e == n.lstrip("@") for n in EMAIL_OK)


def word_re(w):
    """One private word as a whole word, any case. Letters and digits join a
    word; anything else (an underscore, a dot, a dash) ends it, so "sam_x" and
    "x-sam" hit but "samuel" doesn't. R13, R16 and R17 all use this."""
    return re.compile(r"(?i)(?<![A-Za-z0-9])" + re.escape(w) + r"(?![A-Za-z0-9])")

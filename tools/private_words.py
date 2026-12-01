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

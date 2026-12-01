#!/usr/bin/env python3
"""R17: scan the finished files before they are published.

  python3 tools/check_release.py out/Sol.apk out/Sol.exe notes.md

Looks inside every file (the APK is opened as a zip) for a private word
(see private_words.py), an email address, a phone number or a key. The
release job runs it with SOL_REQUIRE_WORDS=1, so without the word list
nothing is published.

The Godot engine carries its own credits and licence texts (contributors'
names, a few licence emails). Those known strings are listed in
tools/release_allow.txt as SHA-256 hashes of the text around each match,
with the matched word blanked, so the list itself names nobody. A new hit
stops the release until a person has looked at it:
  python3 tools/check_release.py --show-new <files>   prints the new hits'
  hashes and their surrounding text (the word blanked) to review.
"""
import hashlib
import os
import re
import sys
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import private_words  # noqa: E402

ALLOW = os.path.join(HERE, "release_allow.txt")
EMAIL_RE = re.compile(rb"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}")
NOREPLY = (b"noreply@anthropic.com", b"users.noreply.github.com", b"noreply@github.com", b"@example.com", b"@example.org")
SECRET_RES = [
    (re.compile(rb"-----BEGIN [A-Z ]*PRIVATE KEY-----\s*[A-Za-z0-9+/=\s]{64,}"), "private key"),  # header plus key data (the engine holds bare headers)
    (re.compile(rb"\bgh[pousr]_[A-Za-z0-9]{30,}"), "GitHub token"),
    (re.compile(rb"\bgithub_pat_[A-Za-z0-9_]{30,}"), "GitHub token"),
    (re.compile(rb"\bAKIA[0-9A-Z]{16}\b"), "AWS key"),
    (re.compile(rb"\bsk-(ant-)?[A-Za-z0-9_-]{24,}"), "API key"),
    (re.compile(rb"SOL_KEYSTORE"), "signing key name"),
]
PHONE_RE = re.compile(rb"(?<![\w.])(\+44\s?7\d{3}|07\d{3})\s?\d{3}\s?\d{3}(?!\d)")


def blobs(paths):
    for p in paths:
        if p.lower().endswith(".apk") or zipfile.is_zipfile(p) and p.lower().endswith(".zip"):
            with zipfile.ZipFile(p) as z:
                for n in z.namelist():
                    yield "%s!%s" % (os.path.basename(p), n), z.read(n)
        else:
            yield os.path.basename(p), open(p, "rb").read()


def context(b, s, e, word=None):
    # The NUL/newline-bounded string holding the match, word blanked.
    a = max(b.rfind(b"\x00", 0, s), b.rfind(b"\n", 0, s)) + 1
    z = len(b)
    for sep in (b"\x00", b"\n"):
        k = b.find(sep, e)
        if k != -1:
            z = min(z, k)
    a, z = max(a, s - 80), min(z, e + 80)
    t = b[a:z]
    if word:
        t = re.sub(rb"(?i)" + re.escape(word), b"<WORD>", t)
    return t


def h(kind, t):
    return hashlib.sha256(kind.encode() + b":" + t).hexdigest()


def main(argv):
    show = "--show-new" in argv
    paths = [a for a in argv if not a.startswith("--")]
    if not paths:
        print(__doc__)
        return 2
    words = private_words.load(ROOT)
    word_rx = [(w.encode(), re.compile(rb"(?i)(?<![A-Za-z0-9_])" + re.escape(w.encode()) + rb"(?![A-Za-z0-9_])")) for w in words]
    allow = set()
    if os.path.exists(ALLOW):
        allow = {l.split()[0] for l in open(ALLOW) if l.strip() and not l.startswith("#")}
    new = []
    n = 0
    for name, b in blobs(paths):
        n += 1
        for i, (w, rx) in enumerate(word_rx, 1):
            for m in rx.finditer(b):
                t = context(b, m.start(), m.end(), w)
                k = h("word", t)
                if k not in allow:
                    new.append((name, "private word (line %d of the list)" % i, k, t))
        for m in EMAIL_RE.finditer(b):
            e = m.group().lower()
            if any(e.endswith(x) or e == x.lstrip(b"@") for x in NOREPLY):
                continue
            k = h("email", m.group())
            if k not in allow:
                new.append((name, "email address", k, None))
        for rx, what in SECRET_RES:
            if rx.search(b):
                new.append((name, what, None, None))
        if PHONE_RE.search(b):
            for m in PHONE_RE.finditer(b):
                k = h("phone", context(b, m.start(), m.end()))
                if k not in allow:
                    new.append((name, "phone number", k, None))
    seen = set()
    new = [x for x in new if not ((x[0], x[2], x[1]) in seen or seen.add((x[0], x[2], x[1])))]
    if new:
        print("R17 release check failed: %d thing(s) in the files to publish:" % len(new))
        for name, what, k, t in new[:100]:
            print("  %s: %s%s" % (name, what, (" [" + k + "]") if k else ""))
            if show and t is not None:
                print("      " + repr(t))
        print("Nothing was published. If a hit is engine text (not yours), review it with --show-new")
        print("and add its hash to tools/release_allow.txt.")
        return 1
    print("Release check passes (R17): %d file(s) scanned, %d private word(s) checked." % (n, len(words)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

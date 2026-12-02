#!/usr/bin/env python3
"""R17: scan the finished files before they are published.

  python3 tools/check_release.py out/Sol.apk out/Sol.exe notes.md

Looks inside every file for a private word (see private_words.py), an email
address, a phone number or a key. The release job runs it with
SOL_REQUIRE_WORDS=1, so without the word list nothing is published.

What it reads:
- every file inside Sol.apk (opened as a zip), Sol.exe whole, the notes;
- the APK Signing Block (the v2/v3 signature and its certificate, which
  sits outside the zip's files);
- text stored as UTF-16 (Windows keeps the exe's file details that way),
  as well as plain 8-bit text.
What it can't read: game scripts are packed as compressed tokens (.gdc,
script_export_mode=2) and other compressed data. Those come from the files
in git, which R13 and R16 already check on every commit and push.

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
PHONE_RES = [re.compile(rx.pattern.encode()) for rx in private_words.PHONE_RES]   # UK mobile and international


UTF16_RE = re.compile(rb"(?:[\x20-\x7e]\x00){4,}")


def signing_block(raw):
    """The APK Signing Block: the bytes between the last file and the zip's
    central directory, marked "APK Sig Block 42". Empty when there is none."""
    import struct
    eocd = raw.rfind(b"PK\x05\x06", max(0, len(raw) - 65557))
    if eocd < 0 or eocd + 20 > len(raw):
        return b""
    cd = struct.unpack("<I", raw[eocd + 16:eocd + 20])[0]
    if cd < 24 or raw[cd - 16:cd] != b"APK Sig Block 42":
        return b""
    size = struct.unpack("<Q", raw[cd - 24:cd - 16])[0]
    start = cd - size - 8
    return raw[start:cd] if 0 <= start < cd else b""


def utf16(b):
    """Text stored as UTF-16 (little-endian), as plain bytes, one run a line."""
    return b"\n".join(m.group().replace(b"\x00", b"") for m in UTF16_RE.finditer(b))


def blobs(paths):
    for p in paths:
        base = os.path.basename(p)
        if p.lower().endswith(".apk") or zipfile.is_zipfile(p) and p.lower().endswith(".zip"):
            with zipfile.ZipFile(p) as z:
                for n in z.namelist():
                    yield "%s!%s" % (base, n), z.read(n)
            if p.lower().endswith(".apk"):
                yield "%s!(signing block)" % base, signing_block(open(p, "rb").read())
        else:
            yield base, open(p, "rb").read()


def with_utf16(items):
    for name, b in items:
        yield name, b
        u = utf16(b)
        if u:
            yield name + " (UTF-16)", u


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
    # The same whole-word rule as R13 and R16 (private_words.word_re), on bytes.
    word_rx = [(w.encode(), re.compile(rb"(?i)(?<![A-Za-z0-9])" + re.escape(w.encode()) + rb"(?![A-Za-z0-9])")) for w in words]
    allow = set()
    if os.path.exists(ALLOW):
        allow = {l.split()[0] for l in open(ALLOW) if l.strip() and not l.startswith("#")}
    new = []
    n = 0
    for name, b in with_utf16(blobs(paths)):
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
        for rx in PHONE_RES:
            for m in rx.finditer(b):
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

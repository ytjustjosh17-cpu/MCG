#!/usr/bin/env python3
"""Project rules for Sol. Run before every commit; CI runs it on every push.

    python3 tools/check_rules.py

Each rule has an id (R1, R2 ...) that matches CLAUDE.md. Exit code 1 if any
rule is broken, with the file and line. Keep rules cheap and certain: a rule
that cries wolf gets ignored.
"""
import glob
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME = os.path.join(ROOT, "game")
SCRIPTS = sorted(glob.glob(os.path.join(GAME, "scripts", "*.gd")))
TESTS = sorted(glob.glob(os.path.join(GAME, "tests", "*.gd")))
DOCS = [os.path.join(ROOT, p) for p in ("README.md", "LICENSE", "CLAUDE.md")] + sorted(
    glob.glob(os.path.join(ROOT, "docs", "*.md")))

problems = []


def fail(rule, path, line, msg):
    rel = os.path.relpath(path, ROOT) if path else "-"
    problems.append(f"{rule}  {rel}:{line}  {msg}")


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def strings_in(line):
    return re.findall(r'"((?:[^"\\]|\\.)*)"', line)


def code_part(line):
    """The line without a trailing # comment (ignores # inside strings)."""
    out, q = [], False
    for ch in line:
        if ch == '"':
            q = not q
        if ch == "#" and not q:
            break
        out.append(ch)
    return "".join(out)


def tracked_files():
    try:
        out = subprocess.run(["git", "ls-files"], cwd=ROOT, capture_output=True, text=True, check=True)
        return out.stdout.splitlines()
    except Exception:
        return []


# R1  Colours come from UI tokens (ui.gd). No hex colours anywhere else.
for p in SCRIPTS:
    if p.endswith("/ui.gd"):
        continue
    for i, l in enumerate(read(p).split("\n"), 1):
        if 'Color("#' in code_part(l):
            fail("R1", p, i, "hex colour outside ui.gd; add a token to UI instead")

# R2  Every ScrollContainer ignores small finger wobble (else taps on phones fail).
for p in SCRIPTS:
    lines = read(p).split("\n")
    for i, l in enumerate(lines):
        m = re.search(r"(\w[\w\.]*)\s*:?=\s*ScrollContainer\.new\(\)", l)
        if m and not any("scroll_deadzone" in x for x in lines[i:i + 4]):
            fail("R2", p, i + 1, f"{m.group(1)} needs scroll_deadzone (see page.gd)")

# R3  Sliding or scaling animations respect Reduce motion: Motion.d(...) or a
#     function that already returns early when Motion.reduced().
for p in SCRIPTS:
    if p.endswith("/motion.gd"):
        continue
    for i, l in enumerate(read(p).split("\n"), 1):
        if re.search(r'tween_property\([^,]+,\s*"(position|scale)', l) and "Motion.d(" not in l and "reduced-checked" not in l:
            fail("R3", p, i, "position/scale tween without Motion.d(); wrap the duration")

# R4  No em dashes and no hidden Unicode in anything a person reads.
HIDDEN = re.compile("[​‌‍⁠﻿    ­‪-‮⁦-⁩]")
for p in SCRIPTS:
    for i, l in enumerate(read(p).split("\n"), 1):
        for s in strings_in(code_part(l)):
            if "—" in s:
                fail("R4", p, i, "em dash in player-facing text")
for p in SCRIPTS + DOCS:
    if not os.path.exists(p):
        continue
    for i, l in enumerate(read(p).split("\n"), 1):
        if HIDDEN.search(l):
            fail("R4", p, i, "hidden Unicode character")
for p in DOCS:
    if os.path.exists(p):
        for i, l in enumerate(read(p).split("\n"), 1):
            if "—" in l:
                fail("R4", p, i, "em dash in docs")

# R5  Licensing: Fontshare fonts (Switzer, Tanker) must never be in the repo;
#     only the OFL Inter files are allowed as font files.
for f in tracked_files():
    low = f.lower()
    if low.endswith((".ttf", ".otf", ".woff", ".woff2")) and not re.search(r"assets/fonts/inter-", low):
        fail("R5", os.path.join(ROOT, f), 0, "font file in git; Fontshare fonts are downloaded at build time")
    if "/fonts/ext/" in low:
        fail("R5", os.path.join(ROOT, f), 0, "fonts/ext is build-time only")

# R6  The app identity never changes (or every install loses its save).
ep = read(os.path.join(GAME, "export_presets.cfg"))
if 'package/unique_name="com.redsunholdings.game"' not in ep:
    fail("R6", os.path.join(GAME, "export_presets.cfg"), 0, "package name changed; installs would not update")

# R7  Saves: every field written by to_dict() is read back in load_game(),
#     and SAVE_VERSION has a matching step in _migrate().
gs_path = os.path.join(GAME, "scripts", "game_state.gd")
gs = read(gs_path)
m = re.search(r"func to_dict\(\).*?return \{(.*?)\n\t\}", gs, re.S)
if m:
    keys = set(re.findall(r'"(\w+)":', m.group(1)))
    load = gs[gs.index("func load_game()"):]
    load = load[: load.index("\nfunc ", 10)]
    for k in sorted(keys - {"version", "saved_at"}):
        if f'd.get("{k}"' not in load and f'd["{k}"]' not in load and f'_field(d, "{k}"' not in load:
            fail("R7", gs_path, 0, f'save field "{k}" is never loaded')
else:
    fail("R7", gs_path, 0, "could not find to_dict()")
v = re.search(r"const SAVE_VERSION := (\d+)", gs)
if v and f"if v < {v.group(1)}:" not in gs:
    fail("R7", gs_path, 0, f"SAVE_VERSION {v.group(1)} has no 'if v < {v.group(1)}:' step in _migrate")

# R8  No throwaway files in git (agent scripts, debug scripts, overrides, keys,
#     built games: Sol.exe and its .pck).
for f in tracked_files():
    base = os.path.basename(f)
    if base.startswith(("_agent", "_dbg", "_bench", "_touch", "_stress", "_ld", "_mk")) or base == "override.cfg":
        fail("R8", os.path.join(ROOT, f), 0, "throwaway file is tracked")
    if f.lower().endswith((".keystore", ".jks", ".p12", ".pfx", ".pem", ".key", ".env")) or os.path.basename(f) in ("sol-private.txt", "github_secrets.txt"):
        fail("R8", os.path.join(ROOT, f), 0, "signing key in git (it lives in the repo Secrets)")
    if f.lower().endswith((".exe", ".pck")):
        fail("R8", os.path.join(ROOT, f), 0, "a built game in git (Sol.exe is built by CI and published, never committed)")

# R9  No leftover debug prints in game code (use GameLog instead).
for p in SCRIPTS:
    if p.endswith("/game_log.gd"):
        continue
    for i, l in enumerate(read(p).split("\n"), 1):
        if re.match(r"\s*print(_debug)?\(", l):
            fail("R9", p, i, "print() in game code; use GameLog.info()")

# R10 Every page that is pushed has a way back (super(title, true)).
for p in SCRIPTS:
    s = read(p)
    if re.search(r"^extends Page", s, re.M) and re.search(r'super\("[^"]*"\)', s):
        # Tabs (Invest, Items, ...) have no back button on purpose; they are listed here.
        if os.path.basename(p) not in ("invest_page.gd", "items_page.gd", "profile_page.gd", "business_page.gd"):
            fail("R10", p, 0, "pushed page without a back button; use super(title, true)")

# R11 Tests exist for each test suite CI runs.
for t in ("smoke_test.gd", "stress_test.gd", "scroll_test.gd", "pacing_sim.gd", "market_test.gd", "casino_test.gd", "slots_ui_test.gd", "tables_ui_test.gd", "casino12_test.gd", "fit_test.gd", "forge_test.gd", "forge_ui_test.gd", "landscape_test.gd", "bank_ui_test.gd", "devices_test.gd", "desktop_test.gd", "casino_desk_test.gd", "updater_test.gd", "rebirth_test.gd", "fastclick_test.gd"):
    if not os.path.exists(os.path.join(GAME, "tests", t)):
        fail("R11", None, 0, f"missing tests/{t}")

# R12 No secrets in git: private keys, access tokens, passwords or a signing
#     key pasted as text. The real ones live only in the repo Secrets.
# R13 No private details in git: email addresses (except no-reply ones) and
#     phone numbers. Words listed one per line in the untracked file
#     .git/sol-private.txt (your name, email, town ...) are refused too (as
#     whole words, so a public user name that contains one is fine), so
#     they are checked without ever being written into the repo.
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
EMAIL_OK = ("noreply@anthropic.com", "users.noreply.github.com", "noreply@github.com", "@example.com", "@example.org")
PHONE_RE = re.compile(r"(?<![\w.])(\+44\s?7\d{3}|07\d{3})\s?\d{3}\s?\d{3}(?!\d)")
BINARY = (".png", ".jpg", ".jpeg", ".webp", ".ttf", ".otf", ".woff", ".woff2", ".ogg", ".wav", ".mp3",
          ".import", ".svg", ".uid", ".res", ".tres", ".scn", ".jar", ".zip", ".apk", ".keystore", ".jks")
def _git_common_dir():
    # A worktree (or a helper's checkout) has a .git FILE, not a folder: the
    # private word list lives in the main repository's .git, so ask git where
    # that is. Without this, R13 silently skipped its word list in worktrees.
    try:
        import subprocess
        out = subprocess.run(["git", "-C", ROOT, "rev-parse", "--git-common-dir"], capture_output=True, text=True, timeout=10)
        d = out.stdout.strip()
        if out.returncode == 0 and d:
            return d if os.path.isabs(d) else os.path.join(ROOT, d)
    except Exception:
        pass
    return os.path.join(ROOT, ".git")
priv_path = os.path.join(_git_common_dir(), "sol-private.txt")
private_words = []
if os.path.exists(priv_path):
    private_words = [w.strip().lower() for w in read(priv_path).split("\n") if w.strip() and not w.startswith("#")]
for f in tracked_files():
    if f.lower().endswith(BINARY):
        continue
    full = os.path.join(ROOT, f)
    try:
        text = read(full)
    except (UnicodeDecodeError, OSError):
        continue
    for i, l in enumerate(text.split("\n"), 1):
        for rx, what in SECRET_RES:
            if rx.search(l):
                fail("R12", full, i, what)
        for m in EMAIL_RE.findall(l):
            if not any(ok in m for ok in EMAIL_OK):
                fail("R13", full, i, "email address in git")
        if PHONE_RE.search(l):
            fail("R13", full, i, "phone number in git")
        low = l.lower()
        for w in private_words:
            if re.search(r"(?<![a-z0-9])" + re.escape(w) + r"(?![a-z0-9])", low):
                fail("R13", full, i, "a word from .git/sol-private.txt")

# R14 Pages lay out from the shared size classes, not from how the phone is
#     held, and never fix their own content width. Page code (every script but
#     ui_kit.gd and main.gd, which decide the frame) must not read
#     Kit.landscape (use Kit.wide / Kit.cols / AdaptiveCols for columns,
#     Kit.rail for the navigation side), and must not set a width over 400
#     units as a number (custom_minimum_size.x = 600, Vector2(560, ...)): read
#     Kit.column_width() or Kit.sheet_width() instead. Add "# width-ok" to a
#     line that truly needs a fixed width. R14_FAIL = False only warns (-v
#     lists the places), while
#     pages are being moved over; set it to True once they all pass.
#     Desktop exception (the Windows build lays out for a mouse and a big
#     window): fixed widths are allowed in desktop_*.gd files, on lines marked
#     "# desktop-ok", and inside an `if Kit.desktop:` block (or its elif). It
#     never excuses Kit.landscape.
R14_FAIL = True
R14_ALLOW = ("ui_kit.gd", "main.gd")
WIDE_RES = [
    re.compile(r"custom_minimum_size\.x\s*=\s*(\d+(?:\.\d+)?)"),
    re.compile(r"(?:custom_minimum_size|\bsize)\s*=\s*Vector2i?\(\s*(\d+(?:\.\d+)?)\s*,"),
    re.compile(r"\bsize\.x\s*=\s*(\d+(?:\.\d+)?)"),
]
# `if Kit.desktop:` or `elif Kit.desktop and ...:` (never `not` or `or`: those run on phones too).
DESK_IF = re.compile(r"^\s*(?:el)?if\b(?!.*\b(?:not|or)\b).*\bKit\.desktop\b.*:\s*$")


def indent_of(line):
    return len(line) - len(line.lstrip("\t "))


r14 = []
for p in SCRIPTS + sorted(glob.glob(os.path.join(GAME, "scripts", "*", "*.gd"))):
    if os.path.basename(p) in R14_ALLOW:
        continue
    desk_file = os.path.basename(p).startswith("desktop_")
    desk_indent = -1   # inside an `if Kit.desktop:` block opened at this indent
    for i, l in enumerate(read(p).split("\n"), 1):
        code = code_part(l)
        if code.strip():
            if desk_indent >= 0 and indent_of(l) <= desk_indent:
                desk_indent = -1
            m = DESK_IF.match(code)
            if m and desk_indent < 0:
                desk_indent = indent_of(l)
        if re.search(r"\bKit\.landscape\b", code):
            r14.append(("R14", p, i, "Kit.landscape in page code; use Kit.wide / Kit.cols / AdaptiveCols, or Kit.rail"))
        if "width-ok" in l or "desktop-ok" in l or desk_file or desk_indent >= 0:
            continue
        for rx in WIDE_RES:
            for m in rx.finditer(code):
                if float(m.group(1)) > 400:
                    r14.append(("R14", p, i, "fixed width %s; use Kit.column_width() or Kit.sheet_width()" % m.group(1)))
if R14_FAIL:
    for x in r14:
        fail(*x)
elif r14 and "-v" in sys.argv:
    print("R14 warnings (not failing yet, see R14_FAIL):")
    for rule, path, line, msg in r14:
        print(f"  {rule}  {os.path.relpath(path, ROOT)}:{line}  {msg}")

# R15 The Windows save folder never changes once set, or every PC install
#     loses its save (the desktop twin of R6). The folder is
#     %APPDATA%\\<application/config/custom_user_dir_name> when
#     use_custom_user_dir is on, else %APPDATA%\\Godot\\app_userdata\\<config/name>.
#     Feature overrides (custom_user_dir_name.windows=...) count too. Tests
#     set their own folder in an untracked override.cfg, never read here.
R15_DIR = "Sol"
pg_path = os.path.join(GAME, "project.godot")
pg = read(pg_path)
custom = re.findall(r'^config/custom_user_dir_name(\.[\w.]+)?\s*=\s*"([^"]*)"', pg, re.M)
for tag, val in custom:
    if val != R15_DIR:
        fail("R15", pg_path, 0, 'Windows save folder custom_user_dir_name%s is "%s", must stay "%s"' % (tag, val, R15_DIR))
use_custom = re.search(r"^config/use_custom_user_dir(\.[\w.]+)?\s*=\s*true", pg, re.M)
if custom and not use_custom:
    fail("R15", pg_path, 0, "custom_user_dir_name is set but use_custom_user_dir is not on")
# Once there is a Windows build, the folder must be set (Sol's own folder,
# %APPDATA%\\Sol), not left to the Godot default.
if 'platform="Windows Desktop"' in ep and (not custom or not use_custom):
    fail("R15", pg_path, 0, 'the Windows build needs config/custom_user_dir_name="%s" with use_custom_user_dir on (.desktop)' % R15_DIR)
if not use_custom:
    name = re.search(r'^config/name\s*=\s*"([^"]*)"', pg, re.M)
    if not name or name.group(1) != R15_DIR:
        fail("R15", pg_path, 0, 'config/name names the Windows save folder (no custom folder set); it must stay "%s"' % R15_DIR)
if re.search(r"custom_user_dir_name", ep) and not re.search(r'custom_user_dir_name[^\n]*"%s"' % R15_DIR, ep):
    fail("R15", os.path.join(GAME, "export_presets.cfg"), 0, 'an export preset changes the save folder from "%s"' % R15_DIR)

if problems:
    print("Project rules broken:\n")
    for x in problems:
        print("  " + x)
    print(f"\n{len(problems)} problem(s). See CLAUDE.md for what each rule means.")
    sys.exit(1)
print("All project rules pass (R1-R15)" + (f"; R14 warns {len(r14)} times (tools/check_rules.py -v lists them)." if r14 and not R14_FAIL else "."))

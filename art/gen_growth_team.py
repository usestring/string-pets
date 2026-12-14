#!/usr/bin/env python3
"""Hand-drawn 24x28 pixel sprites for the String growth team (8 pets).

Each pet = hand-drawn hair/head rows + a shared hand-drawn chibi face and body,
composed into poses. Shared spec with art-core-team: outline #141824, 2x2 eyes
with top-left white sparkle, foot baseline y=26, row 27 empty.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sprite_common import compile_pet, emit_c_module, render_contact_sheet  # noqa: E402

W, H = 24, 28
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

FACE = [  # cols 6..17 = head box (core-team locked geometry, #6)
    "......osswosswosSo......",  # 7  eyes 2x2 at x9-10 / x13-14, white top-left
    "......ossoossoosSo......",  # 8
    "......osssssssssSo......",  # 9
    "......osssmmmsssSo......",  # 10 3px smile
    ".......osssssssSo.......",  # 11 chin
]

BODY_HALF = [
    "........oooS",  # 12 neck x11-12 + chin outline
    ".....ooottti",  # 13 shoulders
    ".....oTottti",  # 14 arm fill x6
    ".....oTottti",  # 15
    ".....oTottti",  # 16
    ".....oTottti",  # 17
    ".....oTottti",  # 18
    ".....osottti",  # 19 skin hand
    "......oottti",  # 20
    ".......oTTTT",  # 21 hem shadow
    "........oppo",  # 22 legs x9-10
    "........oppo",  # 23
    "........oppo",  # 24
    ".......okkko",  # 25 shoes x8-10
    ".......ooooo",  # 26 baseline
]

ARM_UP = [  # left raised arm, cols 0-7, rows 3-14
    "..ooo...", ".osso...", ".osso...", "..oTo...", "..oTo...", "..oTo...",
    "..oTo...", "..oTo...", "..oTTo..", "...oTTo.", "....oTTo", ".....oo.",
]
ARM_OUT = [".oooooo", "osTTTTT", ".oooooo"]  # left arm held out, rows 13-15

HAIR = {
    "brian": [  # middle part: smooth crown + clean center forehead part w/ soft curtains
        "........................",
        "........................",
        ".......oooooooooo.......",
        "......ohhhHhhHhhho......",
        ".....ohhhhHssHhhhho.....",
        ".....ohhhhhsshhhhho.....",
        ".....ohhhsssssshhho.....",
    ],
    "arya": [  # curly jet-black hair (Ashbin-style curl texture, neater & tighter on sides) + bold dark brows
        ".......oo.oo.oo.........",
        "......ohhhHHhhhoo.......",
        ".....ohhHhhhhHhhho......",
        ".....ohhhhhhhhhhho......",
        ".....ohhhHhhhhhhho......",
        ".....ohhhsssssshho......",
        ".....ohhshhsshhsho......",
    ],
    "yash": [
        "........................",
        "........oo.ooo.oo.......",
        ".......ohhohhhohhoo.....",
        "......ohhhHhhhhHhhho....",
        ".....ohhhhhhhhhhhhhho...",
        ".....ohhhhhhhhhhhhhho...",
        ".....ohshhsssshsshhho...",
    ],
    "laika": [
        "........................",
        "........................",
        ".......oooooooooo.......",
        "......ohhhhHHhhhho......",
        ".....ohhhhHhhhhhhho.....",
        ".....ohhhhhhshhhhho.....",
        ".....ohhhsssssshhho.....",
    ],
    "ashish": [
        "........................",
        ".........ooooo..........",
        ".......oohhhhhoo........",
        "......ohhHHhhhhhoo......",
        ".....ohhhhhhhHhhhho.....",
        ".....ohhhhhhhhhhhho.....",
        ".....ohsssssssssho......",
    ],
    "brenna": [  # lush dark wavy hair hugging head cleanly (zero pigtail gap)
        "........................",
        "........................",
        ".......oooooooooo.......",
        "......ohhhHhhHhhho......",
        ".....ohhhHhhshhhhho.....",
        ".....ohhhhsssshhhho.....",
        ".....ohhhsssssshhho.....",
    ],
    "mark": [
        "........................",
        "........................",
        ".......ooooooooo........",
        "......ohhHhhhhhhoo......",
        ".....ohhhhHhhhhhhho.....",
        ".....ohhhhhhhhhhhho.....",
        ".....ohsshhhhhhshho.....",
    ],
}

COMMON = {"o": "#141824", "w": "#FFFFFF", "m": "#A8424E", "a": "#2E97FA"}
PALETTES = {
    "brian": {"s": "#F3CFAE", "S": "#D9A985", "h": "#191A22", "H": "#3B3F52", "t": "#22252E",
              "T": "#15171F", "i": "#C8D0DC", "p": "#3B67A2", "k": "#E4E8F0", "x": "#E8742A", "y": "#7A3410"},
    "arya": {"s": "#DDA982", "S": "#B8845E", "h": "#15151B", "H": "#2E303D", "t": "#566341",
             "T": "#3C462C", "i": "#ECECE6", "p": "#2B2D34", "k": "#E8E6DE", "x": "#8CC8FF", "y": "#FFFFFF"},
    "yash": {"s": "#B07A52", "S": "#8E5E3C", "h": "#17171D", "H": "#383946", "t": "#2B3A5E",
             "T": "#1D2844", "i": "#F4F7FC", "p": "#252B3B", "k": "#E6E8EE", "x": "#F2C230", "y": "#FFFFFF"},
    "laika": {"a": "#8A5530", "s": "#DDAA7E", "S": "#BC875E", "h": "#4A2C1C", "H": "#A8703E", "t": "#1E2A5C",
              "T": "#2E3E7C", "i": "#1E2A5C", "p": "#1E2A5C", "k": "#7A4A2A", "x": "#F2C230", "y": "#FFF2B0"},
    "ashish": {"s": "#A8724A", "S": "#875636", "h": "#16161C", "H": "#3A3A46", "t": "#4C4F5A",
               "T": "#6A6D78", "i": "#F4F7FC", "p": "#2A2F3D", "k": "#5A3A26", "x": "#8CC8FF", "y": "#2A2C33"},
    "brenna": {"s": "#F3CFAE", "S": "#D9A985", "h": "#1D1514", "H": "#422720", "t": "#1E2028",
               "T": "#343744", "i": "#1E2028", "p": "#466FA8", "k": "#2E2A2A", "x": "#E8B030", "y": "#F28AA8"},
    "mark": {"s": "#EFC3A0", "S": "#CF9C78", "h": "#7A4A2A", "H": "#A86A3C", "t": "#F4F4F2",
             "T": "#CDD2DA", "i": "#F4F4F2", "p": "#3A4B6E", "k": "#3A2E28", "x": "#3E8EE0", "y": "#20232C"},
}
PAL_ORDER = "oshHSwmtTipkaxy"


def palette(pid):
    p = dict(COMMON)
    p.update(PALETTES[pid])
    return {c: p[c] for c in PAL_ORDER}


def grid(rows):
    return [list(r) for r in rows]


def to_rows(g):
    out = ["".join(r) for r in g]
    for r in out:
        assert len(r) == W, (len(r), r)
    assert len(out) == H
    return out


def stamp(g, x, y, rows, behind=False):
    for dy, r in enumerate(rows):
        for dx, ch in enumerate(r):
            if ch == ".":
                continue
            yy, xx = y + dy, x + dx
            if 0 <= yy < H and 0 <= xx < W:
                if behind and g[yy][xx] != ".":
                    continue
                g[yy][xx] = ch


def mirror_stamp(g, x, y, rows, behind=False):
    """Stamp rows at left x and their mirror on the right side."""
    stamp(g, x, y, rows, behind)
    w = max(len(r) for r in rows)
    stamp(g, W - x - w, y, [r.ljust(w, ".")[::-1] for r in rows], behind)


def base(pid):
    hair = list(HAIR[pid])
    for i, r in enumerate(hair):
        assert len(r) == W, (pid, i, len(r), r)
    body = [h + h[::-1] for h in BODY_HALF]
    g = grid(hair + FACE + body + [["."] * W])
    for y in range(13, 21):  # torso shadow on col 15
        if g[y][15] == "t":
            g[y][15] = "T"
    if pid == "ashish":  # neat full beard + bright smile
        for x in (7, 16):
            g[9][x] = "h"
        for x in range(10, 14):
            g[9][x] = "h"  # moustache
        for x in (7, 8, 9, 13, 14, 15, 16):
            g[10][x] = "h"
        g[10][10] = g[10][11] = g[10][12] = "w"
        for x in range(8, 16):
            g[11][x] = "h"
    if pid == "arya":  # trimmed lower-jaw beard/stubble (disconnected from hair, zero eye clip)
        for x in (7, 8, 9, 14, 15, 16):
            g[10][x] = "H"
        for x in range(8, 16):
            g[11][x] = "h"
        g[9][11] = g[9][12] = "H"  # subtle mustache shadow above smile
    if pid == "mark":  # light stubble
        for x in range(8, 16):
            g[11][x] = "S"
        for x in (7, 8, 14, 15):
            g[10][x] = "S"
        g[9][11] = g[9][12] = "S"
    if pid == "yash":
        g[10][13] = "m"
    if pid == "mark":  # blue eyes
        g[8][9] = g[8][13] = "x"
    if pid == "laika":
        long_hair = (["...ohh"] * 6 + ["...ohhhh", "...ohh"]
                     + ["..ohH", "..ohh", "..oHh", "..ohH", "..ohh", "..oHh", "..ohh", "..oHh"]
                     + ["...oo"])
        mirror_stamp(g, 0, 6, long_hair, behind=True)
    if pid == "brenna":  # continuous dark wavy hair hugging cheeks & shoulders (no gap!) + black peplum top + gold pendant
        brenna_hair = [
            "...ohh", "...ohH", "...ohh", "...oHh", "...ohh", "...ohH",
            "...ohhhh", "...ohHhh", "...ohHh", "...ohH", "...ohh", "...oHh", "...ohh", "....oo",
        ]
        mirror_stamp(g, 0, 6, brenna_hair, behind=True)
        # Fill neck-gap behind shoulders so hair reads as one continuous flowing curtain, not pigtails
        for y in (12, 13, 14):
            for x in (7, 8, 9, 10, 13, 14, 15, 16):
                if g[y][x] in (".", "o") and y == 12:
                    g[y][x] = "h"
        g[13][11] = g[13][12] = "s"  # soft neckline
        g[14][11] = g[14][12] = "x"  # delicate gold necklace pendant
        # Black peplum top: cinched waist seam at row 18 + flared ruffled peplum hem across rows 19-21
        for x in range(8, 16):
            g[18][x] = "T"
        g[19][7] = "t"; g[19][16] = "t"; g[19][6] = "o"; g[19][17] = "o"
        g[20] = list(".....oottTttTttTtoo.....")
        g[21] = list(".....ooTTTTTTTTTToo.....")
    if pid == "laika":  # belt + buckle, flared hem, bare legs, western boots
        for x in range(8, 16):
            g[18][x] = "a"
        g[18][11] = g[18][12] = "x"
        g[21] = list("......oTTTTTTTTTTo......")
        g[22] = list(".......oooooooooo.......")
        g[23] = list("........ossoosso........")
        g[24] = list("........okkookko........")
    if pid == "brian":  # black quarter-zip collar + short silver zipper
        for y in range(13, 21):
            g[y][11] = "t"; g[y][12] = "t"
        g[12][10] = "T"; g[12][13] = "T"
        g[13][11] = "i"; g[14][11] = "i"; g[15][11] = "i"
    if pid == "yash":  # cozy pullover hoodie: hood rim, white drawstrings, kangaroo pocket
        for y in range(13, 21):
            g[y][11] = "t"; g[y][12] = "t"
        g[12][9] = g[12][10] = g[12][13] = g[12][14] = "T"
        g[13][9] = g[13][14] = "T"
        g[14][10] = g[15][10] = g[16][10] = "i"  # left drawstring
        g[14][13] = g[15][13] = g[16][13] = "i"  # right drawstring
        for x in range(9, 15):
            g[18][x] = "T"  # kangaroo pocket top seam
        g[19][9] = g[19][14] = "T"
    if pid == "arya":  # olive-green jacket worn open over crisp white tee
        g[12][10] = "T"; g[12][13] = "T"  # olive jacket collar
        g[13][10] = "T"; g[13][13] = "T"  # jacket lapels
        for y in range(13, 21):
            g[y][11] = "i"; g[y][12] = "i"  # crisp white crew tee underneath
        g[13][11] = g[13][12] = "s"  # crew neck skin hint
        g[16][9] = "T"; g[16][14] = "T"  # jacket chest pocket seams
    if pid == "mark":  # graphic print on tee
        stamp(g, 10, 15, ["axxa", "kaak"])
    return g


EYE_Y = 7
EYE_X = (9, 13)


def eyes(g, mode, dy=0):
    y = EYE_Y + dy
    for ex in EYE_X:
        if mode in ("blink", "closed"):
            g[y][ex] = g[y][ex + 1] = "s"
            g[y + 1][ex] = g[y + 1][ex + 1] = "o"
        elif mode == "happy":
            g[y][ex] = g[y][ex + 1] = "o"
            g[y + 1][ex] = g[y + 1][ex + 1] = "s"
        elif mode == "wide":
            g[y][ex] = "w"; g[y][ex + 1] = "o"
            g[y + 1][ex] = g[y + 1][ex + 1] = "o"


def shift(g, dy):
    empty = ["."] * W
    if dy > 0:
        return [list(empty) for _ in range(dy)] + [r[:] for r in g[: H - dy]]
    if dy < 0:
        return [r[:] for r in g[-dy:]] + [list(empty) for _ in range(-dy)]
    return [r[:] for r in g]


def bob(g):
    """Breathing bob: head + torso down 1px (drops the hem row)."""
    return [["."] * W] + [r[:] for r in g[0:21]] + [r[:] for r in g[22:]]


def clear_side_arms(g, which="both"):
    for y in range(13, 21):
        if which in ("both", "left"):
            g[y][5] = g[y][6] = "."
            g[y][7] = "o"
        if which in ("both", "right"):
            g[y][17] = g[y][18] = "."
            g[y][16] = "o"


def arms_up(g, which="both"):
    clear_side_arms(g, which)
    if which in ("both", "left"):
        stamp(g, 0, 3, ARM_UP)
    if which in ("both", "right"):
        stamp(g, 16, 3, [r[::-1] for r in ARM_UP])


def arms_out(g):
    clear_side_arms(g)
    stamp(g, 0, 13, ARM_OUT)
    stamp(g, 17, 13, [r[::-1] for r in ARM_OUT])


def grin(g, dy=0):
    y = 10 + dy
    g[y][10] = "m"; g[y][11] = g[y][12] = "w"; g[y][13] = "m"


def o_mouth(g, dy=0):
    for y in (10 + dy, 11 + dy):
        g[y][11] = g[y][12] = "o"
    g[10 + dy][10] = g[10 + dy][13] = "s"


def set_rows(g, start, rows):
    for i, r in enumerate(rows):
        assert len(r) == W, (len(r), r)
        g[start + i] = list(r)


ZSMALL = ["ooo", ".o.", "ooo"]  # #141824, matches core-team (#14)
ZBIG = ["oooo", "..o.", ".o..", "oooo"]
SPARK = [".x.", "xyx", ".x."]


def make_pet(pid):
    if pid == "josh":
        return make_josh()
    b = base(pid)
    lk = pid == "laika"
    leg = "s" if lk else "p"
    shoe = "k"

    def legs(rows):
        return [r.replace("p", leg) for r in rows]

    def idle():
        f1 = [r[:] for r in b]
        eyes(f1, "blink")
        return [[r[:] for r in b], bob(f1)]

    def walk():
        stride = legs([".......oppo..oppo.......", "......oppo....oppo......",
                       ".....okkko....okkkko....", ".....ooooo....oooooo...."])
        pas = legs(["........oppooppo........", "........oppooppo........",
                    ".......okkkookkkko......", ".......ooooooooooo......"])
        if lk:
            stride[1] = "......okko....okko......"
            pas[1] = "........okkookko........"
        out = []
        for i in range(4):
            g = [r[:] for r in b]
            set_rows(g, 23, stride if i % 2 == 0 else pas)
            if i % 2 == 0:
                g[22] = list(legs(["........oppooppo........"])[0]) if not lk else g[22]
            if i == 0:
                g[19][17] = "T"; g[18][17] = "s"
            if i == 2:
                g[19][6] = "T"; g[18][6] = "s"
            out.append(bob(g) if i % 2 else g)
        return out

    def sit_pose():
        g = shift([r[:] for r in b[:21]] + [["."] * W for _ in range(7)], 3)
        g[24] = list("......o" + ("T" if lk else "p") * 10 + "o......")
        g[25] = list(".....okkkko..okkkko.....")
        g[26] = list(".....oooooo..oooooo.....")
        g[27] = ["."] * W
        return g

    def sit():
        f1 = sit_pose()
        eyes(f1, "blink", 3)
        return [sit_pose(), f1]

    def cheer():
        f0 = [r[:] for r in b]
        arms_up(f0)
        eyes(f0, "happy")
        grin(f0)
        return [f0, shift(f0, -1)]

    def sleep():
        frames = []
        for i in range(2):
            g = sit_pose()
            eyes(g, "closed", 3)
            if pid != "ashish":
                g[13][10] = g[13][12] = "s"
            if i == 0:
                stamp(g, 19, 2, ZSMALL)
            else:
                stamp(g, 16, 2, ZSMALL)
                stamp(g, 20, 0, ZBIG)
            frames.append(g)
        return frames

    def drag():
        k0 = legs([".......oppo..oppo.......", "......oppo....oppo......",
                   ".....okkko....okkko.....", ".....ooooo....ooooo....."])
        k1 = legs(["........oppooppo........", "........okkookko........",
                   "........oooooooo........", "........................"])
        if lk:
            k0[1] = "......okko....okko......"
        out = []
        for k in (k0, k1):
            g = [r[:] for r in b]
            arms_out(g)
            eyes(g, "wide")
            o_mouth(g)
            set_rows(g, 23, k)
            out.append(g)
        return out

    def special():
        f = [[r[:] for r in b] for _ in range(4)]
        if pid == "brian":  # basketball dribble
            ball = [".oo.", "oxyo", "oyxo", ".oo."]
            for i, by in enumerate((14, 18, 22, 18)):
                stamp(f[i], 19, by, ball)
            eyes(f[2], "happy"); grin(f[2])
        elif pid == "arya":  # confident fist pump + stealth glint
            for i in (1, 2, 3):
                arms_up(f[i], "right")
            f[2] = shift(f[2], -1)
            stamp(f[2], 20, 0, [".a.", "aya", ".a."])
            stamp(f[3], 20, 0, ["a.a", ".y.", "a.a"])
            eyes(f[2], "happy", -1); grin(f[2], -1)
            f[3][10][13] = "m"
        elif pid == "yash":  # peace sign hop
            for i in (1, 2, 3):
                arms_up(f[i], "right")
                stamp(f[i], 19, 0, ["o..o", "so.s", "osso", "osso"])
            f[2] = shift(f[2], -1)
            eyes(f[2], "happy", -1)
            grin(f[3])
            f[3][7][9] = f[3][7][10] = "s"; f[3][8][9] = f[3][8][10] = "o"  # wink
        elif pid == "laika":  # twirl with sparkles
            f[1] = [r[::-1] for r in f[1]]
            stamp(f[1], 1, 3, SPARK)
            f[2] = shift(f[2], -1)
            eyes(f[2], "blink", -1)
            stamp(f[2], 20, 1, SPARK); stamp(f[2], 1, 12, SPARK)
            stamp(f[3], 20, 10, SPARK); stamp(f[3], 2, 1, SPARK)
            eyes(f[3], "happy"); grin(f[3])
        elif pid == "ashish":  # camera snapshot flash
            cam = [".oo.....", "oooooooo", "oyyxxyyo", "oyxwxyyo", "oooooooo"]
            for i in (1, 2):
                clear_side_arms(f[i])
                stamp(f[i], 5, 8, ["ooo", "oso", "oTo", "oTo", "oTo", "oTo"])
                stamp(f[i], 16, 8, ["ooo", "oso", "oTo", "oTo", "oTo", "oTo"])
                stamp(f[i], 8, 5, cam)
            stamp(f[2], 3, 2, [".y.", "yxy", ".y."])
            stamp(f[2], 16, 0, ["x.x", ".w.", "x.x"])
            eyes(f[3], "happy")
            stamp(f[3], 18, 16, ["ooooo", "oyyyo", "oxwyo", "ooooo"])
        elif pid == "brenna":  # puzzle-piece cheer
            piece = [".oo..", "oyyoo", "oyyyo", "ooooo"]
            for i in (1, 2, 3):
                arms_up(f[i])
                eyes(f[i], "happy")
                stamp(f[i], 19, 0, piece)
            f[2] = shift(f[2], -1)
            stamp(f[2], 19, 0, piece)
            stamp(f[2], 0, 0, SPARK)
            grin(f[3])
        elif pid == "mark":  # pops on designer sunglasses
            shades = ["oooooooooo", "owppoopppo", ".opo..opo."]
            arms_up(f[1], "right")
            stamp(f[1], 17, 1, ["oooooo", "oppopp"])
            stamp(f[2], 7, 6, shades)
            stamp(f[3], 7, 6, shades)
            f[3][10][13] = "m"; f[3][10][14] = "m"  # smirk
            stamp(f[3], 1, 4, [".w.", "waw", ".w."])
        return f

    anims = {
        "idle": idle(), "walk": walk(), "sit": sit(), "cheer": cheer(),
        "sleep": sleep(), "drag": drag(), "special": special(),
    }
    anims = {k: [to_rows(g) for g in v] for k, v in anims.items()}
    return compile_pet(pid, W, H, palette(pid), anims)


# ---------------------------------------------------------------------------
# Josh: floating pixel-art ghost. Hand-tuned silhouette mask -> auto crisp
# 4-neighbour outline, soft spectral translucency (#RRGGBBAA), wavy 3-tail hem.
# Sprites face right (engine mirrors when facingLeft).
# ---------------------------------------------------------------------------
JOSH_PAL = {
    "o": "#1E2740F0",  # crisp dark-slate spectral outline
    "O": "#34466EC0",  # softer wispy outline around the tail tips
    "b": "#F4F8FFE8",  # bright ghost body
    "B": "#C7DDF8E0",  # icy-blue shading
    "q": "#A5C8F5C8",  # translucent wispy hem/tail
    "e": "#141824FF",  # dark glossy eyes / mouth
    "w": "#FFFFFFFF",  # catchlight / gloss
    "p": "#F5A8C4D8",  # pale-pink blush
    "r": "#E3708FFF",  # tongue
    "c": "#6EC1FFE0",  # icy cyan glow
    "C": "#DDF4FFF0",  # sparkle core
}
GHOST_DOME = [3, 5, 6, 7, 7]  # interior half-widths of the rounded head (centre x=11.5)
GHOST_TAIL = [2, 3, 3, 2, 1, 1]  # period-6 hem wave -> 3 rounded tails over 16 cols
GSPARK = [".c.", "cCc", ".c."]


def ghost(top, length=16, wave=0, lean=0, puff=0, arms="rest", tail_add=0, tail_max=3, arm_dy=0):
    """Build a ghost grid. Body interior rows top..top+length, tails below."""
    hem = top + length
    mask = set()
    lean_until = top + length // 2  # upper half glides ahead when leaning
    for y in range(top, hem + 1):
        i = y - top
        hw = (GHOST_DOME[i] if i < len(GHOST_DOME) else 8) + (puff if i >= 1 else 0)
        sx = lean if y < lean_until else 0
        for x in range(12 - hw + sx, 12 + hw + sx):
            mask.add((x, y))
    hwb = 8 + puff
    for x in range(12 - hwb, 12 + hwb):
        d = min(tail_max, GHOST_TAIL[(x - (12 - hwb) + wave) % 6] + tail_add)
        for k in range(1, d + 1):
            mask.add((x, hem + k))
    # stubby little ghost arms (merged into the silhouette so the outline wraps them)
    x0, x1 = 12 - hwb, 11 + hwb  # leftmost / rightmost body interior column
    ay = top + 9 + arm_dy
    shapes = {
        "rest": [(-1, 0), (-1, 1)],
        "up": [(-1, 0), (-1, -1), (-2, -1), (-2, -2), (-3, -2), (-3, -3), (-2, -3)],
        "boo": [(-1, -1), (-1, -2), (-2, -2), (-2, -3), (-3, -3), (-2, -4), (-3, -4), (-3, -5), (-4, -5), (-4, -6)],
        "out": [(-1, 0), (-2, 0), (-3, 0), (-1, 1), (-2, 1), (-3, -1)],
        "out2": [(-1, 0), (-2, 0), (-3, 0), (-1, 1), (-2, 1), (-3, 1)],
        "none": [],
    }
    for dx, dy in shapes[arms]:
        mask.add((x0 + dx, ay + dy))
        mask.add((x1 - dx, ay + dy))
    g = [["."] * W for _ in range(H)]
    for y in range(H):
        for x in range(W):
            if (x, y) in mask:
                if y > hem:
                    ch = "q"
                elif y == hem or (x + 1, y) not in mask or ((x + 2, y) not in mask and y > top + 3):
                    ch = "B"
                else:
                    ch = "b"
                g[y][x] = ch
            elif any(n in mask for n in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))):
                g[y][x] = "O" if y > hem + 1 else "o"
    sx = lean
    for x, y in ((8 + sx - puff, top + 1), (9 + sx - puff, top + 1), (7 + sx - puff, top + 2)):
        if g[y][x] in "bB":
            g[y][x] = "w"  # glossy top-left highlight
    return g


def gface(g, top, eyes="open", mouth="smile", sx=0, blush=True):
    y0 = top + 5
    ym = y0 + 4

    def px(x, y, ch):
        if 0 <= y < H and 0 <= x + sx < W:
            g[y][x + sx] = ch

    for ex in (8, 14):
        if eyes == "open":
            for dy in range(3):
                px(ex, y0 + dy, "e"); px(ex + 1, y0 + dy, "e")
            px(ex, y0, "w")
        elif eyes == "blink":
            px(ex - 1, y0 + 2, "e"); px(ex, y0 + 2, "e"); px(ex + 1, y0 + 2, "e"); px(ex + 2, y0 + 2, "e")
        elif eyes == "happy":
            px(ex - 1, y0 + 2, "e"); px(ex, y0 + 1, "e"); px(ex + 1, y0 + 1, "e"); px(ex + 2, y0 + 2, "e")
        elif eyes == "closed":
            px(ex - 1, y0 + 1, "e"); px(ex, y0 + 2, "e"); px(ex + 1, y0 + 2, "e"); px(ex + 2, y0 + 1, "e")
        elif eyes == "wide":
            for x in (ex, ex + 1):
                px(x, y0 - 1, "e"); px(x, y0 + 2, "e"); px(x, y0, "w"); px(x, y0 + 1, "w")
            for y in (y0, y0 + 1):
                px(ex - 1, y, "e"); px(ex + 2, y, "e")
            px(ex + 1, y0 + 1, "e")  # pupils glance forward
    if blush:
        for bx in (6, 7, 16, 17):
            px(bx, ym - 1, "p")
    if mouth == "smile":
        px(10, ym, "e"); px(13, ym, "e"); px(11, ym + 1, "e"); px(12, ym + 1, "e")
    elif mouth == "o":
        for x in (11, 12):
            px(x, ym, "e"); px(x, ym + 1, "e")
    elif mouth == "grin":
        for x in (10, 11, 12, 13):
            px(x, ym, "e")
        px(10, ym + 1, "e"); px(11, ym + 1, "r"); px(12, ym + 1, "r"); px(13, ym + 1, "e")
        px(11, ym + 2, "e"); px(12, ym + 2, "e")
    elif mouth == "boo":
        px(11, ym, "e"); px(12, ym, "e")
        for y in (ym + 1, ym + 2):
            px(10, y, "e"); px(11, y, "e"); px(12, y, "e"); px(13, y, "e")
        px(11, ym + 2, "r"); px(12, ym + 2, "r")
        px(11, ym + 3, "e"); px(12, ym + 3, "e")
    elif mouth == "tiny":
        px(11, ym + 1, "e"); px(12, ym + 1, "e")
    return g


def make_josh():
    def G(top, eyes="open", mouth="smile", **kw):
        g = ghost(top, **kw)
        return gface(g, top, eyes, mouth, sx=kw.get("lean", 0))

    idle = [G(4), G(5, wave=1)]
    walk = [G(t, wave=w, lean=1) for t, w in ((4, 0), (4, 1), (5, 3), (5, 4))]
    for i, f in enumerate(walk):  # trailing spectral wisps behind the glide
        stamp(f, 0, 19 + (i % 2), ["q", ".", "q"] if i < 2 else [".", "q", "."])
        stamp(f, 1, 22 - (i % 2), ["q"])
    sit = [G(10, "happy", length=13, puff=1, tail_max=2, wave=0),
           G(10, "happy", length=13, puff=1, tail_max=2, wave=1)]
    cheer = [G(3, "happy", "grin", arms="up"), G(2, "happy", "grin", arms="up", wave=1)]
    stamp(cheer[0], 0, 0, GSPARK); stamp(cheer[0], 20, 13, GSPARK)
    stamp(cheer[1], 21, 0, GSPARK); stamp(cheer[1], 0, 12, GSPARK)
    sleep = [G(6, "closed", "tiny"), G(7, "closed", "tiny", wave=1)]
    stamp(sleep[0], 18, 1, [r.replace("o", "c") for r in ZSMALL])
    stamp(sleep[1], 16, 2, [r.replace("o", "c") for r in ZSMALL])
    stamp(sleep[1], 20, 0, [r.replace("o", "c") for r in ZBIG])
    drag = [G(3, "wide", "o", arms="out", tail_add=1, tail_max=4, wave=0),
            G(3, "wide", "o", arms="out2", arm_dy=1, tail_add=1, tail_max=4, wave=3)]
    special = [
        G(9, "happy", "tiny", length=13, puff=1, tail_max=2),
        G(3, "open", "boo", puff=1, arms="boo", length=17, wave=1),
        G(2, "open", "boo", puff=1, arms="boo", length=18, wave=3),
        G(4, "happy", "grin", arms="rest", wave=0),
    ]
    stamp(special[1], 0, 0, GSPARK); stamp(special[1], 21, 1, GSPARK)
    stamp(special[2], 21, 0, GSPARK); stamp(special[2], 0, 2, GSPARK)
    for x, y in ((1, 16), (0, 18), (22, 15), (23, 17), (1, 8), (22, 8)):
        special[2][y][x] = "c"  # glowing icy aura wisps
    stamp(special[3], 20, 2, ["c"]); stamp(special[3], 2, 3, ["c"])
    anims = {"idle": idle, "walk": walk, "sit": sit, "cheer": cheer,
             "sleep": sleep, "drag": drag, "special": special}
    anims = {k: [to_rows(g) for g in v] for k, v in anims.items()}
    return compile_pet("josh", W, H, JOSH_PAL, anims)


PET_IDS = ["brian", "arya", "josh", "yash", "laika", "ashish", "brenna", "mark"]


def main():
    pets = [make_josh() if pid == "josh" else make_pet(pid) for pid in PET_IDS]
    emit_c_module(
        os.path.join(ROOT, "src", "sprites_growth_team.h"),
        os.path.join(ROOT, "src", "sprites_growth_team.c"),
        "STRING_PETS_SPRITES_GROWTH_TEAM_H",
        pets,
    )
    render_contact_sheet(os.path.join(ROOT, "art", "preview_growth_team.png"), pets)
    print(f"ok: {len(pets)} pets compiled")


if __name__ == "__main__":
    main()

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
    "josh": [  # rounded fluffy curly black hair (not a triangle!)
        ".......oooooooooo.......",
        ".....oohhhHhhHhhhoo.....",
        "....ohhhHhhhhhhHhhho....",
        "....ohhhhhhhhhhhhhho....",
        ".....ohhhhhhhhhhhho.....",
        ".....ohhhhhhhhhhhho.....",
        ".....ohhsssssssssho.....",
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
    "josh": {"s": "#9A6440", "S": "#7A4C2E", "h": "#14151B", "H": "#33343F", "t": "#7A2E3F",
             "T": "#571E2B", "i": "#F4F7FC", "p": "#232B3D", "k": "#ECEFF4", "x": "#F2C230", "y": "#B8860B"},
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
    if pid == "josh":  # big wide grin + casual burgundy crewneck sweater over white tee collar
        g[10][10] = "m"; g[10][11] = g[10][12] = "w"; g[10][13] = "m"
        for y in range(13, 21):
            g[y][11] = "t"; g[y][12] = "t"
        g[13][10] = g[13][11] = g[13][12] = g[13][13] = "i"  # crisp white tee collar peeking out
        g[14][10] = g[14][13] = "T"  # ribbed crewneck collar shadow
        for x in range(8, 16):
            g[20][x] = "T"  # ribbed sweatshirt hem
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
        elif pid == "josh":  # trophy celebration hop
            trophy = ["ooooo", "oxxxo", ".oyo.", "ooooo"]
            for i in (1, 2, 3):
                arms_up(f[i], "right")
                stamp(f[i], 19, 0, trophy)
            f[2] = shift(f[2], -1)
            stamp(f[2], 19, 0, trophy)
            stamp(f[2], 14, 0, SPARK)
            eyes(f[2], "happy", -1)
            stamp(f[3], 1, 1, SPARK)
            eyes(f[3], "happy")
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


PET_IDS = ["brian", "arya", "josh", "yash", "laika", "ashish", "brenna", "mark"]


def main():
    pets = [make_pet(pid) for pid in PET_IDS]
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

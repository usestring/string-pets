#!/usr/bin/env python3
"""Hand-tuned pixel-art generator: String Cat + Yarn + core team (rohit..jonathan).

Shared chibi layout (24x28, matches #art proportions post): head fill x7..16 rows 3..11
(outlined to 6..17 / 2..12), eyes 2x2 at x9-10 & x13-14 rows 7-8, torso rows 13..21,
legs 22..24, shoes 25, outline baseline row 26. Cat 28x24 grounded at row 22.
Fills are placed by hand-authored masks; a 1px #141824 outline is traced around them.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sprite_common import compile_fx, compile_pet, compile_yarn, emit_c_module, render_contact_sheet

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = "#141824"
FX = set("zZ*")  # effect pixels: drawn after outline, never outlined


class Canvas:
    def __init__(s, w, h):
        s.w, s.h = w, h
        s.g = [["."] * w for _ in range(h)]
        s.fx = []
        s.dx = s.dy = 0

    def put(s, x, y, c):
        x += s.dx; y += s.dy
        if 0 <= x < s.w and 0 <= y < s.h:
            s.g[y][x] = c

    def get(s, x, y):
        x += s.dx; y += s.dy
        return s.g[y][x] if 0 <= x < s.w and 0 <= y < s.h else "."

    def rect(s, x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                s.put(x, y, c)

    def mask(s, x0, y0, rows):
        for j, r in enumerate(rows):
            for i, c in enumerate(r):
                if c != ".":
                    s.put(x0 + i, y0 + j, c)

    def effect(s, x, y, c):
        s.fx.append((x, y, c))

    def outline(s):
        src = [row[:] for row in s.g]
        for y in range(s.h):
            for x in range(s.w):
                if src[y][x] != ".":
                    continue
                for ax, ay in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + ax, y + ay
                    if 0 <= nx < s.w and 0 <= ny < s.h and src[ny][nx] not in ".k":
                        s.g[y][x] = "k"
                        break
        for x, y, c in s.fx:
            if 0 <= x < s.w and 0 <= y < s.h and s.g[y][x] == ".":
                s.g[y][x] = c
        return ["".join(r) for r in s.g]


# ----------------------------------------------------------------------------- humans
FACE = [
    ".ssssssss.",
    "sssssssssS",
    "sssssssssS",
    "sssssssssS",
    "sssssssssS",
    "sssssssssS",
    "sssssssssS",
    "sssssssssS",
    ".SsssssSS.",
]

ZZZ = [(20, 4, "z"), (21, 4, "z"), (21, 5, "z"), (20, 6, "z"), (21, 6, "z"),
       (21, 0, "Z"), (22, 0, "Z"), (23, 0, "Z"), (22, 1, "Z"), (21, 2, "Z"), (22, 2, "Z"), (23, 2, "Z")]


def arm(cv, side, pose, P):
    """side +1 = viewer-right arm (x17), -1 = viewer-left arm (x6)."""
    def X(x):
        return x if side > 0 else 23 - x
    sleeveless = P["outfit"] == "tank"
    short_sleeve = P["outfit"] == "gym"  # Ashbin's Gymshark tee: first 2 segments green, rest bare skin
    t, hand = ("s" if sleeveless else "t"), "s"
    pts = []
    if pose == "down":
        pts = [(17, y, t) for y in range(14, 19)] + [(17, 19, hand)]
    elif pose == "swingf":
        pts = [(17, 14, t), (17, 15, t), (18, 16, t), (18, 17, t), (19, 18, hand)]
    elif pose == "swingb":
        pts = [(17, 14, t), (17, 15, t), (17, 16, t), (17, 17, t), (17, 18, hand)]
    elif pose == "up":
        pts = [(17, 14, t), (18, 13, t), (18, 12, t), (18, 11, t), (18, 10, hand), (18, 9, hand)]
    elif pose == "wave":
        pts = [(17, 14, t), (18, 13, t), (19, 12, t), (19, 11, t), (20, 10, hand), (20, 9, hand)]
    elif pose == "out":
        pts = [(17, 14, t), (18, 14, t), (19, 14, t), (20, 13, hand), (20, 14, hand)]
    elif pose == "jab":
        pts = [(17, 15, t), (18, 15, t), (19, 15, t), (20, 15, t), (21, 14, "a"), (22, 14, "a"), (21, 15, "a"), (22, 15, "a")]
    elif pose == "guard":
        pts = [(17, 15, t), (17, 16, t), (18, 14, t), (18, 13, "a"), (19, 13, "a"), (18, 12, "a"), (19, 12, "a")]
    elif pose == "flex":
        pts = [(17, 14, t), (18, 14, t), (19, 14, t), (20, 14, t), (20, 13, "s"), (20, 12, "s"), (19, 12, "s")]
    elif pose == "thumb":
        pts = [(17, 15, t), (18, 15, t), (19, 15, hand), (19, 14, hand), (19, 13, hand)]
    elif pose == "hold":
        pts = [(17, 14, t), (17, 15, t), (18, 15, t), (18, 14, hand)]
    elif pose == "lap":
        pts = [(17, 14, t), (17, 15, t), (17, 16, t), (17, 17, t), (16, 18, hand)]
    for i, (x, y, c) in enumerate(pts):
        if short_sleeve and c == "t" and i >= 2:
            c = "s"
        cv.put(X(x), y, c)


def legs(cv, pose, P):
    p, o = "p", "o"
    shorts = P["outfit"] == "gym"
    if pose == "stand":
        if shorts:
            cv.rect(9, 22, 10, 23, p); cv.rect(13, 22, 14, 23, p)
            cv.put(9, 23, "r"); cv.put(14, 23, "r")  # athletic shorts hem stripe
            cv.rect(9, 24, 10, 24, "s"); cv.rect(13, 24, 14, 24, "s")  # bare calves
        else:
            cv.rect(9, 22, 10, 24, p); cv.rect(13, 22, 14, 24, p)
        cv.rect(8, 25, 10, 25, o); cv.rect(13, 25, 15, 25, o)
    elif pose in ("walk0", "walk2"):
        # front leg strides right, back leg trails left
        cv.put(10, 22, p); cv.put(9, 23, p); cv.put(8, 24, "s" if shorts else p)
        cv.rect(7, 25, 9, 25, o)
        cv.put(13, 22, p); cv.put(14, 23, p); cv.put(15, 24, "s" if shorts else p)
        cv.rect(15, 25, 17, 25, o)
        cv.rect(10, 22, 13, 22, p)
    elif pose in ("walk1", "walk3"):
        cv.rect(10, 22, 13, 22, p)
        cv.rect(11, 23, 12, 23, p)
        cv.rect(11, 24, 12, 24, "s" if shorts else p)
        cv.rect(11, 25, 13, 25, o)
        lx = 9 if pose == "walk1" else 14
        cv.put(lx, 23, p); cv.put(lx, 24, o); cv.put(lx + 1, 24, o)
    elif pose in ("sit0", "sit1"):
        cv.rect(8, 22, 15, 22, p)
        cv.rect(9, 23, 10, 23, p); cv.rect(9, 24, 10, 24, "s" if shorts else p)
        cv.rect(8, 25, 10, 25, o)
        if pose == "sit0":
            cv.rect(13, 23, 14, 23, p); cv.rect(13, 24, 14, 24, "s" if shorts else p)
            cv.rect(13, 25, 15, 25, o)
        else:
            cv.rect(13, 23, 14, 23, p); cv.put(15, 23, "s" if shorts else p); cv.rect(15, 24, 17, 24, o)
    elif pose in ("dangle0", "dangle1"):
        hi = pose == "dangle0"
        if shorts:
            cv.rect(9, 22, 10, 22, p); cv.rect(9, 23, 10, 23 if hi else 24, "s")
            cv.rect(13, 22, 14, 22, p); cv.rect(13, 23, 14, 24 if hi else 23, "s")
        else:
            cv.rect(9, 22, 10, 23 if hi else 24, p)
            cv.rect(13, 22, 14, 24 if hi else 23, p)
        cv.rect(8, 24 if hi else 25, 10, 24 if hi else 25, o)
        cv.rect(13, 25 if hi else 24, 15, 25 if hi else 24, o)


def torso(cv, P, top=13):
    kind = P["outfit"]
    cv.rect(8, top, 15, 21, "t")
    for y in range(top, 22):
        cv.put(15, y, "T")
    cv.rect(8, 21, 15, 21, "T")
    cv.put(8, top + 1, "u"); cv.put(8, top + 2, "u")
    if kind == "fleece":  # quarter-zip; String blue dot ONLY on String navy quarter-zip
        cv.rect(10, top, 13, top, "u")
        cv.put(11, top, "r"); cv.put(11, top + 1, "r"); cv.put(11, top + 2, "r")
        if P["id"] in ("logan", "sergiy"):
            cv.put(14, top + 2, "a")
    elif kind == "turtleneck":
        cv.rect(10, top - 1, 13, top - 1, "t")
        cv.rect(9, top, 14, top, "u")
    elif kind == "collar":  # button-down
        cv.put(10, top, "r"); cv.put(13, top, "r"); cv.put(10, top + 1, "r"); cv.put(13, top + 1, "r")
        cv.put(11, top, "s"); cv.put(12, top, "s")
        for y in range(top + 2, 21, 2):
            cv.put(11, y, "u")
    elif kind == "polo":
        cv.rect(9, top, 10, top, "r"); cv.rect(13, top, 14, top, "r")
        cv.put(11, top, "s"); cv.put(12, top, "s"); cv.put(11, top + 1, "u"); cv.put(11, top + 2, "u")
    elif kind == "overshirt":  # white tee under open dark overshirt
        cv.rect(10, top, 13, 20, "r")
        cv.put(12, top, "s"); cv.put(11, top, "s")
        cv.rect(10, 21, 13, 21, "T")
    elif kind == "hoodie":
        cv.rect(9, top, 14, top, "u")
        cv.put(10, top + 1, "a"); cv.put(13, top + 1, "a")
        cv.put(10, top + 2, "a"); cv.put(13, top + 2, "a")
        # classified '?' badge
        for x, y in [(11, 16), (12, 16), (12, 17), (11, 18), (11, 20)]:
            cv.put(x, y + top - 13, "a")
    elif kind == "tank":  # clean sleeveless dark tank top (solid chest, subtle curved neckline — NOT overalls!)
        cv.put(11, top, "s"); cv.put(12, top, "s")  # clean crew/scoop neckline
        cv.put(8, top, "s"); cv.put(15, top, "S")   # bare shoulder tips at row 13 only
        cv.put(9, top + 1, "u"); cv.put(10, top + 1, "u")
    elif kind == "gym":  # green Gymshark short-sleeve tee: crew neck + small white shark-fin chest mark
        cv.put(11, top, "s"); cv.put(12, top, "s")
        cv.put(10, top + 2, "r"); cv.put(10, top + 3, "r"); cv.put(9, top + 3, "r")
    elif kind == "denim":  # classic open blue denim jean jacket over crisp white tee
        cv.rect(11, top, 12, 20, "r")  # crisp white tee underneath
        cv.put(10, top, "u"); cv.put(13, top, "u")  # denim collar lapels
        cv.put(10, top + 1, "u"); cv.put(13, top + 1, "u")
        cv.put(9, top + 3, "T"); cv.put(14, top + 3, "T")  # chest pocket seams
        cv.put(10, top + 4, "u"); cv.put(13, top + 4, "u")  # metal jean jacket buttons
        cv.put(10, top + 6, "u"); cv.put(13, top + 6, "u")
    elif kind == "flannel":  # open plaid flannel jacket over crisp white tee
        for y in range(top, 21):
            for x in (8, 9, 10, 13, 14, 15):
                if (x + y) % 2 == 0:
                    cv.put(x, y, "T")
                elif y % 3 == 0:
                    cv.put(x, y, "u")
        cv.rect(11, top, 12, 20, "r")  # white tee underneath
        cv.put(10, top, "u"); cv.put(13, top, "u")  # jacket collar lapels
    elif kind == "linen":  # relaxed button-up linen shirt
        cv.put(10, top, "u"); cv.put(13, top, "u")
        cv.put(11, top, "s"); cv.put(12, top, "s")
        for y in range(top + 2, 21, 2):
            cv.put(11, y, "T")


def head(cv, P, hy=3, eyes="open", mouth="smile", look=0, hx=0):
    cv.dx += hx; cv.dy += hy - 3
    cv.mask(7, 3, FACE)
    if P.get("bald"):
        # Smooth bald dome with subtle forehead highlight
        cv.put(9, 4, "w"); cv.put(10, 4, "w")
    # eyes drawn BEFORE beard so beard never clips eyes; beard starts at row 9+
    ex = look
    if eyes == "open":
        for bx in (9, 13):
            cv.put(bx + ex, 7, "w"); cv.put(bx + 1 + ex, 7, "k")
            cv.put(bx + ex, 8, "k"); cv.put(bx + 1 + ex, 8, "k")
    elif eyes == "closed":
        for bx in (9, 13):
            cv.put(bx + ex, 8, "k"); cv.put(bx + 1 + ex, 8, "k")
    elif eyes == "happy":
        for bx in (9, 13):
            cv.put(bx + ex, 8, "k"); cv.put(bx + 1 + ex, 7, "k"); cv.put(bx + 2 + ex - 1, 8, "k")
            cv.put(bx + ex, 8, "k")
    elif eyes == "tinted":
        # Sergiy's thin-framed rectangular tinted sunglasses with eyes subtly visible
        cv.rect(8, 7, 10, 8, "r"); cv.rect(13, 7, 15, 8, "r")
        cv.put(11, 7, "k"); cv.put(12, 7, "k")  # bridge
        cv.put(9 + ex, 7, "k"); cv.put(14 + ex, 7, "k")  # subtle pupils behind tint
        cv.put(8, 7, "w"); cv.put(13, 7, "w")  # crisp glass glint
    elif eyes.startswith("tinted"):
        cv.rect(8, 7, 10, 8, "r"); cv.rect(13, 7, 15, 8, "r")
        cv.put(11, 7, "k"); cv.put(12, 7, "k")
        gx = int(eyes[6:])
        if 8 <= gx <= 10 or 13 <= gx <= 15:
            cv.put(gx, 7, "w"); cv.put(gx, 8, "a")
        else:
            cv.put(9, 7, "w"); cv.put(14, 7, "w")
    elif eyes == "visor":
        cv.rect(8, 7, 15, 8, "k")
        cv.put(9, 7, "a"); cv.put(10, 7, "a")
    elif eyes.startswith("visor"):
        cv.rect(8, 7, 15, 8, "k")
        gx = int(eyes[5:])
        cv.put(gx, 7, "w"); cv.put(gx + 1, 7, "a"); cv.put(gx, 8, "a")
    if P.get("beard"):
        bx0 = P.get("beard_x", 7)
        by0 = P.get("beard_y", 9)
        cv.mask(bx0, by0, P["beard"])
    # mouth
    mx = 11 + look
    if mouth == "smile":
        cv.put(mx - 1, 10, "m"); cv.put(mx, 10, "m"); cv.put(mx + 1, 10, "m")
    elif mouth == "grin":
        cv.rect(mx - 1, 10, mx + 2, 10, "m"); cv.put(mx, 11, "m"); cv.put(mx + 1, 11, "m")
        cv.put(mx, 10, "w"); cv.put(mx + 1, 10, "w")
    elif mouth == "o":
        cv.put(mx, 10, "m"); cv.put(mx + 1, 10, "m"); cv.put(mx, 11, "m"); cv.put(mx + 1, 11, "m")
    elif mouth == "flat":
        cv.put(mx, 10, "m"); cv.put(mx + 1, 10, "m")
    cv.mask(6, 1, P["hair"])
    cv.dx -= hx; cv.dy -= hy - 3


def neck(cv, P, top=12):
    cv.put(11, top, "S"); cv.put(12, top, "S")


def human_frame(P, body_dy=0, arms=("down", "down"), leg="stand", eyes="open", mouth="smile",
                look=0, head_dx=0, head_dy=0, fx=(), extra=None, gdy=0):
    cv = Canvas(24, 28)
    cv.dy = gdy
    legs(cv, leg, P)
    cv.dy = gdy + body_dy
    torso(cv, P, 13)
    if body_dy:
        cv.dy = gdy
        cv.rect(8, 21, 15, 21, "T")
        cv.dy = gdy + body_dy
    neck(cv, P)
    arm(cv, -1, arms[0], P)
    arm(cv, +1, arms[1], P)
    head(cv, P, 3 + head_dy, eyes, mouth, look, head_dx)
    if extra:
        extra(cv)
    cv.dy = 0
    for x, y, c in fx:
        cv.effect(x, y + gdy, c)
    return [r.replace("z", "k").replace("Z", "k").replace("*", "a") for r in cv.outline()]


def human_anims(P):
    sp = P["special"]
    def_eyes = P.get("default_eyes", "open")
    return {
        "idle": [human_frame(P, eyes=def_eyes), human_frame(P, body_dy=1, eyes="closed")],
        "walk": [
            human_frame(P, arms=("swingb", "swingf"), leg="walk0", look=1, eyes=def_eyes),
            human_frame(P, arms=("down", "down"), leg="walk1", look=1, eyes=def_eyes),
            human_frame(P, arms=("swingf", "swingb"), leg="walk2", look=1, eyes=def_eyes),
            human_frame(P, arms=("down", "down"), leg="walk3", look=1, eyes=def_eyes),
        ],
        "sit": [human_frame(P, body_dy=1, arms=("lap", "lap"), leg="sit0", eyes=def_eyes),
                human_frame(P, body_dy=1, arms=("lap", "lap"), leg="sit1", eyes="happy" if def_eyes == "open" else def_eyes)],
        "cheer": [human_frame(P, arms=("up", "up"), mouth="grin", eyes="happy" if def_eyes == "open" else def_eyes),
                  human_frame(P, arms=("wave", "up"), mouth="grin", gdy=-1, eyes=def_eyes)],
        "sleep": [human_frame(P, body_dy=1, arms=("lap", "lap"), leg="sit0", eyes="closed", mouth="flat",
                              head_dx=1, head_dy=1, fx=ZZZ[:5]),
                  human_frame(P, body_dy=1, arms=("lap", "lap"), leg="sit0", eyes="closed", mouth="o",
                              head_dx=1, head_dy=1, fx=ZZZ)],
        "drag": [human_frame(P, arms=("out", "out"), leg="dangle0", mouth="o", eyes=def_eyes),
                 human_frame(P, arms=("out", "out"), leg="dangle1", mouth="o", eyes=def_eyes, gdy=0)],
        "special": [human_frame(P, **kw) for kw in sp],
    }


def sparkle(x, y):
    return [(x, y - 1, "*"), (x - 1, y, "*"), (x, y, "*"), (x + 1, y, "*"), (x, y + 1, "*")]


def crown(cv):
    for x, y in [(8, 0), (11, 0), (12, 0), (15, 0)]:
        cv.put(x, y, "a")
    cv.rect(8, 1, 15, 1, "a")
    cv.put(11, 1, "r")


def mug(dx=0, dy=0):
    def f(cv):
        cv.rect(18 + dx, 10 + dy, 20 + dx, 12 + dy, "a")
        cv.rect(18 + dx, 10 + dy, 20 + dx, 10 + dy, "r")
        cv.put(21 + dx, 11 + dy, "a")
    return f


def check(cv):
    for x, y in [(18, 4), (19, 5), (20, 4), (21, 3), (22, 2)]:
        cv.put(x, y, "a")


def note(x, y):
    return [(x + 1, y, "k"), (x + 2, y, "k"), (x + 2, y + 1, "k"), (x + 2, y + 2, "k"), (x, y + 2, "k"), (x + 1, y + 2, "k")]


def qmark(x, y):
    return [(x, y, "*"), (x + 1, y, "*"), (x + 2, y + 1, "*"), (x + 1, y + 2, "*"), (x + 1, y + 4, "*")]


BASE = {"k": OUT, "w": "#F4F7FC", "m": "#8E3B46"}

PEOPLE = []

def person(pid, hair, skin, top, pants, shoes, accent, extra_r, hair_mask, outfit, special,
           beard=None, beard_x=7, beard_y=9, bald=False, default_eyes="open", fx_color="#FFE38A"):
    pal = dict(BASE)
    pal.update({"s": skin[0], "S": skin[1], "h": hair[0], "H": hair[1], "g": hair[2],
                "t": top[0], "T": top[1], "u": top[2], "p": pants, "o": shoes, "a": accent, "r": extra_r})
    PEOPLE.append({"id": pid, "pal": pal, "hair": hair_mask, "outfit": outfit, "special": special,
                   "beard": beard, "beard_x": beard_x, "beard_y": beard_y, "bald": bald,
                   "default_eyes": default_eyes})


NAVY = ("#2B3B5C", "#1E2A42", "#3D5078")
SKIN_BROWN = ("#B97A52", "#94593A")
SKIN_FAIR = ("#F2C9A4", "#D69E7C")
SKIN_TAN = ("#E3AF86", "#C08463")
SKIN_WARM = ("#D9A47A", "#B57F59")

# Rohit — swept-up black hair, charcoal turtleneck, thumbs-up + sparkle
person("rohit", ("#1C1A22", "#0F0E14", "#3A3646"), SKIN_BROWN, ("#2C2F38", "#1C1E25", "#424754"),
       "#7FA3C8", "#E9ECF2", "#2E97FA", "#D9DEE8",
       ["...hhhhh....",
        "..hhggghhh..",
        ".hhhhhhhhhh.",
        ".hhhhhhhhhh.",
        ".hh.....hhh.",
        ".h........h."],
       "turtleneck",
       [dict(arms=("down", "thumb"), mouth="grin"),
        dict(arms=("down", "thumb"), mouth="grin", eyes="happy", fx=sparkle(21, 10)),
        dict(arms=("down", "thumb"), mouth="grin", gdy=-1, fx=sparkle(21, 9)),
        dict(arms=("down", "thumb"), mouth="smile")])

# Logan — neat dark brown hair, soft bangs, navy fleece; Polytopia-win crown
person("logan", ("#4A3123", "#2F1E15", "#6B4A36"), SKIN_FAIR, NAVY, "#24304A", "#3A3F4C", "#FFC93C", "#C9D2E0",
       ["............",
        "..hhhhhhhh..",
        ".hhgghhhhhh.",
        ".hhhhhhhhhh.",
        ".hh.h.h..hh.",
        ".h........h."],
       "fleece",
       [dict(arms=("down", "up"), mouth="grin"),
        dict(arms=("up", "up"), mouth="grin", eyes="happy", extra=crown, gdy=-1),
        dict(arms=("up", "up"), mouth="grin", extra=crown, fx=sparkle(20, 2)),
        dict(arms=("down", "down"), mouth="smile", extra=crown)],
       fx_color="#FFE38A")

# Bruce — bald, light trimmed stubble, blue denim jean jacket over white tee, red boots; boxing jab-jab
person("bruce", ("#8A6242", "#68472D", "#A87B58"), SKIN_TAN, ("#4A78B5", "#2E5388", "#7AA6DB"), "#262933", "#C83030",
       "#D9363E", "#F4F7FC",
       ["............",
        "............",
        "............",
        "............",
        "............",
        "............"],
       "denim",
       [dict(arms=("guard", "guard"), mouth="flat"),
        dict(arms=("guard", "jab"), mouth="grin", look=1),
        dict(arms=("guard", "guard"), mouth="flat"),
        dict(arms=("guard", "jab"), mouth="grin", look=1, eyes="happy")],
       beard=["..........",
              ".S......S.",
              "..h.hh.h.."],
       beard_x=7, beard_y=9, bald=True)

# Robert — navy/red knit beanie, dark sleeveless tank top w/ bare arms; handstand-ready flex
person("robert", ("#26324F", "#B8323A", "#F4F7FC"), SKIN_FAIR, ("#262930", "#191B21", "#3D414C"), "#1F2128", "#E9ECF2",
       "#2E97FA", "#8A5C38",
       ["...hhhhhh...",
        "..hgHhgHhh..",
        ".hhhhhhhhhh.",
        ".HHHHHHHHHH.",
        ".rr......rr.",
        "............"],
       "tank",
       [dict(arms=("down", "down"), mouth="smile"),
        dict(arms=("flex", "flex"), mouth="grin"),
        dict(arms=("flex", "flex"), mouth="grin", eyes="happy", gdy=-1, fx=sparkle(21, 9)),
        dict(arms=("flex", "flex"), mouth="grin")])

# Tufayl — short dark hair, HUGE voluminous full black beard (wider than head, zero eye clip!),
# light oatmeal linen button-up + olive trousers (from reference photo); coffee nod
person("tufayl", ("#17151C", "#0C0B10", "#34303D"), SKIN_BROWN, ("#D4CEC2", "#B2ABA0", "#EAE5DC"), "#4D573F", "#26282E",
       "#8A5A3C", "#F4F7FC",
       ["............",
        "...hhhhhh...",
        ".hhhhhhhhhh.",
        ".hghhhhhhhh.",
        ".hh......hh.",
        ".h........h."],
       "linen",
       [dict(arms=("down", "hold"), mouth="flat", extra=mug(-1, 3)),
        dict(arms=("down", "hold"), mouth="flat", eyes="closed", head_dy=1, extra=mug(-1, 3)),
        dict(arms=("down", "hold"), mouth="smile", extra=mug(-1, 3), fx=[(21, 9, "*"), (22, 8, "*"), (21, 7, "*")]),
        dict(arms=("down", "hold"), mouth="smile", eyes="closed", head_dy=1, extra=mug(-1, 3))],
       beard=[".h........h.",
              "hhh......hhh",
              "hhhhhhhhhhhh",
              "hhHhhhhhhHhh",
              ".hhhhhhhhhh.",
              "..hhhhhhhh.."],
       beard_x=6, beard_y=9, fx_color="#DCE8FF")

# Dias — shorter, closer-cropped side-parted black hair, charcoal quarter-zip, brown trousers
person("dias", ("#16151B", "#0B0A0F", "#3A3746"), ("#EBC3A0", "#C99A78"), ("#2F3138", "#1F2026", "#454852"),
       "#6B4A33", "#2A2420", "#66E3FF", "#C9D2E0",
       ["............",
        "............",
        "..hhhhhhh...",
        ".hhghhhhhh..",
        ".h.......h..",
        "............"],
       "fleece",
       [dict(mouth="flat"),
        dict(mouth="flat", head_dy=1, eyes="closed"),
        dict(mouth="smile", fx=sparkle(20, 3)),
        dict(arms=("down", "thumb"), mouth="smile", fx=sparkle(20, 3))],
       fx_color="#66E3FF")

# Sergiy — swept dark brown hair, rectangular tinted glasses (per photo), String navy quarter-zip, tan pants
person("sergiy", ("#4A3526", "#2D1F16", "#6E523D"), SKIN_FAIR, NAVY, "#C6AE86", "#E6E8EE",
       "#2E97FA", "#6F646A",
       ["............",
        "..hhhhhhh...",
        ".hhgghhhhh..",
        ".hhhhhhhhhh.",
        ".hh......hh.",
        ".h........h."],
       "fleece",
       [dict(eyes="tinted8", mouth="flat"),
        dict(eyes="tinted10", mouth="flat"),
        dict(eyes="tinted14", mouth="smile", fx=qmark(19, 1)),
        dict(eyes="tinted", mouth="smile", fx=qmark(19, 1))],
       default_eyes="tinted", fx_color="#6EC1FF")

# Ashbin — old voluminous messy curly black hair + white earbuds, green Gymshark tee + gym shorts + white sneakers
person("ashbin", ("#1A181F", "#0E0D12", "#3B3745"), SKIN_WARM, ("#2E7D52", "#1E5638", "#46A06E"), "#1D2028", "#F4F7FC",
       "#2E97FA", "#F4F7FC",
       [".hh.hh.hh...",
        "hhhhhhhhhhh.",
        "hhghhhghhhhh",
        "hhhhhhhhhhhh",
        "hhh.h..h.hhh",
        "hh........hh",
        "hr........rh"],
       "gym",
       [dict(arms=("flex", "flex"), mouth="smile"),
        dict(arms=("flex", "flex"), mouth="grin", eyes="happy", gdy=-1, fx=note(19, 1)),
        dict(arms=("down", "up"), mouth="grin", eyes="happy", fx=note(19, 0)),
        dict(arms=("flex", "flex"), mouth="smile", fx=note(1, 2))],
       beard=["..........",
              "...hhhh...",
              "....hh...."],
       beard_x=7, beard_y=9, fx_color="#2E97FA")

# Jonathan — neat dark hair w/ forehead lock, trimmed beard (below eyes!), coral polo; fist-pump + check
person("jonathan", ("#1E1A1C", "#100D0F", "#3E3538"), SKIN_BROWN, ("#E2725B", "#BE543F", "#F39A84"), "#2B3B5C",
       "#E9ECF2", "#3DDC84", "#F4F7FC",
       ["............",
        "..hhhhhhhh..",
        ".hhghhhhhhh.",
        ".hhhhhhhhhh.",
        ".hh..h...hh.",
        ".h........h."],
       "polo",
       [dict(arms=("down", "down"), mouth="smile"),
        dict(arms=("down", "up"), mouth="grin", extra=check),
        dict(arms=("down", "up"), mouth="grin", eyes="happy", gdy=-1, extra=check),
        dict(arms=("down", "thumb"), mouth="smile", extra=check)],
       beard=["h........h",
              ".hh....hh.",
              "..hhhhhh.."],
       beard_x=7, beard_y=9)

# ----------------------------------------------------------------------------- string cat
# Chibi blue-black kitty: obsidian-navy base (f), slate-blue sheen (m), cobalt tabby marks (c),
# pink inner ears (p) & nose (n), big amber eyes (e/g) with crisp white catchlights (w), silver jetpack (s).
CAT_PAL = {"k": "#141824", "f": "#1A2138", "m": "#2A3B63", "c": "#1D4ED8", "B": "#2E97FA", "l": "#6EC1FF",
           "w": "#F4F7FC", "n": "#F09AB4", "p": "#F4A6C1", "e": "#FFD166", "g": "#F2A93B",
           "z": "#141824", "Z": "#141824", "*": "#6EC1FF", "s": "#C9D2E0"}

# 13x10 round chibi head (ears rows 0-2). Eyes 2x3 at cols 2-3 / 9-10, rows 4-6.
CAT_HEAD = [
    "..c.......c..",
    ".cpm.....mpc.",
    ".mppmmcmmppm.",
    "fmmmmmcmmmmmf",
    "fffmmmmmmmfff",
    "fffffffffffff",
    "fffffffffffff",
    "fpfffwnwfffpf",
    ".ffffwwwffff.",
    "...ffffffff..",
]
CAT_EYES = {
    "open": ["we", "ee", "gg"],
    "wide": ["ww", "we", "ee"],
}


def cat_head(cv, x, y, eyes="open", mouth=False):
    cv.mask(x, y, CAT_HEAD)
    if eyes in CAT_EYES:
        rows = CAT_EYES[eyes]
        for ex in (x + 3, x + 8):
            for j, r in enumerate(rows):
                for i, c in enumerate(r):
                    cv.put(ex + i, y + 4 + j, c)
    elif eyes == "happy":  # ^ ^
        for ex in (x + 1, x + 8):
            cv.put(ex, y + 6, "e"); cv.put(ex + 1, y + 5, "e"); cv.put(ex + 2, y + 5, "e"); cv.put(ex + 3, y + 6, "e")
    elif eyes == "closed":  # peaceful u u
        for ex in (x + 1, x + 8):
            cv.put(ex, y + 5, "m"); cv.put(ex + 1, y + 6, "l"); cv.put(ex + 2, y + 6, "l"); cv.put(ex + 3, y + 5, "m")
    if mouth:  # tiny open meow
        cv.put(x + 6, y + 8, "k")


def cat_tail(cv, pts, tip=2):
    for i, (x, y) in enumerate(pts):
        cv.put(x, y, "w" if i >= len(pts) - tip else ("m" if i % 3 == 1 else "f"))


def finish(cv, fx):
    cv.dx = cv.dy = 0
    for p in fx:
        cv.effect(*p)
    return cv.outline()


def sparkle_fx(x, y):
    return [(x, y - 1, "*"), (x - 1, y, "*"), (x, y, "*"), (x + 1, y, "*"), (x, y + 1, "*")]


# ---- sitting-pretty kitty (front view): head cols 7-19 rows 1-10, body rows 11-22
SIT_BODY = [
    "...fffffffff...",
    "..fmmfwwwfmmf..",
    "..mmfwwwwwfmm..",
    ".fmmfwwwwwfmmf.",
    ".fmffwwwwwffmf.",
    ".fmfffwwwfffmf.",
    "ffmmfffwfffmmff",
    "fmffkffkffkffmf",
    "fmffkffkffkffmf",
    "ffffkffkffkffff",
    "fffffwwkwwfffff",
    ".ffffwwkwwffff.",
]
SIT_TAIL = [(20, 21), (21, 22), (22, 22), (23, 21), (24, 20), (24, 19), (23, 18)]
SIT_TAIL2 = [(20, 21), (21, 22), (22, 22), (23, 21), (24, 20), (25, 19), (25, 18)]


def cat_sit(eyes="open", tail=SIT_TAIL, fx=(), paws_up=False, gdy=0, mouth=False):
    cv = Canvas(28, 24)
    cv.dy = gdy
    cat_tail(cv, tail)
    cv.mask(6, 11, SIT_BODY)
    if paws_up:
        cv.rect(11, 21, 15, 22, "f"); cv.put(13, 21, "k"); cv.put(13, 22, "k")
        for x, y in [(8, 13), (7, 12), (6, 11), (5, 10)]:
            cv.put(x, y, "m")
        cv.rect(4, 8, 5, 9, "w")
        for x, y in [(18, 13), (19, 12), (20, 11), (21, 10)]:
            cv.put(x, y, "m")
        cv.rect(21, 8, 22, 9, "w")
    cat_head(cv, 7, 1, eyes, mouth)
    return finish(cv, fx)


# ---- side-view trot (faces right): body cols 4-17, head cols 14-26
SIDE_BODY = [
    "...mmmmmmmmm..",
    ".mmmmmmmmmmmm.",
    "mmmmmmmmmmmmmf",
    "ffffffffffffff",
    "ffffffffffffwf",
    "fffffffffffwwf",
    ".ffffffffffwf.",
    "..ffffffffff..",
]
TAIL_UP = [(4, 14), (3, 13), (2, 12), (2, 11), (2, 10), (3, 9), (4, 8)]
TAIL_SWAY = [(4, 14), (3, 13), (3, 12), (2, 11), (2, 10), (2, 9), (3, 8)]
TAIL_CURL = [(4, 14), (3, 13), (2, 12), (2, 11), (2, 10), (3, 9), (4, 9), (5, 10)]
TAIL_WIGGLE = [(4, 15), (3, 14), (3, 13), (4, 12), (4, 11), (3, 10), (3, 9)]

# (x, bottom) for back-far, back-near, front-far, front-near
LEGSETS = {
    0: [(7, 22), (9, 22), (13, 22), (15, 22)],
    1: [(5, 22), (9, 22), (12, 22), (16, 22)],
    2: [(7, 21), (8, 22), (13, 22), (14, 21)],
    3: [(9, 22), (5, 22), (16, 22), (12, 22)],
    4: [(8, 22), (7, 21), (14, 21), (13, 22)],
    5: [(6, 20), (9, 20), (13, 20), (16, 20)],  # tucked mid-hop
}


def cat_walk(legset=0, tail=TAIL_UP, eyes="open", gdy=0, mouth=False, fx=(), crouch=0, bat=False):
    cv = Canvas(28, 24)
    cv.dy = gdy
    cat_tail(cv, [(x, y + crouch) for x, y in tail])
    top = 12 + crouch
    cv.mask(4, top, SIDE_BODY)
    leg_top = top + len(SIDE_BODY)
    for i, (x, b) in enumerate(LEGSETS[legset]):
        if bat and i == 3:
            continue
        col = "m" if i % 2 else "f"
        for yy in range(leg_top - 1, b):
            cv.put(x, yy, col); cv.put(x + 1, yy, col)
        cv.put(x, b, "w"); cv.put(x + 1, b, "w")
    if bat:  # raised front white paw swiping forward
        for x, y in [(16, 19), (17, 19), (18, 18), (19, 18), (20, 17), (21, 17), (22, 16)]:
            cv.put(x, y, "m")
        cv.rect(23, 15, 24, 16, "w")
    cat_head(cv, 14, 3 + crouch, eyes, mouth)
    return finish(cv, fx)


# ---- cinnamon-roll sleeping loaf
LOAF = [
    "....mmmmmmmmm.....",
    "..mmmcmmmcmmmm....",
    ".mmmmmmmmmmmmmm...",
    "fffmmffffffffff...",
    "ffmfffffffffff....",
    "fmffmmmffffff.....",
    "fmfmfffmfffff.....",
    ".fmfmmfmffff......",
    "..ffffffffffff....",
]


def cat_sleep(fx):
    cv = Canvas(28, 24)
    cv.mask(3, 14, LOAF)
    cat_tail(cv, [(4, 22), (5, 22), (6, 22), (7, 22), (8, 22), (9, 22), (10, 22), (11, 22), (12, 22), (13, 22)], tip=3)
    cat_head(cv, 12, 11, "closed")
    cv.rect(16, 21, 17, 21, "w"); cv.rect(20, 21, 21, 21, "w")  # tucked paws under chin
    cv.rect(15, 22, 22, 22, "f"); cv.rect(16, 22, 17, 22, "w"); cv.rect(20, 22, 21, 22, "w")
    return finish(cv, fx)


# ---- scruff-held dangling kitty
DRAG_BODY = [
    "..fffff..",
    ".mmwwwmm.",
    "fmmwwwmmf",
    "fmmmwmmmf",
    "fmmmmmmmf",
    "fffffffff",
    ".fffffff.",
    ".fffffff.",
    "..fffff..",
]


def cat_drag(kick):
    cv = Canvas(28, 24)
    cat_tail(cv, [(17, 17), (18, 18), (19, 19), (19, 20), (20, 21)] if kick else
             [(17, 17), (18, 18), (18, 19), (17, 20), (17, 21)])
    cv.mask(9, 10, DRAG_BODY)
    for x, y in [(8, 12), (7, 13)]:
        cv.put(x, y, "m")
    cv.rect(6, 14, 7, 14, "w")
    for x, y in [(18, 12), (19, 13)]:
        cv.put(x, y, "m")
    cv.rect(19, 14, 20, 14, "w")
    a, b = (20, 21) if kick else (21, 20)
    for x, bot in ((10, a), (15, b)):
        for yy in range(19, bot):
            cv.put(x, yy, "f"); cv.put(x + 1, yy, "f")
        cv.put(x, bot, "w"); cv.put(x + 1, bot, "w")
    cat_head(cv, 7, 1, "wide", True)
    return finish(cv, [])


# ---- flying the shop jetpack (front view, centered on column 13 like the sit). It hangs upright from the
# pack: paws thrown up over its ears, forearms rising from behind its head, hind legs dangling apart. The
# pack is two tanks on its back, one showing either side of the torso with its inner edge shaded where it
# turns behind; the nozzles sit beside the hips, wide of the legs, and a g_jet_flame burns under each.
# Blue straps and an amber buckle cross the chest. The tail stays behind the pack: drawn beside the raised
# paws it read as a third arm. Every colour is already in CAT_PAL, which is full.
JET_TANK = [".ss..", "swssm", "swssm", "BBBBm", "ssssm", "ssssm", ".fff."]  # the left one; the right mirrors it
JET_BODY = [
    "..fffff..",
    ".mBwwwBm.",
    "fmBwwwBmf",
    "fmBBeBBmf",
    "fmBmwmBmf",
    "fffffffff",
    ".fffffff.",
]
JET_ARM = [(6, 6), (5, 5), (5, 4), (4, 3)]  # the left forearm, up to its paw at (3..4, 1..2)
JET_NOZZLES = [(6, 19), (20, 19)]  # center column and the row under each nozzle, where a flame's top row goes


def cat_hover(low):
    """low: the paw ("left" or "right" on screen) that sits a pixel lower, so the two frames wiggle them in turn"""
    cv = Canvas(28, 24)
    cv.mask(4, 12, JET_TANK)
    cv.mask(18, 12, [r[::-1] for r in JET_TANK])
    for side in ("left", "right"):
        X = (lambda x: x) if side == "left" else (lambda x: 26 - x)
        dip = 1 if side == low else 0
        for x, y in JET_ARM:
            cv.put(X(x), y, "m")
        for x in (3, 4):
            cv.put(X(x), 1 + dip, "w"); cv.put(X(x), 2 + dip, "w")
    cv.mask(9, 12, JET_BODY)
    for x in (10, 15):  # hind legs
        for yy in range(19, 22):
            cv.put(x, yy, "f"); cv.put(x + 1, yy, "f")
        cv.put(x, 22, "w"); cv.put(x + 1, 22, "w")
    cat_head(cv, 7, 3)
    return finish(cv, [])


# The jetpack's flame, one under each nozzle: white-hot at the nozzle, then pale yellow, yellow, orange, red
# edges and dark-red tips. Ordered short to long, which the engine relies on: hovering picks among the first
# three, the powered descent the middle three, braking after a toss the last three, in random order.
FLAME_PAL = {"W": "#FFFBE8", "Y": "#FFE98A", "y": "#FFC93C", "o": "#FF8C1A", "r": "#E8431E", "d": "#9E1D12"}
FLAMES = [
    [".WWW.", ".YWY.", ".yYy.", ".oyo.", "..r..", "..d.."],
    [".WWW.", ".YWYy", ".oYyo", "..yo.", "..or.", "...d."],
    [".WWW.", "yYWYy", "oyYyo", ".oyr.", ".r.o.", ".d.r.", "...d."],
    [".WWW.", "yYWYy", "oyWyo", "oyYyo", ".oyo.", ".ryr.", "..o..", "..r..", "..d.."],
    [".WWW.", "yYWYy", "oyWyo", "oyYyo", "royo.", ".ryo.", ".or..", ".r.o.", ".d.r.", "...d."],
    [".WWW.", "YWWWY", "yYWYy", "oyWyo", "oyYyo", "royor", ".oyo.", ".ryr.", ".ror.", "..o..", "..r..", ".d.r.",
     "...d."],
]


Z_SMALL = [(23, 8, "z"), (24, 8, "z"), (24, 9, "z"), (23, 10, "z"), (24, 10, "z")]
Z_BIG = [(24, 3, "Z"), (25, 3, "Z"), (26, 3, "Z"), (25, 4, "Z"), (24, 5, "Z"), (25, 5, "Z"), (26, 5, "Z")]

cat_anims = {
    "idle": [cat_sit(), cat_sit(eyes="closed", tail=SIT_TAIL2)],
    "walk": [cat_walk(1, TAIL_UP), cat_walk(2, TAIL_SWAY, gdy=-1),
             cat_walk(3, TAIL_CURL), cat_walk(4, TAIL_SWAY, gdy=-1)],
    "sit": [cat_sit(eyes="happy", mouth=True), cat_sit(eyes="happy", tail=SIT_TAIL2)],
    "cheer": [cat_sit(eyes="happy", paws_up=True, mouth=True, fx=sparkle_fx(25, 4)),
              cat_sit(eyes="happy", paws_up=True, gdy=-1, mouth=True, fx=sparkle_fx(2, 3))],
    "sleep": [cat_sleep(Z_SMALL), cat_sleep(Z_SMALL + Z_BIG)],
    "drag": [cat_drag(False), cat_drag(True)],
    # playful pounce for batting the real physics YarnBall (never draws its own yarn)
    "special": [cat_walk(0, TAIL_WIGGLE, eyes="wide", crouch=2),
                cat_walk(0, TAIL_UP, eyes="wide", crouch=2, bat=True),
                cat_walk(5, TAIL_CURL, eyes="happy", gdy=-2, mouth=True),
                cat_walk(0, TAIL_UP, eyes="happy", mouth=True, fx=sparkle_fx(26, 10))],
    "hover": [cat_hover("right"), cat_hover("left")],
}

YARN_PAL = {"k": "#0F172A", "y": "#0647D4", "B": "#2E97FA", "Y": "#8CC8FF"}
YARN_MASK = ["..kkkk..", ".k....k.", "k......k", "k......k", "k......k", "k......k", ".k....k.", "..kkkk.."]
YARN_INSIDE = [(2, 5), (1, 6), (0, 7), (0, 7), (0, 7), (0, 7), (1, 6), (2, 5)]  # inclusive x-span per row


def yarn_frame(f):
    """Clean symmetric circle; diagonal wound strands rotate one step per frame. Nothing outside the outline."""
    rows = []
    for y, (x0, x1) in enumerate(YARN_INSIDE):
        rows.append("".join("." if x < x0 or x > x1 else
                            ("k" if x in (x0, x1) or y in (0, 7) else "yBYB"[(x + y + f) % 4]) for x in range(8)))
    return rows


YARN = [yarn_frame(f) for f in range(4)]


def main():
    pets = [compile_pet("string-cat", 28, 24, CAT_PAL, cat_anims)]
    for P in PEOPLE:
        pets.append(compile_pet(P["id"], 24, 28, P["pal"], human_anims(P)))
    yarn = compile_yarn(YARN_PAL, YARN)
    flame = compile_fx("jet_flame", FLAME_PAL, FLAMES, 5, 13, JET_NOZZLES)
    emit_c_module(os.path.join(ROOT, "src/sprites_core_team.h"), os.path.join(ROOT, "src/sprites_core_team.c"),
                  "STRING_PETS_SPRITES_CORE_TEAM_H", pets, yarn, [flame])
    render_contact_sheet(os.path.join(ROOT, "art/preview_core_team.png"), pets, yarn, scale=4)
    print(f"ok: {len(pets)} pets + yarn + jetpack flame")


if __name__ == "__main__":
    main()

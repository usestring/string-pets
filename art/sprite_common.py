#!/usr/bin/env python3
"""Zero-dependency pixel-art compiler and PNG contact-sheet renderer for String Pets."""

import os
import struct
import zlib

ANIM_NAMES = ["idle", "walk", "sit", "cheer", "sleep", "drag", "special", "hover"]
ANIM_ENUMS = [
    "PET_ANIM_IDLE",
    "PET_ANIM_WALK",
    "PET_ANIM_SIT",
    "PET_ANIM_CHEER",
    "PET_ANIM_SLEEP",
    "PET_ANIM_DRAG",
    "PET_ANIM_SPECIAL",
    "PET_ANIM_HOVER",
]
# Animations a pet may leave out (0 frames): hover is String Cat flying its shop jetpack.
OPTIONAL_ANIMS = {"hover"}

# Tiny 3x5 bitmap font for contact-sheet labels (zero external deps)
FONT_3X5 = {
    "A": ["010", "101", "111", "101", "101"],
    "B": ["110", "101", "110", "101", "110"],
    "C": ["011", "100", "100", "100", "011"],
    "D": ["110", "101", "101", "101", "110"],
    "E": ["111", "100", "110", "100", "111"],
    "F": ["111", "100", "110", "100", "100"],
    "G": ["011", "100", "101", "101", "011"],
    "H": ["101", "101", "111", "101", "101"],
    "I": ["111", "010", "010", "010", "111"],
    "J": ["001", "001", "001", "101", "010"],
    "K": ["101", "101", "110", "101", "101"],
    "L": ["100", "100", "100", "100", "111"],
    "M": ["101", "111", "111", "101", "101"],
    "N": ["110", "101", "101", "101", "101"],
    "O": ["010", "101", "101", "101", "010"],
    "P": ["110", "101", "110", "100", "100"],
    "Q": ["010", "101", "101", "111", "011"],
    "R": ["110", "101", "110", "101", "101"],
    "S": ["011", "100", "010", "001", "110"],
    "T": ["111", "010", "010", "010", "010"],
    "U": ["101", "101", "101", "101", "111"],
    "V": ["101", "101", "101", "101", "010"],
    "W": ["101", "101", "111", "111", "101"],
    "X": ["101", "101", "010", "101", "101"],
    "Y": ["101", "101", "010", "010", "010"],
    "Z": ["111", "001", "010", "100", "111"],
    "0": ["111", "101", "101", "101", "111"],
    "1": ["010", "110", "010", "010", "111"],
    "2": ["110", "001", "010", "100", "111"],
    "3": ["110", "001", "010", "001", "110"],
    "4": ["101", "101", "111", "001", "001"],
    "5": ["111", "100", "110", "001", "110"],
    "6": ["011", "100", "111", "101", "111"],
    "7": ["111", "001", "010", "010", "010"],
    "8": ["111", "101", "111", "101", "111"],
    "9": ["111", "101", "111", "001", "110"],
    "-": ["000", "000", "111", "000", "000"],
    "_": ["000", "000", "000", "000", "111"],
    ":": ["000", "010", "000", "010", "000"],
    "?": ["110", "001", "010", "000", "010"],
    " ": ["000", "000", "000", "000", "000"],
}


def hex_to_rgba(h):
    """Convert '#RRGGBB' or '#RRGGBBAA' or None to (r, g, b, a)."""
    if h is None:
        return (0, 0, 0, 0)
    h = h.lstrip("#")
    if len(h) == 6:
        return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)
    if len(h) == 8:
        return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), int(h[6:8], 16))
    raise ValueError(f"Invalid hex color: {h}")


def compile_pet(pet_id, width, height, palette_map, animations):
    """
    Validate and compile one pet's ASCII art frames into palette-indexed byte lists.

    palette_map: dict mapping single character -> '#RRGGBB' (or None for transparent).
                 '.' is always mapped to index 0 (transparent).
    animations:  dict mapping anim_name in ANIM_NAMES -> list of ASCII frames
                 (each frame is list[str] of length `height`, each row length `width`).
    """
    char_to_idx = {".": 0}
    palette_rgba = [(0, 0, 0, 0)]
    for ch, color in palette_map.items():
        if ch == ".":
            continue
        if len(ch) != 1:
            raise ValueError(f"{pet_id}: palette key must be 1 char, got {ch!r}")
        if ch in char_to_idx:
            raise ValueError(f"{pet_id}: duplicate palette key {ch!r}")
        idx = len(palette_rgba)
        if idx >= 16:
            raise ValueError(f"{pet_id}: palette exceeds 16 entries (incl. transparent)")
        char_to_idx[ch] = idx
        palette_rgba.append(hex_to_rgba(color))
    while len(palette_rgba) < 16:
        palette_rgba.append((0, 0, 0, 0))

    compiled_anims = {}
    for anim in ANIM_NAMES:
        frames = animations.get(anim)
        if not frames and anim in OPTIONAL_ANIMS:
            compiled_anims[anim] = []
            continue
        if not frames or not (1 <= len(frames) <= 4):
            raise ValueError(f"{pet_id}.{anim}: must have 1..4 frames")
        out_frames = []
        for fi, grid in enumerate(frames):
            if len(grid) != height:
                raise ValueError(
                    f"{pet_id}.{anim}[{fi}]: expected {height} rows, got {len(grid)}"
                )
            buf = []
            non_transparent = 0
            for ri, row in enumerate(grid):
                if len(row) != width:
                    raise ValueError(
                        f"{pet_id}.{anim}[{fi}] row {ri}: expected width {width}, got {len(row)} ({row!r})"
                    )
                for ci, ch in enumerate(row):
                    if ch not in char_to_idx:
                        raise ValueError(
                            f"{pet_id}.{anim}[{fi}] ({ci},{ri}): unknown char {ch!r}"
                        )
                    idx = char_to_idx[ch]
                    if idx != 0:
                        non_transparent += 1
                    buf.append(idx)
            if non_transparent < 20:
                raise ValueError(
                    f"{pet_id}.{anim}[{fi}]: sprite looks empty ({non_transparent} pixels)"
                )
            out_frames.append(buf)
        compiled_anims[anim] = out_frames

    return {
        "id": pet_id,
        "c_ident": pet_id.replace("-", "_"),
        "width": width,
        "height": height,
        "palette": palette_rgba,
        "animations": compiled_anims,
    }


def compile_yarn(palette_map, frames, size=8):
    char_to_idx = {".": 0}
    palette_rgba = [(0, 0, 0, 0)]
    for ch, color in palette_map.items():
        if ch == ".":
            continue
        idx = len(palette_rgba)
        if idx >= 16:
            raise ValueError("yarn: palette exceeds 16 entries")
        char_to_idx[ch] = idx
        palette_rgba.append(hex_to_rgba(color))
    while len(palette_rgba) < 16:
        palette_rgba.append((0, 0, 0, 0))

    if len(frames) != 4:
        raise ValueError("yarn: expected 4 frames")
    out_frames = []
    for fi, grid in enumerate(frames):
        if len(grid) != size:
            raise ValueError(f"yarn[{fi}]: expected {size} rows, got {len(grid)}")
        buf = []
        for ri, row in enumerate(grid):
            if len(row) != size:
                raise ValueError(f"yarn[{fi}] row {ri}: expected {size} cols, got {len(row)}")
            for ch in row:
                buf.append(char_to_idx[ch])
        out_frames.append(buf)
    return {"size": size, "palette": palette_rgba, "frames": out_frames}


def compile_fx(name, palette_map, frames, width, height, at):
    """Compile an effect sprite with its own palette (1..8 frames, padded to `height` rows) that a pet wears:
    `at` = one (column, row) per copy worn (1..2), the wearer's sprite pixel that copy's top row's center
    column sits on."""
    if not 1 <= len(at) <= 2:
        raise ValueError(f"{name}: must have 1..2 anchors (PET_FX_MAX_ANCHORS in pet_types.h)")
    char_to_idx = {".": 0}
    palette_rgba = [(0, 0, 0, 0)]
    for ch, color in palette_map.items():
        char_to_idx[ch] = len(palette_rgba)
        palette_rgba.append(hex_to_rgba(color))
    if len(palette_rgba) > 16:
        raise ValueError(f"{name}: palette exceeds 16 entries")
    palette_rgba += [(0, 0, 0, 0)] * (16 - len(palette_rgba))
    if not 1 <= len(frames) <= 8:
        raise ValueError(f"{name}: must have 1..8 frames")
    out = []
    for fi, grid in enumerate(frames):
        if len(grid) > height or any(len(r) != width for r in grid):
            raise ValueError(f"{name}[{fi}]: rows must be {width} wide, at most {height} of them")
        grid = list(grid) + ["." * width] * (height - len(grid))
        out.append([char_to_idx[c] for row in grid for c in row])
    return {"name": name, "width": width, "height": height, "at": at, "palette": palette_rgba, "frames": out}


def emit_c_module(header_path, source_path, guard_name, pets, yarn=None, fx=()):
    """Emit clean C header + source files with const PetSpriteData structs."""
    os.makedirs(os.path.dirname(header_path), exist_ok=True)
    os.makedirs(os.path.dirname(source_path), exist_ok=True)

    h_lines = [
        f"#ifndef {guard_name}",
        f"#define {guard_name}",
        "",
        '#include "pet_types.h"',
        "",
    ]
    for p in pets:
        h_lines.append(f"extern const PetSpriteData g_sprite_{p['c_ident']};")
    if yarn is not None:
        h_lines.append("extern const YarnSpriteData g_yarn_sprite;")
    for e in fx:
        h_lines.append(f"extern const PetFxSprite g_{e['name']};")
    h_lines += ["", f"#endif /* {guard_name} */", ""]

    with open(header_path, "w", encoding="utf-8") as f:
        f.write("\n".join(h_lines))

    c_lines = [
        "/* Auto-generated by String Pets pixel-art compiler. Do not hand-edit. */",
        f'#include "{os.path.basename(header_path)}"',
        "",
    ]
    for p in pets:
        cid = p["c_ident"]
        w, h = p["width"], p["height"]
        for anim in ANIM_NAMES:
            for fi, buf in enumerate(p["animations"][anim]):
                c_lines.append(f"static const uint8_t s_{cid}_{anim}_{fi}[{w * h}] = {{")
                for r in range(h):
                    row_vals = ",".join(str(v) for v in buf[r * w : (r + 1) * w])
                    c_lines.append(f"    {row_vals},")
                c_lines.append("};")
        c_lines.append(f"const PetSpriteData g_sprite_{cid} = {{")
        c_lines.append(f'    .id = "{p["id"]}",')
        c_lines.append(f"    .width = {w},")
        c_lines.append(f"    .height = {h},")
        c_lines.append("    .palette = {")
        for r, g, b, a in p["palette"]:
            c_lines.append(f"        {{{r}, {g}, {b}, {a}}},")
        c_lines.append("    },")
        counts = ", ".join(str(len(p["animations"][a])) for a in ANIM_NAMES)
        c_lines.append(f"    .frame_counts = {{{counts}}},")
        c_lines.append("    .frames = {")
        for anim in ANIM_NAMES:
            fc = len(p["animations"][anim])
            ptrs = [f"s_{cid}_{anim}_{fi}" if fi < fc else "NULL" for fi in range(4)]
            c_lines.append("        {" + ", ".join(ptrs) + "},")
        c_lines.append("    },")
        c_lines.append("};")
        c_lines.append("")

    if yarn is not None:
        sz = yarn["size"]
        for fi, buf in enumerate(yarn["frames"]):
            c_lines.append(f"static const uint8_t s_yarn_frame_{fi}[{sz * sz}] = {{")
            for r in range(sz):
                row_vals = ",".join(str(v) for v in buf[r * sz : (r + 1) * sz])
                c_lines.append(f"    {row_vals},")
            c_lines.append("};")
        c_lines.append("const YarnSpriteData g_yarn_sprite = {")
        c_lines.append(f"    .size = {sz},")
        c_lines.append("    .palette = {")
        for r, g, b, a in yarn["palette"]:
            c_lines.append(f"        {{{r}, {g}, {b}, {a}}},")
        c_lines.append("    },")
        c_lines.append("    .frame_count = 4,")
        c_lines.append("    .frames = {s_yarn_frame_0, s_yarn_frame_1, s_yarn_frame_2, s_yarn_frame_3},")
        c_lines.append("};")
        c_lines.append("")

    for e in fx:
        w, h = e["width"], e["height"]
        for fi, buf in enumerate(e["frames"]):
            c_lines.append(f"static const uint8_t s_{e['name']}_{fi}[{w * h}] = {{")
            for r in range(h):
                c_lines.append("    " + ",".join(str(v) for v in buf[r * w : (r + 1) * w]) + ",")
            c_lines.append("};")
        c_lines.append(f"const PetFxSprite g_{e['name']} = {{")
        c_lines.append(f"    .width = {w},")
        c_lines.append(f"    .height = {h},")
        c_lines.append(f"    .anchor_count = {len(e['at'])},")
        c_lines.append("    .at = {" + ", ".join(f"{{{x}, {y}}}" for x, y in e["at"]) + "},")
        c_lines.append("    .palette = {")
        for r, g, b, a in e["palette"]:
            c_lines.append(f"        {{{r}, {g}, {b}, {a}}},")
        c_lines.append("    },")
        c_lines.append(f"    .frame_count = {len(e['frames'])},")
        c_lines.append("    .frames = {" + ", ".join(f"s_{e['name']}_{fi}" for fi in range(len(e["frames"]))) + "},")
        c_lines.append("};")
        c_lines.append("")

    with open(source_path, "w", encoding="utf-8") as f:
        f.write("\n".join(c_lines))


def _write_png(path, width, height, rgba_bytes):
    """Write an RGBA PNG file using only Python stdlib."""
    def chunk(tag, data):
        return (
            struct.pack(">I", len(data))
            + tag
            + data
            + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        )

    raw = bytearray()
    stride = width * 4
    for y in range(height):
        raw.append(0)  # filter type 0 (None)
        raw.extend(rgba_bytes[y * stride : (y + 1) * stride])

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    png = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", ihdr)
        + chunk(b"IDAT", zlib.compress(bytes(raw), 6))
        + chunk(b"IEND", b"")
    )
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(png)


def _draw_text(canvas, cw, ch, x, y, text, color, scale=2):
    r, g, b, a = color
    cx = x
    for ch_char in text.upper():
        glyph = FONT_3X5.get(ch_char, FONT_3X5[" "])
        for gy, row in enumerate(glyph):
            for gx, bit in enumerate(row):
                if bit == "1":
                    for sy in range(scale):
                        for sx in range(scale):
                            px = cx + gx * scale + sx
                            py = y + gy * scale + sy
                            if 0 <= px < cw and 0 <= py < ch:
                                off = (py * cw + px) * 4
                                canvas[off : off + 4] = bytes((r, g, b, a))
        cx += 4 * scale


def render_contact_sheet(png_path, pets, yarn=None, scale=4):
    """Render an upscaled nearest-neighbor PNG sheet of all pets + frames for visual QA."""
    cell_w = 30 * scale
    cell_h = 30 * scale
    label_w = 170
    pad = 10
    header_h = 34

    # Columns: IDLE(2), WALK(4), SIT(2), CHEER(2), SLEEP(2), DRAG(2), SPECIAL(4), HOVER(3) = 21 cols
    col_specs = [
        ("idle", 0), ("idle", 1),
        ("walk", 0), ("walk", 1), ("walk", 2), ("walk", 3),
        ("sit", 0), ("sit", 1),
        ("cheer", 0), ("cheer", 1),
        ("sleep", 0), ("sleep", 1),
        ("drag", 0), ("drag", 1),
        ("special", 0), ("special", 1), ("special", 2), ("special", 3),
        ("hover", 0), ("hover", 1), ("hover", 2),
    ]
    cols = len(col_specs)
    rows = len(pets) + (1 if yarn is not None else 0)
    img_w = label_w + cols * (cell_w + pad) + pad
    img_h = header_h + rows * (cell_h + pad) + pad

    canvas = bytearray(img_w * img_h * 4)
    # Soft neutral slate checkerboard background so both light & dark pixels pop clearly
    for y in range(img_h):
        for x in range(img_w):
            off = (y * img_w + x) * 4
            if y < header_h or x < label_w:
                canvas[off : off + 4] = bytes((24, 28, 38, 255))
            else:
                checker = ((x // 8) + (y // 8)) % 2
                c = 236 if checker == 0 else 222
                canvas[off : off + 4] = bytes((c, c, c + 4, 255))

    # Column headers
    for ci, (aname, fi) in enumerate(col_specs):
        hx = label_w + pad + ci * (cell_w + pad) + 4
        _draw_text(canvas, img_w, img_h, hx, 10, f"{aname[:4]}{fi}", (180, 210, 255, 255), scale=2)

    def blit_sprite(buf, sw, sh, palette, bx, by, s):
        for py in range(sh):
            for px in range(sw):
                idx = buf[py * sw + px]
                if idx == 0:
                    continue
                r, g, b, a = palette[idx]
                if a == 0:
                    continue
                for dy in range(s):
                    for dx in range(s):
                        tx = bx + px * s + dx
                        ty = by + py * s + dy
                        if 0 <= tx < img_w and 0 <= ty < img_h:
                            off = (ty * img_w + tx) * 4
                            canvas[off : off + 4] = bytes((r, g, b, 255))

    for ri, p in enumerate(pets):
        ry = header_h + pad + ri * (cell_h + pad)
        _draw_text(canvas, img_w, img_h, 12, ry + cell_h // 2 - 6, p["id"][:16], (240, 244, 252, 255), scale=2)
        sw, sh = p["width"], p["height"]
        for ci, (aname, fi) in enumerate(col_specs):
            frames = p["animations"][aname]
            if fi >= len(frames):
                continue
            cx = label_w + pad + ci * (cell_w + pad) + (cell_w - sw * scale) // 2
            cy = ry + (cell_h - sh * scale) // 2
            blit_sprite(frames[fi], sw, sh, p["palette"], cx, cy, scale)

    if yarn is not None:
        ry = header_h + pad + len(pets) * (cell_h + pad)
        _draw_text(canvas, img_w, img_h, 12, ry + cell_h // 2 - 6, "yarn-ball", (120, 190, 255, 255), scale=2)
        sz = yarn["size"]
        for fi in range(4):
            cx = label_w + pad + fi * (cell_w + pad) + (cell_w - sz * scale * 2) // 2
            cy = ry + (cell_h - sz * scale * 2) // 2
            blit_sprite(yarn["frames"][fi], sz, sz, yarn["palette"], cx, cy, scale * 2)

    _write_png(png_path, img_w, img_h, canvas)

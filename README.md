# String Pets

Ultra-lightweight native macOS desktop pets for the String team: **String Cat** (with its yarn ball) plus all 17 teammates in handcrafted pixel art.

Website: [pet.usestring.ai](https://pet.usestring.ai)

Pure Objective-C/C (AppKit + QuartzCore). Zero Electron, zero WebView, zero runtime dependencies.

- **CPU:** `0.30%` walking (12 FPS) · `0.12%` idle (3 FPS) · `0.08%` asleep (1 FPS) · `0.0%` when screen is locked
- **Low Power Mode or a hot Mac:** walking (8 FPS) · idle (1.5 FPS) · 1 FPS when critically hot
- **Memory:** `9.6 MB` (2 pets) · `11.7 MB` (all 18 pets at once)
- **App size:** `~140 KB` zipped (`arm64` + `x86_64` universal)

## Install (macOS 11+)

One command — compiles locally in ~1 second (no Gatekeeper warnings, no `sudo`) and launches String Cat + Rohit by default:

```bash
curl -fsSL https://pet.usestring.ai/download | bash
```

### For AI Agents (Claude Code, Codex, Antigravity, etc.)

If a teammate asks you to install or update **String Pets**, run:

```bash
curl -fsSL https://pet.usestring.ai/download | bash
```

This installs `~/Applications/StringPets.app` and the `string-pets` CLI, runs `--selftest`, and launches the app in the menu bar (String Cat + Rohit by default; change with `string-pets me <id>`).

The installer sends its OS version and CPU type (`uname -srm`) to pet.usestring.ai so we can count installs by OS. To turn that off, run `curl -fsSL https://pet.usestring.ai/download | DO_NOT_TRACK=1 bash`.

## CLI

```bash
string-pets                     # launch in the menu bar
string-pets list                # list all 18 pets
string-pets me <pet-id>         # set your personal pet for "Cat + Me"
string-pets --pet all           # spawn all 18 pets (Full Chaos)
string-pets --pet string-cat --pet logan --scale 3
string-pets status              # show PID, live CPU/RAM, and personal pet
string-pets update              # pull latest sprites/quotes and rebuild
string-pets stop                # quit cleanly
string-pets uninstall           # remove app, CLI, and local clone
```

## Controls

- **Menu bar cat icon:** toggle pets, squad presets (`String Cat Only`, `Cat + Me`, `Founders`, `Engineering`, `Growth`, `Full Chaos`), Toss Yarn Ball, Encourage Now, scale (`2x`/`3x`/`4x`), encouragement cadence, window perching, Quiet/Focus mode, and live CPU/RAM/FPS readout.
- **Click** a pet to cheer + get a line of encouragement (or cat noises from String Cat).
- **Double-click** for its special move (String Cat bats the yarn ball).
- **Drag & toss** a pet onto the Dock floor or onto the top edge of any window.
- **Drop a pet on the Bin** in the Dock to throw it away: a different person drops in to take its place.
- A pet sitting on a window **rides along** when you drag or move that window.
- **Right-click** a pet for quick actions (Encourage, Nap/Wake, Toss Yarn, Switch Pet, Dismiss).
- **Shop** (menu bar): playing earns coins (a click, a toss or batting the yarn pays 1 coin, at most one of each every 3 seconds, plus 1 coin per 15 seconds a pet is awake). 100 coins buy String Cat a jetpack: tossed or dropped, it hovers for 10 to 30 seconds, then floats down. Hovering runs at the walking rate (12 FPS, 8 in Low Power Mode). Untick it in the Shop to take it off.

## Develop

```bash
make package          # builds dist/StringPets.app (universal arm64 + x86_64, ad-hoc signed)
./build/StringPets --selftest
./build/StringPets --bench 5 --bench-mode walk   # also idle, sleep, auto
```

- Sprites live in `art/gen_core_team.py` and `art/gen_growth_team.py` (compile to `src/sprites_*.c`).
- Encouragement lines live in `src/pet_quotes.c` (12 lines per pet; cat noises for String Cat).
- Launch video pipeline lives in `video/` (`python3 export_assets.py && python3 gen_audio.py && bun render.mjs`).
- The website and the `/download` installer endpoint live in `site/` (see `site/README.md`).

# String Pets - Personality & Encouragement Guide

Source of truth: `src/pet_quotes.c` (12 lines per pet, 216 total, ASCII only, 1-2 sentences, ~45-80 chars).
Registry: `src/pet_registry.c` (`g_all_pets[]`, canonical order, `pet_find_by_id`).

**Voice rule:** casual, natural things each teammate would actually say at your desk — no fortune-cookie proverbs, no typing-style caricature, and no customer names, revenue, internal emails, HR details, or confidential internals. String Cat only makes cat noises. Every line should be fine to pop up during a screen share.

Each bank mixes: shipping momentum, debugging grit, breaks and hydration, cheering wins, and signature hobby nods.

| ID | Name / Role | Angle | Sample lines |
|---|---|---|---|
| `string-cat` | String Cat / Mascot | Cat noises only (it's a cat!) | `"meow."` / `"mrrp?"` / `"purrrrr..."` / `"ek-ek-ek!"` |
| `rohit` | Rohit Shenoy / CEO | High agency, anti-red-tape, fast shipping | `"Don't wait for permission. If it helps, just go build it."` / `"Skip the meeting. Build it and show me."` |
| `logan` | Logan Harless / CTO | Saving tokens, productivity, keeping context lean | `"Did you really need Opus for that?"` / `"Clear your context window before it turns into total soup."` |
| `bruce` | Bruce Magness / Chief of Staff | Team glue and hype-man; boxing, hosting, poker, String Olympics | `"Big win today. Drinks are on me tonight."` / `"Hey, anything annoying getting in your way? Dump it on me."` |
| `robert` | Robert Longwell / Head of Sales | High energy, workouts, NYC dinners, playlists | `"Put on a good playlist and lock in."` / `"Ship this and we're celebrating at a seriously good dinner spot."` |
| `tufayl` | Tufayl Rahman / MTS | Dry deadpan systems builder; AI papers, local-first, Krillion | `"Compiled on the first try? Suspicious."` / `"Go read the actual paper, not the Twitter thread about it."` |
| `dias` | Dias Khalniyasov / MTS | Calm analytical strategist; Dota mindset, evals, pipelines | `"Relax, don't tilt. Check the logs first."` / `"Let's actually measure it before we spend an hour arguing about it."` |
| `sergiy` | Sergiy / MTS (Classified) | Evidence-first, deadpan high-standards mentor | `"Check the headers. Always the headers."` / `"That fix is clean. I have nothing to add, which is a compliment."` |
| `ashbin` | Ashbin Rai / MTS | Gym, lifting, posture, hydration, sleep, health | `"Finish this up and let's go hit a lift."` / `"Sit up straight! I can see that shrimp posture from over here."` |
| `jonathan` | Jonathan Mascarenhas / MTS | Methodical, exact numbers, dependable | `"Bring the receipts, not the vibes."` / `"Isolate it first, prove why it broke, then fix it."` |
| `brian` | Brian Zhou / Growth | Attention to detail, food, next meal, sweet treats, matcha | `"Wait, what are we eating after this?"` / `"Hold on, is that button 1px off? Okay fine, I'll look away. Almost."` |
| `arya` | Arya Alikhani / MTS | Being the underdog and beating the giants | `"Go ruin some giant company's roadmap today."` / `"They spent millions building that wall and you just walked around it."` |
| `josh` | Josh Parmar / Growth | Upbeat scrappy experimenter, chasing number one | `"Try the weird idea. See what happens."` / `"When we hit number one, I'm going to be the loudest person in the room."` |
| `yash` | Yash Pandya / Growth | Curious researcher, storytelling, food recs, nature, Philly grit | `"Ask the dumb question. Everyone's wondering it."` / `"Huge win! Okay, I owe you my top food rec in the city."` |
| `laika` | Laika Patel / Growth | User clarity, polish, story flow, cafe breaks, Austin warmth | `"Read it out loud. If it flows, ship it."` / `"Take a quick cafe break. Five minutes away and you'll spot the fix."` |
| `ashish` | Ashish Kolli / Growth | Real-world end-to-end UX, cycling, camera, making | `"Forget the mockup. Click through it yourself."` / `"Prototype it ugly first, try it for real, then make it look nice."` |
| `brenna` | Brenna Ren / Growth | Live demos, puzzles, baking, drawing, calm step-by-step | `"Skip the slides. Show a live demo instead."` / `"Ooh, nice! That definitely earns a celebratory pastry."` |
| `mark` | Mark Murdock (Kram) / Marketing | Punchy copy, trying firsts, sci-fi, slow runs, breakfast burritos | `"Cut the jargon. Say the real thing plainly."` / `"Big win! Go reward yourself with a massive breakfast burrito."` |

## Registry notes
- Accent colors are curated per person (outfit or brand cues); String Cat uses String Bright Blue `#2E97FA`.
- Sergiy's display name is first-name only with role "Member of Technical Staff (Classified)", matching the intentionally private landing-page entry.
- Sprite symbols expected from art workers: `g_sprite_<id with '-' -> '_'>` declared in `sprites_core_team.h` (string_cat through jonathan) and `sprites_growth_team.h` (brian through mark). The registry includes both headers, so either split works as long as every symbol is declared in one of them.

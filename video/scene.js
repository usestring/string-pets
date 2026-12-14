// String Pets launch film — deterministic Canvas2D scene. window.renderFrame(i) @ 60fps, 29.0s.
// Five beats: chase · team · three panels · optimization · download.
(() => {
"use strict";
const W = 1920, H = 1080, FPS = 60, DURATION = 29.0;
const PAPER = "#F7F7F5", INK = "#111318", RULE = "#E2E2DC", HAIR = "#E4E4DF", COBALT = "#0647D4";
const NIGHT = "#0D1017", NIGHT_RULE = "#23293A", MUTED = "#6B6E76";
const SANS = '"SF Pro Display", -apple-system, BlinkMacSystemFont, "Helvetica Neue", sans-serif';
const SANS_T = '"SF Pro Text", -apple-system, BlinkMacSystemFont, "Helvetica Neue", sans-serif';
const cv = document.getElementById("stage");
const ctx = cv.getContext("2d");
const A = window.ASSETS;
const PETS = {}; A.pets.forEach(p => PETS[p.id] = p);

// ---------- math ----------
const clamp = (v, a = 0, b = 1) => Math.max(a, Math.min(b, v));
const lerp = (a, b, t) => a + (b - a) * t;
const prog = (t, a, b) => clamp((t - a) / (b - a));
const easeOutQuart = t => 1 - Math.pow(1 - t, 4);
const easeInOutCubic = t => t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2;
const R = Math.round;

// ---------- sprites: 1x canvases, drawn with smoothing OFF at integer scale + integer coords ----------
function bake(str, w, h, pal) {
  const c = document.createElement("canvas"); c.width = w; c.height = h;
  const g = c.getContext("2d"); const img = g.createImageData(w, h);
  for (let i = 0; i < w * h; i++) {
    const col = pal[parseInt(str[i], 16)];
    img.data[i * 4] = col[0]; img.data[i * 4 + 1] = col[1]; img.data[i * 4 + 2] = col[2]; img.data[i * 4 + 3] = col[3];
  }
  g.putImageData(img, 0, 0); return c;
}
const SPR = {};
A.pets.forEach(p => { SPR[p.id] = {}; for (const a in p.anims) SPR[p.id][a] = p.anims[a].map(f => bake(f, p.width, p.height, p.palette)); });
const YARN = A.yarn.frames.map(f => bake(f, A.yarn.size, A.yarn.size, A.yarn.palette));
const YS = A.yarn.size;

const ANIM_FPS = { idle: 2, walk: 8, sit: 1.5, cheer: 5, sleep: 1, drag: 6, special: 5 };
const frameOf = (id, anim, t) => Math.floor(Math.max(0, t) * ANIM_FPS[anim]) % SPR[id][anim].length;
// Pet anchored at bottom-centre (x, y).
function pet(id, anim, t, x, y, s, alpha = 1, fr = null) {
  const p = PETS[id]; const f = fr === null ? frameOf(id, anim, t) : fr;
  const img = SPR[id][anim][f % SPR[id][anim].length];
  ctx.save(); ctx.imageSmoothingEnabled = false; ctx.globalAlpha *= alpha;
  ctx.drawImage(img, R(x - p.width * s / 2), R(y - p.height * s), p.width * s, p.height * s);
  ctx.restore();
}
// Yarn anchored at bottom-centre; frame follows distance rolled.
function yarn(x, y, s, dist, alpha = 1) {
  const f = ((Math.floor(dist / (s * 3)) % 4) + 4) % 4;
  ctx.save(); ctx.imageSmoothingEnabled = false; ctx.globalAlpha *= alpha;
  ctx.drawImage(YARN[f], R(x - YS * s / 2), R(y - YS * s), YS * s, YS * s); ctx.restore();
}
// Light pixel thread trailing on the floor behind the yarn.
function thread(x0, x1, y, s, alpha) {
  if (x1 <= x0) return;
  ctx.save(); ctx.fillStyle = "#2E97FA";
  const len = x1 - x0;
  // start on the first whole cell inside the trail so the tail fades to exactly 0 (no detached square)
  for (let x = Math.ceil(x0 / s) * s; x + s <= x1; x += s) {
    const k = clamp((x - x0) / len);        // 0 at the tail -> 1 at the ball
    ctx.globalAlpha = alpha * k * k * 0.55;
    ctx.fillRect(x, y - s, s, s);
  }
  ctx.restore();
}

// ---------- type ----------
function text(str, x, y, { w = 600, px = 32, color = INK, align = "left", alpha = 1, fam = SANS, track = 0, tabular = false } = {}) {
  if (alpha <= 0) return;
  ctx.save(); ctx.font = `${w} ${px}px ${fam}`; ctx.fillStyle = color; ctx.textAlign = align; ctx.textBaseline = "alphabetic";
  ctx.globalAlpha *= alpha; ctx.letterSpacing = R(track * px * 100) / 100 + "px";
  if (tabular) ctx.fontVariantNumeric = "tabular-nums";
  ctx.fillText(str, R(x), R(y)); ctx.restore();
}
function measure(str, w, px, fam = SANS, track = 0) {
  ctx.save(); ctx.font = `${w} ${px}px ${fam}`; ctx.letterSpacing = R(track * px * 100) / 100 + "px";
  const m = ctx.measureText(str).width; ctx.restore(); return m;
}
function wrap(str, maxW, w, px, fam) {
  const words = str.split(" "); const lines = []; let cur = "";
  for (const wd of words) { const s = cur ? cur + " " + wd : wd; if (measure(s, w, px, fam) > maxW && cur) { lines.push(cur); cur = wd; } else cur = s; }
  if (cur) lines.push(cur); return lines;
}
const rrect = (x, y, w, h, r) => { ctx.beginPath(); ctx.roundRect(x, y, w, h, r); };
const fill = c => { ctx.fillStyle = c; ctx.fillRect(0, 0, W, H); };
const hline = (x0, x1, y, c) => { ctx.fillStyle = c; ctx.fillRect(R(x0), R(y), R(x1 - x0), 1); };

// ---------- UI pieces ----------
// Matches the app's SpeechBubble: white rounded card, downward triangular tail, no header.
function bubble(str, cx, tipY, p, maxW = 380, minX = -1e9, maxX = 1e9) {
  if (p <= 0) return;
  const px = 24, padX = 20, padY = 16, lh = 31;
  const lines = wrap(str, maxW - padX * 2, 500, px, SANS_T);
  const tw = Math.max(...lines.map(l => measure(l, 500, px, SANS_T)));
  const bw = R(tw + padX * 2), bh = R(lines.length * lh + padY * 2 - 4), tail = 12;
  const bx = R(clamp(cx - bw / 2, minX, maxX - bw)), by = R(tipY - tail - bh);
  const e = easeOutQuart(clamp(p));
  ctx.save(); ctx.globalAlpha *= clamp(p * 1.6);
  ctx.translate(cx, tipY); ctx.scale(lerp(0.92, 1, e), lerp(0.92, 1, e)); ctx.translate(-cx, -tipY + (1 - e) * 8);
  const tx = R(clamp(cx, bx + 24, bx + bw - 24));
  ctx.beginPath(); ctx.roundRect(bx, by, bw, bh, 14);
  ctx.moveTo(tx - 10, by + bh); ctx.lineTo(tx, by + bh + tail); ctx.lineTo(tx + 10, by + bh);
  ctx.shadowColor = "rgba(17,19,24,0.10)"; ctx.shadowBlur = 18; ctx.shadowOffsetY = 4;
  ctx.fillStyle = "#FFFFFF"; ctx.fill(); ctx.shadowColor = "transparent";
  // hairline outline that flows into the tail
  ctx.beginPath(); ctx.moveTo(tx + 10, by + bh - 0.5);
  ctx.arcTo(bx + bw - 0.5, by + bh - 0.5, bx + bw - 0.5, by + 0.5, 14); ctx.arcTo(bx + bw - 0.5, by + 0.5, bx + 0.5, by + 0.5, 14);
  ctx.arcTo(bx + 0.5, by + 0.5, bx + 0.5, by + bh - 0.5, 14); ctx.arcTo(bx + 0.5, by + bh - 0.5, bx + bw, by + bh - 0.5, 14);
  ctx.lineTo(tx - 10, by + bh - 0.5); ctx.lineTo(tx, by + bh + tail - 1); ctx.closePath();
  ctx.strokeStyle = "#DCDCD6"; ctx.lineWidth = 1; ctx.stroke();
  lines.forEach((l, i) => text(l, bx + padX, by + padY + 22 + i * lh, { w: 500, px, fam: SANS_T, color: INK }));
  ctx.restore();
}
function cursor(x, y, pressed = 0, alpha = 1) {
  if (alpha <= 0) return;
  ctx.save(); ctx.globalAlpha *= alpha; ctx.translate(R(x), R(y)); const s = 1.4 * (1 - 0.1 * pressed); ctx.scale(s, s);
  ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(0, 24); ctx.lineTo(6, 18.5); ctx.lineTo(10.2, 27.5); ctx.lineTo(13.6, 26); ctx.lineTo(9.6, 17.2); ctx.lineTo(17, 17.2); ctx.closePath();
  ctx.shadowColor = "rgba(0,0,0,0.22)"; ctx.shadowBlur = 4; ctx.shadowOffsetY = 1.5;
  ctx.fillStyle = "#000"; ctx.fill(); ctx.shadowColor = "transparent"; ctx.lineWidth = 1.5; ctx.strokeStyle = "#FFF"; ctx.stroke();
  ctx.restore();
}

// ================= BEAT 1 — cat chasing yarn (0.0 – 4.0) =================
const B1_FLOOR = 760;
function beat1(t) {
  fill(PAPER);
  hline(0, W, B1_FLOOR, RULE);
  // yarn: rolls in from the left, gets batted at 2.0s, then speeds off the right edge
  const yx = t < 2.0 ? lerp(-80, 1060, easeInOutCubic(prog(t, 0.2, 2.0)) * 0.35 + prog(t, 0.2, 2.0) * 0.65)
                     : 1060 + Math.pow(t - 2.0, 1.6) * 620;
  thread(Math.max(-40, yx - 360), yx - 30, B1_FLOOR, 8, 1);
  yarn(yx, B1_FLOOR, 8, yx);
  // cat trots behind, hops + bats at ~1.7–2.2, then chases off
  const catX = t < 1.7 ? lerp(-260, 760, prog(t, 0.5, 1.7)) : t < 2.25 ? lerp(760, 880, easeOutQuart(prog(t, 1.7, 2.25))) : 880 + Math.pow(t - 2.25, 1.5) * 700;
  const hp = prog(t, 1.7, 2.25), hop = Math.sin(hp * Math.PI) * 72;
  let anim = "walk", fr = null;
  if (t >= 1.7 && t < 2.25) { anim = "special"; fr = hp < 0.5 ? 0 : hp < 0.8 ? 2 : 3; }
  pet("string-cat", anim, t, catX, B1_FLOOR - R(hop / 8) * 8, 8, 1, fr);
}

// ================= BEAT 2 — the whole team + title (4.0 – 10.0) =================
const B2_FLOOR = 770, B2_FRONT = 900, TEAM_S = 4;
const TEAM = A.pets.filter(p => p.id !== "string-cat").map(p => p.id);
// Cat + yarn settle as one pair, dead-centre on the foreground row.
const CAT_X = W / 2 - 52, YARN_REST = W / 2 + 70;
// 17 teammates evenly + symmetrically spaced on the back row (index 8 sits at W/2).
const TEAM_X = Array.from({ length: 17 }, (_, i) => R(W / 2 + (i - 8) * 105));
function beat2(t) {
  const lt = t - 4.0;
  fill(PAPER);
  hline(0, W, B2_FLOOR, RULE);
  hline(0, W, B2_FRONT, RULE);
  const out = 1 - prog(t, 9.55, 9.95);
  ctx.save(); ctx.globalAlpha = out;
  TEAM.forEach((id, i) => {
    const ph = (i * 0.37) % 1;
    const blink = ((lt + ph * 3.1) % 3.1) < 0.22;          // brief idle frame flip
    const fr = blink ? 1 : 0;
    const bob = Math.sin((lt + ph * 2) * 2.4) > 0.7 ? TEAM_S : 0;   // 1 sprite-pixel lift
    const ghost = id === "josh" ? 16 + (Math.sin(lt * 2.2) > 0 ? TEAM_S : 0) : 0;
    const cheer = lt > 1.25 && lt < 1.25 + 0.8 + ph * 0.6 && i % 3 === 0;
    pet(id, cheer ? "cheer" : "idle", lt + ph, TEAM_X[i], B2_FLOOR - bob - ghost, TEAM_S, 1, cheer ? null : fr);
  });
  // yarn rolls in across the front and settles (~5.2s)
  const yp = easeOutQuart(prog(t, 4.0, 5.2));
  const yx = lerp(-60, YARN_REST, yp);
  thread(Math.max(-40, yx - 260), yx - 20, B2_FRONT, 5, 1 - prog(t, 5.2, 6.0));
  yarn(yx, B2_FRONT, 5, yx);
  // String Cat trots in, then sits beside the yarn
  const cp = prog(t, 4.25, 5.55);
  const cx = lerp(-160, CAT_X, easeOutQuart(cp));
  pet("string-cat", cp < 1 ? "walk" : "sit", t, cx, B2_FRONT, 5);
  ctx.restore();
  // title
  const a = easeOutQuart(prog(t, 5.2, 6.0));
  const px = 104, tr = -0.03, w = 700;
  const s1 = "Introducing ", s2 = "String Pets";
  const w1 = measure(s1, w, px, SANS, tr), w2 = measure(s2, w, px, SANS, tr);
  const x0 = (W - w1 - w2) / 2, y = 330 + (1 - a) * 24;
  text(s1, x0, y, { w, px, track: tr, alpha: a * out });
  text(s2, x0 + w1, y, { w, px, track: tr, color: COBALT, alpha: a * out });
}

// ================= BEAT 3 — three panels (10.0 – 19.5) =================
const PM = 100, PG = 32, PW = R((W - PM * 2 - PG * 2) / 3), PH = 700, PY = 190;
const PANEL_T = [10.2, 12.6, 15.0];
const LABELS = ["Toss & perch", "Click to talk", "Play with yarn"];
const STAGE_H = 560;          // illustration area height inside each panel; label sits below
function panelFrame(i, t, draw) {
  const t0 = PANEL_T[i]; const e = easeOutQuart(prog(t, t0, t0 + 0.7));
  if (e <= 0) return;
  const x = PM + i * (PW + PG), y = R(PY + (1 - e) * 28);
  ctx.save(); ctx.globalAlpha = e;
  rrect(x, y, PW, PH, 20);
  ctx.shadowColor = "rgba(17,19,24,0.04)"; ctx.shadowBlur = 24; ctx.shadowOffsetY = 6;
  ctx.fillStyle = "#FFFFFF"; ctx.fill(); ctx.shadowColor = "transparent";
  ctx.save(); rrect(x, y, PW, PH, 20); ctx.clip();
  draw(x, y, t - t0);
  ctx.restore();
  rrect(x + 0.5, y + 0.5, PW - 1, PH - 1, 20); ctx.strokeStyle = HAIR; ctx.lineWidth = 1; ctx.stroke();
  hline(x, x + PW, y + STAGE_H, HAIR);
  text(LABELS[i], x + 40, y + STAGE_H + 86, { w: 600, px: 40, track: -0.02 });
  ctx.restore();
}
// Panel 1: cursor grabs Rohit and tosses him onto a window's top edge.
function panelToss(x, y, lt) {
  const floor = y + 470;
  const win = { x: x + 232, y: y + 210, w: 280, h: 200 };
  // window silhouette: quiet top bar + traffic dots, nothing else
  rrect(win.x, win.y, win.w, win.h, 10); ctx.fillStyle = "#FAFAF8"; ctx.fill();
  ctx.strokeStyle = "#DADAD4"; ctx.lineWidth = 1; rrect(win.x + 0.5, win.y + 0.5, win.w - 1, win.h - 1, 10); ctx.stroke();
  hline(win.x, win.x + win.w, win.y + 30, "#E6E6E1");
  ["#FF5F57", "#FEBC2E", "#28C840"].forEach((c, k) => { ctx.beginPath(); ctx.arc(win.x + 18 + k * 18, win.y + 15, 5, 0, Math.PI * 2); ctx.fillStyle = c; ctx.fill(); });
  hline(x + 40, x + PW - 40, floor, RULE);
  const S = 5, start = { x: x + 120, y: floor }, lift = { x: x + 150, y: floor - 150 }, land = { x: win.x + 150, y: win.y + 4 };
  let px = start.x, py = start.y, anim = "idle", fr = null;
  const grab = 1.0, lifted = 1.55, release = 1.75, landT = 2.55;
  if (lt >= grab && lt < release) {
    const k = easeInOutCubic(prog(lt, grab, lifted)); px = lerp(start.x, lift.x, k); py = lerp(start.y, lift.y, k); anim = "drag";
  } else if (lt >= release && lt < landT) {
    const k = prog(lt, release, landT); px = lerp(lift.x, land.x, k); py = lerp(lift.y, land.y, k) - Math.sin(k * Math.PI) * 170; anim = "drag";
  } else if (lt >= landT) { px = land.x; py = land.y; anim = "sit"; }
  pet("rohit", anim, lt, px, py, S, 1, fr);
  // cursor: travel to Rohit, grab, drag, release with a small follow-through, then drift away
  let cx, cy, press = 0;
  const handle = { dx: -6, dy: -112 };
  if (lt < grab) { const k = easeInOutCubic(prog(lt, 0.15, grab)); cx = lerp(x + PW - 60, start.x + handle.dx, k); cy = lerp(y + 150, start.y + handle.dy, k); }
  else if (lt < release) { cx = px + handle.dx; cy = py + handle.dy; press = 1; }
  else { const k = easeOutQuart(prog(lt, release, release + 0.9)); cx = lerp(lift.x + handle.dx, lift.x + 70, k); cy = lerp(lift.y + handle.dy, lift.y - 160, k); }
  cursor(cx, cy, press, 1 - prog(lt, 3.4, 3.9));
}
// Panel 2: click Logan → he cheers, bubble with a real quote; then String Cat says meow.
function panelTalk(x, y, lt) {
  const floor = y + 470;
  hline(x + 40, x + PW - 40, floor, RULE);
  const lx = x + 236, catX = x + 410;
  const click = 0.6;
  const cheering = lt >= click && lt < click + 1.4;
  pet("logan", cheering ? "cheer" : "idle", lt, lx, floor, 6);
  const meowT = 3.9;
  pet("string-cat", lt > meowT && lt < meowT + 1.0 ? "idle" : "sit", lt, catX, floor, 4);
  const k = easeInOutCubic(prog(lt, 0.15, click));
  const cx = lerp(x + PW - 70, lx + 10, k), cy = lerp(y + 130, floor - 90, k);
  const away = easeOutQuart(prog(lt, click + 0.35, click + 1.2));
  cursor(cx + away * 60, cy + away * 70, lt >= click && lt < click + 0.18 ? 1 : 0, 1 - prog(lt, 2.4, 2.9));
  const headY = floor - 28 * 6 - 18;
  bubble("Did you really need Opus for that?", lx, headY, prog(lt, click + 0.06, click + 0.4) - prog(lt, 3.35, 3.65), 330, x + 28, x + PW - 28);
  bubble("meow.", catX, floor - 24 * 4 - 10, prog(lt, meowT, meowT + 0.35), 200, x + 28, x + PW - 28);
}
// Panel 3: String Cat crouches, bats the single yarn ball off the wall, hops.
function panelYarn(x, y, lt) {
  const floor = y + 470;
  hline(x + 40, x + PW - 40, floor, RULE);
  const S = 6, catX = x + 150, rest = x + 262, wall = x + PW - 40 - YS * S / 2;
  const cyc = 4.5, c = lt % cyc;
  const bat = 0.75, hitWall = 1.45, settle = 3.4;
  let yx;
  if (c < bat) yx = rest;
  else if (c < hitWall) yx = lerp(rest, wall, 1 - Math.pow(1 - prog(c, bat, hitWall), 1.4));
  else yx = lerp(wall, rest + 8, easeOutQuart(prog(c, hitWall, settle)));
  const dist = c < hitWall ? yx : 2 * wall - yx;
  yarn(yx, floor, S, dist);
  let anim = "idle", fr = null, hop = 0;
  if (c < bat) { anim = "special"; fr = c < bat * 0.5 ? 0 : 1; }
  else if (c < bat + 0.25) { anim = "special"; fr = 2; }
  else if (c < 2.6) { anim = "cheer"; const hp = ((c - bat - 0.25) % 0.6) / 0.6; hop = Math.sin(hp * Math.PI) * 30; }
  pet("string-cat", anim, lt, catX, floor - R(hop / S) * S, S, 1, fr);
}
function beat3(t) {
  fill(PAPER);
  const out = 1;
  ctx.save(); ctx.globalAlpha = out;
  panelFrame(0, t, panelToss); panelFrame(1, t, panelTalk); panelFrame(2, t, panelYarn);
  ctx.restore();
}

// ================= BEAT 4 — optimization (19.5 – 24.8) =================
const METRICS = [["0.3%", "CPU"], ["10 MB", "RAM"], ["140 KB", "App"]];
function beat4(t) {
  fill(NIGHT);
  const L = 160, Rr = W - 160, colW = (Rr - L) / 3;
  const h = easeOutQuart(prog(t, 19.9, 20.6));
  text("Resource optimized.", L, 300 + (1 - h) * 20, { w: 700, px: 88, track: -0.03, color: PAPER, alpha: h });
  const top = 470, bot = 720;
  const rule = easeOutQuart(prog(t, 20.2, 21.0));
  ctx.save(); ctx.globalAlpha = rule;
  hline(L, L + (Rr - L) * rule, top, NIGHT_RULE);
  for (let k = 1; k < 3; k++) { ctx.fillStyle = NIGHT_RULE; ctx.fillRect(R(L + colW * k), top + 1, 1, R((bot - top) * rule)); }
  ctx.restore();
  METRICS.forEach(([v, lab], k) => {
    const a = easeOutQuart(prog(t, 20.45 + k * 0.22, 21.15 + k * 0.22));
    const x = L + colW * k + (k ? 56 : 0), dy = (1 - a) * 18;
    text(v, x, top + 160 + dy, { w: 600, px: 124, track: -0.035, color: PAPER, alpha: a, tabular: true });
    text(lab, x, top + 226 + dy, { w: 500, px: 34, color: "#C9CCD3", alpha: a });
  });
  // baseline + Ghost Josh snoozing (reads crisply on charcoal)
  const c = easeOutQuart(prog(t, 21.6, 22.4));
  ctx.save(); ctx.globalAlpha = c;
  hline(L, Rr, 960, NIGHT_RULE);
  pet("josh", "sleep", t, Rr - 70, 960, 4);
  ctx.restore();
}

// ================= BEAT 5 — Download today (24.8 – 29.0) =================
function beat5(t) {
  fill(PAPER);
  const lt = t - 24.8;
  const floor = 600;
  const a = easeOutQuart(prog(lt, 0.35, 1.0));
  ctx.save(); ctx.globalAlpha = a;
  hline(W / 2 - 300, W / 2 + 300, floor, RULE);
  const blink = (lt % 2.6) < 0.2 ? 1 : 0;
  pet("string-cat", "sit", lt, W / 2 - 70, floor, 8, 1, blink);
  yarn(W / 2 + 140, floor, 8, 0);
  ctx.restore();
  const b = easeOutQuart(prog(lt, 0.7, 1.4)), c = easeOutQuart(prog(lt, 1.0, 1.7));
  text("Download today", W / 2, 770 + (1 - b) * 20, { w: 700, px: 112, track: -0.03, align: "center", alpha: b });
  text("String Pets for macOS", W / 2, 846 + (1 - c) * 14, { w: 500, px: 36, fam: SANS_T, color: MUTED, align: "center", alpha: c });
}

// ---------- master timeline ----------
function overlay(color, a) { if (a <= 0) return; ctx.save(); ctx.globalAlpha = clamp(a); fill(color); ctx.restore(); }
function render(t) {
  ctx.setTransform(1, 0, 0, 1, 0, 0); ctx.globalAlpha = 1; ctx.imageSmoothingEnabled = false;
  if (t < 4.0) beat1(t);
  else if (t < 10.0) beat2(t);
  else if (t < 19.5) beat3(t);
  else if (t < 24.8) beat4(t);
  else beat5(t);
  // crossfades: beat 3 → night, beat 4 → paper
  if (t < 19.5) overlay(NIGHT, prog(t, 19.15, 19.5));
  if (t >= 19.5 && t < 24.8) overlay(PAPER, prog(t, 24.45, 24.8));
  if (t >= 24.8) overlay(PAPER, 0);
}
window.TOTAL_FRAMES = Math.round(DURATION * FPS);
window.FPS = FPS;
window.renderFrame = i => { render(i / FPS); return true; };
window.grabFrame = (i, q = 0.95) => { render(i / FPS); return cv.toDataURL("image/jpeg", q); };
render(0);
})();

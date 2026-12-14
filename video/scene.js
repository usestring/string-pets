// String Pets launch video — deterministic Canvas2D scene. window.renderFrame(i) @ 60fps.
(() => {
"use strict";
const W = 1920, H = 1080, FPS = 60, DURATION = 43.0;
const INK = "#0A0E1A", ALABASTER = "#F8FAFC", COBALT = "#0647D4", BLUE = "#2E97FA", SKY = "#8CC8FF";
const SANS = '-apple-system, BlinkMacSystemFont, "SF Pro Display", "Helvetica Neue", sans-serif';
const MONO = '"SF Mono", ui-monospace, Menlo, monospace';
const cv = document.getElementById("stage");
const ctx = cv.getContext("2d");
const A = window.ASSETS;
const PETS = {}; A.pets.forEach(p => PETS[p.id] = p);

// ---------- math ----------
const clamp = (v, a = 0, b = 1) => Math.max(a, Math.min(b, v));
const lerp = (a, b, t) => a + (b - a) * t;
const prog = (t, a, b) => clamp((t - a) / (b - a));
const easeOut = t => 1 - Math.pow(1 - t, 3);
const easeIn = t => t * t * t;
const easeInOut = t => t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2;
const backOut = t => { const c = 1.70158; return 1 + (c + 1) * Math.pow(t - 1, 3) + c * Math.pow(t - 1, 2); };
const R = Math.round;

// ---------- sprite cache (1x canvases, drawn with smoothing OFF at integer scale) ----------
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

const ANIM_FPS = { idle: 2.5, walk: 8, sit: 3, cheer: 5, sleep: 1.5, drag: 6, special: 5 };
function frameOf(id, anim, t) { const n = SPR[id][anim].length; return Math.floor(Math.max(0, t) * ANIM_FPS[anim]) % n; }
// Draw pet anchored at bottom-centre (x, y). Integer scale + integer coords => razor sharp pixels.
function pet(id, anim, t, x, y, s, alpha = 1, fr = null) {
  const p = PETS[id]; const f = fr === null ? frameOf(id, anim, t) : fr;
  const img = SPR[id][anim][f % SPR[id][anim].length];
  ctx.save(); ctx.imageSmoothingEnabled = false; ctx.globalAlpha *= alpha;
  ctx.drawImage(img, R(x - p.width * s / 2), R(y - p.height * s), p.width * s, p.height * s);
  ctx.restore();
}
function yarn(x, y, s, t, rollDist = null) {  // centred
  const f = rollDist === null ? Math.floor(t * 8) % 4 : Math.floor(Math.abs(rollDist) / (s * 3)) % 4;
  ctx.save(); ctx.imageSmoothingEnabled = false;
  ctx.drawImage(YARN[f], R(x - 4 * s), R(y - 4 * s), 8 * s, 8 * s); ctx.restore();
}
// Pixel thread: stepped squares along a sampled path
function thread(pts, s, color = BLUE, alpha = 1) {
  ctx.save(); ctx.globalAlpha *= alpha; ctx.fillStyle = color;
  for (let i = 0; i < pts.length; i++) { const [x, y] = pts[i]; ctx.fillRect(Math.floor(x / s) * s, Math.floor(y / s) * s, s, s); }
  ctx.restore();
}
function threadPath(fn, t0, t1, step, s) {
  const pts = []; let last = null;
  for (let t = t0; t <= t1; t += step) { const p = fn(t); if (!last || Math.hypot(p[0] - last[0], p[1] - last[1]) >= s) { pts.push(p); last = p; } }
  return pts;
}

// ---------- text ----------
function font(w, px, fam = SANS) { ctx.font = `${w} ${px}px ${fam}`; }
function text(str, x, y, { w = 600, px = 32, color = INK, align = "left", base = "alphabetic", alpha = 1, fam = SANS, ls = 0 } = {}) {
  ctx.save(); font(w, px, fam); ctx.fillStyle = color; ctx.textAlign = align; ctx.textBaseline = base; ctx.globalAlpha *= alpha;
  if (ls) ctx.letterSpacing = ls + "px";
  ctx.fillText(str, x, y); ctx.restore();
}
function wrap(str, maxW, w, px, fam = SANS) {
  ctx.save(); font(w, px, fam); const words = str.split(" "); const lines = []; let cur = "";
  for (const wd of words) { const tryS = cur ? cur + " " + wd : wd; if (ctx.measureText(tryS).width > maxW && cur) { lines.push(cur); cur = wd; } else cur = tryS; }
  if (cur) lines.push(cur); ctx.restore(); return lines;
}
function measure(str, w, px, fam = SANS) { ctx.save(); font(w, px, fam); const m = ctx.measureText(str).width; ctx.restore(); return m; }
function rrect(x, y, w, h, r) { ctx.beginPath(); ctx.roundRect(x, y, w, h, r); }

// ---------- backgrounds ----------
function dotGrid(color, gap = 32, size = 2, alpha = 1, ox = 0, oy = 0) {
  ctx.save(); ctx.fillStyle = color; ctx.globalAlpha = alpha;
  for (let y = (oy % gap) + gap / 2; y < H; y += gap) for (let x = (ox % gap) + gap / 2; x < W; x += gap) ctx.fillRect(R(x), R(y), size, size);
  ctx.restore();
}
function inkStage(t) {
  ctx.fillStyle = INK; ctx.fillRect(0, 0, W, H);
  const g = ctx.createRadialGradient(W * 0.5, H * 0.55, 50, W * 0.5, H * 0.55, 1100);
  g.addColorStop(0, "rgba(6,71,212,0.22)"); g.addColorStop(1, "rgba(6,71,212,0)");
  ctx.fillStyle = g; ctx.fillRect(0, 0, W, H);
  dotGrid("#2A3550", 32, 2, 0.55, 0, -t * 6);
}
function lightStage(t) {
  ctx.fillStyle = ALABASTER; ctx.fillRect(0, 0, W, H);
  dotGrid("#CBD5E1", 32, 2, 0.8, 0, -t * 6);
}

// ---------- UI pieces ----------
function bubble(str, cx, bottomY, alpha, maxW = 520) {
  if (alpha <= 0) return;
  const px = 26, pad = 22, lh = 34; const lines = wrap(str, maxW - pad * 2, 600, px);
  let tw = 0; lines.forEach(l => tw = Math.max(tw, measure(l, 600, px)));
  const bw = R(tw + pad * 2), bh = lines.length * lh + pad * 2 - 6;
  let bx = R(cx - bw / 2); bx = clamp(bx, 30, W - 30 - bw); const by = R(bottomY - bh - 18);
  const sc = lerp(0.85, 1, backOut(clamp(alpha)));
  ctx.save(); ctx.globalAlpha = clamp(alpha); ctx.translate(cx, bottomY); ctx.scale(sc, sc); ctx.translate(-cx, -bottomY);
  // pixel-style bubble: hard 4px ink border + offset shadow
  ctx.fillStyle = "rgba(10,14,26,0.18)"; ctx.fillRect(bx + 6, by + 6, bw, bh);
  ctx.fillStyle = INK; ctx.fillRect(bx - 4, by - 4, bw + 8, bh + 8);
  ctx.fillStyle = "#FFFFFF"; ctx.fillRect(bx, by, bw, bh);
  // stepped tail
  const tx = R(clamp(cx, bx + 30, bx + bw - 30));
  for (let i = 0; i < 4; i++) { ctx.fillStyle = INK; ctx.fillRect(tx - 14 + i * 4 - 4, by + bh + i * 5, 28 - i * 8 + 8, 5); ctx.fillStyle = "#FFF"; if (28 - i * 8 > 0) ctx.fillRect(tx - 14 + i * 4, by + bh + i * 5 - (i === 0 ? 4 : 0), 28 - i * 8, 5); }
  lines.forEach((l, i) => text(l, bx + pad, by + pad + 24 + i * lh, { w: 600, px, color: INK }));
  ctx.restore();
}
function cursor(x, y, pressed = 0, alpha = 1) {
  ctx.save(); ctx.globalAlpha = alpha; ctx.translate(R(x), R(y)); const s = 1.5 * (1 - 0.12 * pressed); ctx.scale(s, s);
  ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(0, 24); ctx.lineTo(6, 18.5); ctx.lineTo(10.2, 27.5); ctx.lineTo(13.6, 26); ctx.lineTo(9.6, 17.2); ctx.lineTo(17, 17.2); ctx.closePath();
  ctx.shadowColor = "rgba(0,0,0,0.35)"; ctx.shadowBlur = 6; ctx.shadowOffsetY = 2;
  ctx.fillStyle = "#000"; ctx.fill(); ctx.shadowColor = "transparent"; ctx.lineWidth = 1.6; ctx.strokeStyle = "#FFF"; ctx.stroke();
  ctx.restore();
}
function ripple(x, y, p) { if (p <= 0 || p >= 1) return; ctx.save(); ctx.strokeStyle = BLUE; ctx.globalAlpha = 1 - p; ctx.lineWidth = 4; ctx.beginPath(); ctx.arc(x, y, 10 + 46 * easeOut(p), 0, Math.PI * 2); ctx.stroke(); ctx.restore(); }
function pill(num, label, sub, t, t0, t1) {
  const a = prog(t, t0, t0 + 0.35) * (1 - prog(t, t1 - 0.3, t1)); if (a <= 0) return;
  const x = R(lerp(-40, 64, easeOut(prog(t, t0, t0 + 0.45)))), y = 72;
  const lw = measure(label, 700, 34), sw = measure(sub, 500, 22); const w = R(Math.max(lw, sw) + 130), h = 104;
  ctx.save(); ctx.globalAlpha = a;
  ctx.shadowColor = "rgba(10,14,26,0.18)"; ctx.shadowBlur = 30; ctx.shadowOffsetY = 10;
  rrect(x, y, w, h, 26); ctx.fillStyle = "rgba(255,255,255,0.96)"; ctx.fill(); ctx.shadowColor = "transparent";
  ctx.strokeStyle = "rgba(6,71,212,0.15)"; ctx.lineWidth = 2; ctx.stroke();
  rrect(x + 20, y + 22, 60, 60, 16); ctx.fillStyle = COBALT; ctx.fill();
  text(String(num), x + 50, y + 63, { w: 800, px: 32, color: "#FFF", align: "center" });
  text(label, x + 100, y + 50, { w: 700, px: 34, color: INK });
  text(sub, x + 100, y + 84, { w: 500, px: 22, color: "#475569" });
  ctx.restore();
}

// ---------- ACT 1 : Introducing (0 – 5.5) ----------
const A1_FLOOR = 760;
function yarnA1(t) { // rolls in from left, decelerating, stops at x=900
  const p = easeOut(prog(t, 0.0, 2.0)); return [lerp(-80, 900, p), A1_FLOOR - 32];
}
function act1(t) {
  inkStage(t);
  // floor line
  ctx.fillStyle = "rgba(46,151,250,0.18)"; ctx.fillRect(0, A1_FLOOR, W, 2);
  // thread trail behind yarn
  const tp = threadPath(tt => { const [x, y] = yarnA1(tt); return [x, y + 26 + Math.sin(x / 70) * 6]; }, 0, Math.min(t, 2.0), 1 / 120, 8);
  thread(tp, 8, BLUE, 0.9 - 0.6 * prog(t, 3.0, 4.5));
  // cat
  const cx = lerp(-200, 720, easeInOut(prog(t, 0.5, 2.3)));
  let catAnim = "walk", ct = t;
  if (t >= 2.3 && t < 3.1) { catAnim = "special"; ct = t - 2.3; }
  else if (t >= 3.1) { catAnim = "idle"; ct = t - 3.1; }
  const [yx, yy] = yarnA1(t);
  const yarnBump = t >= 2.75 ? easeOut(prog(t, 2.75, 3.6)) * 120 : 0; // pounce nudges yarn
  if (!(catAnim === "special")) yarn(yx + yarnBump, yy, 8, t, yx + yarnBump);
  pet("string-cat", catAnim, ct, cx, A1_FLOOR, 10);
  // typography
  const tx = 1140;
  const a1 = easeOut(prog(t, 2.6, 3.2)), a2 = easeOut(prog(t, 2.85, 3.5)), a3 = easeOut(prog(t, 3.5, 4.1));
  text("Introducing", tx, 430 + (1 - a1) * 40, { w: 500, px: 64, color: SKY, alpha: a1, ls: 1 });
  text("String Pets", tx - 6, 580 + (1 - a2) * 50, { w: 800, px: 148, color: "#FFFFFF", alpha: a2, ls: -4 });
  ctx.save(); ctx.globalAlpha = a2; ctx.fillStyle = COBALT; ctx.fillRect(tx, 618, R(lerp(0, 120, a2)), 8); ctx.restore();
  text("Your whole team, right on your desktop.", tx, 690 + (1 - a3) * 24, { w: 400, px: 40, color: "#CBD5E1", alpha: a3 });
}

// ---------- ACT 2 : Desktop (5.5 – 16.5) ----------
const FLOOR = 930, ED = { x: 220, y: 400, w: 820, h: 420 }, SL = { x: 1180, y: 230, w: 600, h: 400 };
function trafficLights(x, y) { [["#FF5F57"], ["#FEBC2E"], ["#28C840"]].forEach((c, i) => { ctx.beginPath(); ctx.arc(x + i * 22, y, 7, 0, Math.PI * 2); ctx.fillStyle = c[0]; ctx.fill(); }); }
function desktop(t) {
  const g = ctx.createLinearGradient(0, 0, W, H); g.addColorStop(0, "#DCE8FF"); g.addColorStop(0.55, "#EEF3FB"); g.addColorStop(1, "#C9DBFF");
  ctx.fillStyle = g; ctx.fillRect(0, 0, W, H);
  const rg = ctx.createRadialGradient(1500, 900, 40, 1500, 900, 900); rg.addColorStop(0, "rgba(46,151,250,0.35)"); rg.addColorStop(1, "rgba(46,151,250,0)");
  ctx.fillStyle = rg; ctx.fillRect(0, 0, W, H);
  dotGrid("#94A3B8", 32, 2, 0.35);
  // menu bar
  ctx.fillStyle = "rgba(255,255,255,0.78)"; ctx.fillRect(0, 0, W, 36); ctx.fillStyle = "rgba(10,14,26,0.08)"; ctx.fillRect(0, 36, W, 1);
  ctx.beginPath(); ctx.arc(30, 18, 7, 0, Math.PI * 2); ctx.fillStyle = INK; ctx.fill();
  text("String Pets", 52, 25, { w: 700, px: 17, color: INK });
  (() => { let mx = 160; ["File", "Edit", "View", "Window", "Help"].forEach(m => { text(m, mx, 25, { w: 400, px: 17, color: INK }); mx += measure(m, 400, 17) + 30; }); })();
  text("Mon Dec 14  9:41 AM", W - 24, 25, { w: 500, px: 17, color: INK, align: "right" });
  // pixel-cat status icon (real String Cat idle frame at 1x, scaled 1x crisp)
  ctx.save(); ctx.imageSmoothingEnabled = false; ctx.drawImage(SPR["string-cat"].sit[0], W - 268, 4, 28, 24); ctx.restore();
  ["#0A0E1A"].forEach(() => { ctx.fillStyle = INK; ctx.fillRect(W - 222, 12, 22, 12); ctx.fillRect(W - 199, 15, 2, 6); }); // battery
  // code editor window
  win(ED, true);
  const code = [
    [["#C792EA", "#include "], ["#C3E88D", "\"pet_engine.h\""]],
    [],
    [["#82AAFF", "void "], ["#FFCB6B", "pet_tick"], ["#E2E8F0", "(PetState *p, double dt) {"]],
    [["#E2E8F0", "    p->x += p->vx * dt;"]],
    [["#C792EA", "    if "], ["#E2E8F0", "(window_perch_find(p)) {"]],
    [["#E2E8F0", "        p->anim = "], ["#F78C6C", "PET_ANIM_SIT"], ["#E2E8F0", ";"]],
    [["#E2E8F0", "    }"]],
    [["#546E7A", "    // 0.18% CPU while walking. Zero Electron."]],
    [["#E2E8F0", "    yarn_ball_step(&p->yarn, dt);"]],
    [["#E2E8F0", "}"]],
  ];
  code.forEach((ln, i) => { let x = ED.x + 70; text(String(i + 1), ED.x + 44, ED.y + 92 + i * 30, { w: 400, px: 18, color: "#475569", align: "right", fam: MONO });
    ln.forEach(([c, s]) => { text(s, x, ED.y + 92 + i * 30, { w: 400, px: 19, color: c, fam: MONO }); x += measure(s, 400, 19, MONO); }); });
  // slack-style window
  win(SL, false);
  ctx.fillStyle = "#13284F"; ctx.fillRect(SL.x, SL.y + 40, 160, SL.h - 40);
  text("String", SL.x + 18, SL.y + 74, { w: 800, px: 19, color: "#FFF" });
  ["# general", "# eng", "# growth", "# pets"].forEach((c, i) => {
    if (i === 3) { ctx.fillStyle = "rgba(46,151,250,0.55)"; ctx.fillRect(SL.x + 8, SL.y + 96 + i * 34, 144, 30); }
    text(c, SL.x + 18, SL.y + 118 + i * 34, { w: 500, px: 17, color: i === 3 ? "#FFF" : "#B8C4DA" }); });
  text("# pets", SL.x + 182, SL.y + 74, { w: 800, px: 19, color: INK });
  ctx.fillStyle = "#E2E8F0"; ctx.fillRect(SL.x + 160, SL.y + 90, SL.w - 160, 1);
  const msgs = [["Bruce", "#8B5A2B", "Who put a cat on my editor?"], ["Logan", "#4A6F9C", "It's 140 KB. Let it stay."], ["Mark", "#FFB300", "Ship it. The squad is ready."]];
  msgs.forEach(([n, c, m], i) => { const y = SL.y + 120 + i * 82; rrect(SL.x + 180, y, 40, 40, 8); ctx.fillStyle = c; ctx.fill();
    text(n, SL.x + 234, y + 16, { w: 700, px: 17, color: INK }); text(m, SL.x + 234, y + 40, { w: 400, px: 17, color: "#334155" }); });
  rrect(SL.x + 180, SL.y + SL.h - 58, SL.w - 200, 40, 10); ctx.strokeStyle = "#CBD5E1"; ctx.lineWidth = 2; ctx.stroke();
  text("Message #pets", SL.x + 196, SL.y + SL.h - 32, { w: 400, px: 16, color: "#94A3B8" });
  // dock
  const dw = 640, dx = (W - dw) / 2; ctx.save(); ctx.shadowColor = "rgba(10,14,26,0.18)"; ctx.shadowBlur = 24;
  rrect(dx, 962, dw, 92, 26); ctx.fillStyle = "rgba(255,255,255,0.55)"; ctx.fill(); ctx.restore();
  ctx.strokeStyle = "rgba(255,255,255,0.8)"; ctx.lineWidth = 1.5; rrect(dx, 962, dw, 92, 26); ctx.stroke();
  const icons = [["#2E97FA", "#0647D4"], ["#1E293B", "#0A0E1A"], ["#4A154B", "#7C3085"], ["#F59E0B", "#EA580C"], ["#22C55E", "#15803D"], ["#E2E8F0", "#94A3B8"], ["#0647D4", "#2E97FA"]];
  icons.forEach((c, i) => { const ix = dx + 22 + i * 87, iy = 975; const gg = ctx.createLinearGradient(ix, iy, ix, iy + 66); gg.addColorStop(0, c[0]); gg.addColorStop(1, c[1]);
    rrect(ix, iy, 66, 66, 16); ctx.fillStyle = gg; ctx.fill(); });
  ctx.save(); ctx.imageSmoothingEnabled = false; ctx.drawImage(SPR["string-cat"].idle[0], dx + 22 + 6 * 87 + 5, 980, 56, 48); ctx.restore();
}
function win(r, dark) {
  ctx.save(); ctx.shadowColor = "rgba(10,14,26,0.30)"; ctx.shadowBlur = 50; ctx.shadowOffsetY = 18;
  rrect(r.x, r.y, r.w, r.h, 14); ctx.fillStyle = dark ? "#0F1424" : "#FFFFFF"; ctx.fill(); ctx.restore();
  ctx.save(); rrect(r.x, r.y, r.w, r.h, 14); ctx.clip();
  ctx.fillStyle = dark ? "#171D30" : "#F1F5F9"; ctx.fillRect(r.x, r.y, r.w, 40);
  ctx.fillStyle = dark ? "#232B44" : "#E2E8F0"; ctx.fillRect(r.x, r.y + 40, r.w, 1); ctx.restore();
  trafficLights(r.x + 22, r.y + 20);
  text(dark ? "pet_engine.m — string-pets" : "String — #pets", r.x + r.w / 2, r.y + 26, { w: 600, px: 15, color: dark ? "#94A3B8" : "#64748B", align: "center" });
}
const hop = (x0, y0, x1, y1, p, h) => [lerp(x0, x1, p), lerp(y0, y1, p) - h * 4 * p * (1 - p)];
// yarn path in act 2 segment B
function yarnB(t) {
  if (t < 9.0) return [820, FLOOR - 32, 0];
  const p = prog(t, 9.0, 10.7); const x = lerp(820, 1640, easeOut(p));
  const bounceT = (t - 9.0); let y = FLOOR - 32;
  const bounces = [[0, 0.5, 170], [0.5, 0.85, 80], [0.85, 1.1, 34], [1.1, 1.28, 12]];
  for (const [a, b, h] of bounces) if (bounceT >= a && bounceT < b) { const q = (bounceT - a) / (b - a); y -= h * 4 * q * (1 - q); }
  return [x, y, x - 820];
}
function act2(t) {
  desktop(t);
  const S = 5;
  // ----- Logan -----
  let lx, ly, la = "walk", lt = t;
  if (t < 6.9) { lx = lerp(-120, 600, easeInOut(prog(t, 5.5, 6.9))); ly = FLOOR; }
  else if (t < 7.35) { [lx, ly] = hop(600, FLOOR, 660, ED.y, prog(t, 6.9, 7.35), 140); la = "cheer"; }
  else { lx = 660; ly = ED.y; la = "sit"; lt = t - 7.35; }
  pet("logan", la, lt, lx, ly, S);
  // ----- String Cat -----
  let cx, cy, ca = "walk", ct = t;
  if (t < 6.9) { cx = lerp(-260, 470, easeInOut(prog(t, 5.5, 6.9))); cy = FLOOR; }
  else if (t < 7.3) { [cx, cy] = hop(470, FLOOR, 500, ED.y, prog(t, 6.9, 7.3), 140); ca = "special"; ct = 1.0; }
  else if (t < 8.3) { cx = 500; cy = ED.y; ca = "sit"; ct = t - 7.3; }
  else if (t < 8.75) { [cx, cy] = hop(500, ED.y, 720, FLOOR, prog(t, 8.3, 8.75), 60); ca = "drag"; ct = t; }
  else if (t < 9.3) { cx = 720; cy = FLOOR; ca = "special"; ct = t - 8.75 + 0.6; }
  else if (t < 10.5) { cx = lerp(720, 1500, easeInOut(prog(t, 9.3, 10.5))); cy = FLOOR; ca = "walk"; }
  else if (t < 11.3) { cx = 1500; cy = FLOOR; ca = "special"; ct = t - 10.5; }
  else if (t < 13.6) { cx = 1500; cy = FLOOR; ca = "sit"; ct = t - 11.3; }
  else { cx = 1500; cy = FLOOR; ca = "sleep"; ct = t - 13.6; }
  // yarn (segment B onwards)
  if (t >= 8.2) {
    const [yx, yy, d] = yarnB(t);
    const trail = threadPath(tt => { const q = yarnB(tt); return [q[0], FLOOR - 6 + Math.sin(q[0] / 60) * 4]; }, 9.0, Math.min(t, 10.7), 1 / 120, 6);
    if (t >= 9.0) thread(trail, 6, BLUE, 1 - prog(t, 11.5, 12.5));
    yarn(yx, yy, 6, t, d);
  }
  pet("string-cat", ca, ct, cx, cy, S);
  // ----- Brian: grab, dangle, toss -----
  if (t >= 10.8) {
    const grabT = 11.5, dropT = 12.5, landT = 13.05;
    const bx0 = 940; let bx, by, ba = "idle", bt = t - 10.8;
    // cursor path
    let cux, cuy, pressed = 0;
    const headOff = 28 * S; // cursor holds top of head
    const dragPath = tt => { const q = easeInOut(prog(tt, grabT, dropT)); return [lerp(bx0, 1080, q) + Math.sin(q * Math.PI * 2) * 30, lerp(FLOOR - headOff + 8, 520, q)]; };
    if (t < grabT) { const q = easeInOut(prog(t, 10.8, grabT - 0.1)); cux = lerp(1500, bx0, q); cuy = lerp(760, FLOOR - headOff + 8, q); bx = bx0; by = FLOOR; }
    else if (t < dropT) { [cux, cuy] = dragPath(t); pressed = 1; bx = cux; by = cuy + headOff - 8 + Math.sin((t - grabT) * 9) * 6; ba = "drag"; }
    else if (t < landT) { const [x0, y0] = dragPath(dropT); const q = prog(t, dropT, landT); [bx, by] = hop(x0, y0 + headOff - 8, 1420, SL.y, q, 160); ba = "drag"; cux = x0 + 40 * q; cuy = y0 - 20 * q; }
    else { bx = 1420; by = SL.y; ba = t < landT + 0.5 ? "cheer" : "sit"; bt = t - landT; const [x0, y0] = dragPath(dropT); cux = x0 + 40; cuy = y0 - 20; }
    pet("brian", ba, bt, bx, by, S);
    ripple(bx0, FLOOR - headOff + 8, prog(t, grabT, grabT + 0.5));
    if (t < 13.4) cursor(cux, cuy, pressed);
  }
  // ----- Rohit & Sergiy: click for encouragement -----
  if (t >= 13.0) {
    const rx = lerp(-120, 420, easeInOut(prog(t, 13.0, 13.9))), sx = lerp(-300, 640, easeInOut(prog(t, 13.1, 14.0)));
    const rClick = 14.2, sClick = 15.25;
    const ra = t < 14.0 ? "walk" : (t >= rClick && t < rClick + 1.0 ? "special" : "idle");
    const sa = t < 14.0 ? "walk" : (t >= sClick && t < sClick + 1.0 ? "special" : "idle");
    pet("rohit", ra, ra === "special" ? t - rClick : t, rx, FLOOR, S);
    pet("sergiy", sa, sa === "special" ? t - sClick : t, sx, FLOOR, S);
    const rq = PETS.rohit.quotes.find(q => q.startsWith("Don't wait for permission")) || PETS.rohit.quotes[0];
    const sq = PETS.sergiy.quotes.find(q => q.startsWith("That fix is clean")) || PETS.sergiy.quotes[0];
    bubble(rq, 420, FLOOR - 28 * S - 10, prog(t, rClick + 0.05, rClick + 0.3) * (1 - prog(t, 15.1, 15.3)), 560);
    bubble(sq, 640, FLOOR - 28 * S - 10, prog(t, sClick + 0.05, sClick + 0.3) * (1 - prog(t, 16.3, 16.5)), 560);
    // cursor
    let cux, cuy, pr = 0;
    if (t < rClick) { const q = easeInOut(prog(t, 13.4, rClick - 0.05)); cux = lerp(1150, 430, q); cuy = lerp(560, FLOOR - 80, q); }
    else if (t < sClick) { const q = easeInOut(prog(t, rClick + 0.5, sClick - 0.05)); cux = lerp(430, 650, q); cuy = FLOOR - 80; }
    else { const q = easeInOut(prog(t, sClick + 0.5, 16.4)); cux = lerp(650, 900, q); cuy = lerp(FLOOR - 80, FLOOR - 40, q); }
    pr = (t >= rClick && t < rClick + 0.12) || (t >= sClick && t < sClick + 0.12) ? 1 : 0;
    ripple(430, FLOOR - 80, prog(t, rClick, rClick + 0.5)); ripple(650, FLOOR - 80, prog(t, sClick, sClick + 0.5));
    if (t >= 13.4) cursor(cux, cuy, pr);
  }
  pill(1, "Walk & perch on windows", "Pets stroll your desktop and sit on any window edge", t, 5.6, 8.2);
  pill(2, "Play with the yarn ball", "Bat it, chase it, watch it bounce", t, 8.2, 10.8);
  pill(3, "Grab, dangle & toss", "Pick up any teammate and fling them onto a window", t, 10.8, 13.4);
  pill(4, "Encouragement & cozy naps", "Click a pet for a personal pep talk", t, 13.4, 16.5);
}

// ---------- ACT 3 : Meet all 18 (16.5 – 34.0) ----------
const CARDS = [
  ["Founders & Leadership", ["rohit", "logan", "bruce", "robert"]],
  ["Engineering I", ["sergiy", "tufayl", "dias"]],
  ["Engineering II", ["ashbin", "jonathan", "arya"]],
  ["Growth I", ["brian", "josh", "yash", "laika"]],
  ["Growth & Marketing II", ["ashish", "brenna", "mark"]],
];
const CARD_T0 = 19.8, CARD_LEN = 2.5;
const shortest = id => PETS[id].quotes.slice().sort((a, b) => a.length - b.length || (a < b ? -1 : 1))[0];
const rgb = (c, a = 1) => `rgba(${c[0]},${c[1]},${c[2]},${a})`;
function act3(t) {
  lightStage(t);
  // section beat
  if (t < 17.6) {
    const a = easeOut(prog(t, 16.55, 16.95)) * (1 - prog(t, 17.3, 17.55));
    const b = easeOut(prog(t, 16.7, 17.1)) * (1 - prog(t, 17.3, 17.55));
    text("Every teammate.", W / 2, 500 + (1 - a) * 30, { w: 800, px: 104, color: INK, align: "center", alpha: a, ls: -3 });
    text("Handcrafted in pixel art.", W / 2, 630 + (1 - b) * 30, { w: 700, px: 72, color: COBALT, align: "center", alpha: b, ls: -2 });
    return;
  }
  if (t < CARD_T0) { // mascot spotlight
    const a = easeOut(prog(t, 17.5, 17.9)) * (1 - prog(t, 19.55, 19.8));
    ctx.save(); ctx.globalAlpha = a;
    const panel = { x: 140, y: 190, w: 820, h: 700 };
    rrect(panel.x, panel.y, panel.w, panel.h, 36); const g = ctx.createLinearGradient(0, panel.y, 0, panel.y + panel.h); g.addColorStop(0, "#0B1430"); g.addColorStop(1, "#06286E"); ctx.fillStyle = g; ctx.fill();
    ctx.save(); rrect(panel.x, panel.y, panel.w, panel.h, 36); ctx.clip(); ctx.globalAlpha = a * 0.6; dotGrid("#2E4A86", 28, 2, 1); ctx.restore();
    const floorY = 760; ctx.fillStyle = "rgba(140,200,255,0.25)"; ctx.fillRect(panel.x + 60, floorY, panel.w - 120, 3);
    const lt = t - 17.5; const yx = 760 + Math.sin(lt * 2.4) * 70;
    const trail = threadPath(tt => [760 + Math.sin(tt * 2.4) * 70, floorY - 6], Math.max(0, lt - 1.0), lt, 1 / 120, 6);
    thread(trail, 6, BLUE, 0.8);
    yarn(yx, floorY - 40, 10, lt, yx * 1.0);
    pet("string-cat", lt % 1.6 < 0.8 ? "special" : "idle", lt % 0.8, 470, floorY, 9);
    ctx.restore();
    const tx = 1060;
    const ta = easeOut(prog(t, 17.7, 18.1)) * (1 - prog(t, 19.55, 19.8));
    text("THE MASCOT", tx, 330, { w: 700, px: 24, color: COBALT, alpha: ta, ls: 4 });
    text("String Cat", tx, 440, { w: 800, px: 110, color: INK, alpha: ta, ls: -3 });
    const q = PETS["string-cat"].quotes[0];
    const lines = wrap("“" + q + "”", 720, 500, 44);
    lines.forEach((l, i) => text(l, tx, 540 + i * 60, { w: 500, px: 44, color: "#334155", alpha: easeOut(prog(t, 18.0, 18.4)) * (1 - prog(t, 19.55, 19.8)) }));
    return;
  }
  if (t < 32.3) {
    const ci = clamp(Math.floor((t - CARD_T0) / CARD_LEN), 0, 4); const lt = t - CARD_T0 - ci * CARD_LEN;
    const [title, ids] = CARDS[ci];
    const out = prog(lt, CARD_LEN - 0.22, CARD_LEN);
    const ha = easeOut(prog(lt, 0, 0.3)) * (1 - out);
    text(`MEET THE TEAM  ·  ${ci + 1} / 5`, 120, 132, { w: 700, px: 24, color: COBALT, alpha: ha, ls: 4 });
    text(title, 120, 206, { w: 800, px: 68, color: INK, alpha: ha, ls: -2 });
    const n = ids.length, gap = 32, cw = (W - 240 - gap * (n - 1)) / n, ch = 620, cy = 290;
    ids.forEach((id, i) => {
      const p = PETS[id]; const e = easeOut(prog(lt, 0.05 + i * 0.07, 0.45 + i * 0.07));
      const x = R(120 + i * (cw + gap) - out * 60), y = R(cy + (1 - e) * 60);
      ctx.save(); ctx.globalAlpha = e * (1 - out);
      ctx.shadowColor = "rgba(10,14,26,0.10)"; ctx.shadowBlur = 40; ctx.shadowOffsetY = 14;
      rrect(x, y, cw, ch, 32); ctx.fillStyle = "#FFFFFF"; ctx.fill(); ctx.shadowColor = "transparent";
      ctx.strokeStyle = "#E2E8F0"; ctx.lineWidth = 2; ctx.stroke();
      // sprite stage tinted by accent
      const sh = 300; rrect(x + 16, y + 16, cw - 32, sh, 22);
      const g = ctx.createLinearGradient(0, y + 16, 0, y + 16 + sh); g.addColorStop(0, rgb(p.accent_rgb, 0.10)); g.addColorStop(1, rgb(p.accent_rgb, 0.26)); ctx.fillStyle = g; ctx.fill();
      ctx.save(); rrect(x + 16, y + 16, cw - 32, sh, 22); ctx.clip(); dotGrid(rgb(p.accent_rgb, 0.35), 24, 2, 1); ctx.restore();
      ctx.fillStyle = rgb(p.accent_rgb, 0.35); ctx.fillRect(x + 50, y + 16 + sh - 36, cw - 100, 3);
      const anim = lt > 0.9 + i * 0.12 ? "special" : "idle";
      pet(id, anim, anim === "special" ? lt - 0.9 - i * 0.12 : lt, x + cw / 2, y + 16 + sh - 36, 6);
      // text
      const tx = x + 32, tw = cw - 64;
      let npx = 40; while (measure(p.display_name, 800, npx) > tw && npx > 26) npx -= 2;
      text(p.display_name, tx, y + sh + 80, { w: 800, px: npx, color: INK, ls: -0.5 });
      let rpx = 22; while (measure(p.role, 600, rpx) + 28 > tw && rpx > 15) rpx -= 1;
      const rw = measure(p.role, 600, rpx) + 28; rrect(tx, y + sh + 102, rw, rpx + 18, 10); ctx.fillStyle = rgb(p.accent_rgb, 0.14); ctx.fill();
      ctx.beginPath(); ctx.arc(tx + 2, 0, 0, 0, 0);
      text(p.role, tx + 14, y + sh + 102 + rpx + 4, { w: 600, px: rpx, color: "#1E293B" });
      let qpx = 25, lines; do { lines = wrap("“" + shortest(id) + "”", tw, 500, qpx); if (lines.length <= 4) break; qpx -= 1; } while (qpx > 18);
      lines.forEach((l, k) => text(l, tx, y + sh + 200 + k * (qpx * 1.38), { w: 500, px: qpx, color: "#475569" }));
      ctx.restore();
    });
    return;
  }
  // full squad parade 32.3 – 34.0
  const lt = t - 32.3;
  const a = easeOut(prog(lt, 0, 0.35)) * (1 - prog(t, 33.8, 34.0));
  text("The whole squad.", W / 2, 330 + (1 - a) * 20, { w: 800, px: 104, color: INK, align: "center", alpha: a, ls: -3 });
  text("18 handcrafted pixel-art pets  ·  216 personality lines", W / 2, 420, { w: 500, px: 40, color: COBALT, align: "center", alpha: easeOut(prog(lt, 0.15, 0.5)) * (1 - prog(t, 33.8, 34.0)) });
  const floorY = 860, sp = 100, x0 = (W - sp * 17) / 2;
  ctx.fillStyle = "rgba(6,71,212,0.15)"; ctx.fillRect(0, floorY, W, 3);
  A.pets.forEach((p, i) => {
    const arrive = easeOut(prog(lt, i * 0.025, 0.55 + i * 0.025));
    const x = x0 + i * sp + (1 - arrive) * 1200;
    const anim = arrive < 1 ? "walk" : (i % 2 ? "cheer" : "special");
    pet(p.id, anim, lt + i * 0.13, x, floorY, 4, 1 - prog(t, 33.8, 34.0));
  });
}

// ---------- ACT 4 : Resource optimized (34 – 43) ----------
const ROWS = [
  { label: "CPU while walking", typ: "Typical Electron pet", tv: "~5.0%", sv: "0.18%", frac: 0.18 / 5.0, note: "0.08% asleep  ·  0.0% when locked", t0: 35.0 },
  { label: "Memory", typ: "Typical Electron pet", tv: "~250 MB", sv: "9.5 MB", frac: 9.5 / 250, note: "All 18 pets at once: 11.7 MB", t0: 36.2 },
  { label: "App size", typ: "Typical Electron app", tv: "~150 MB", sv: "140 KB", frac: 0.14 / 150, note: "Universal  ·  arm64 + x86_64", t0: 37.4 },
];
function act4(t) {
  inkStage(t);
  if (t < 40.0) {
    const out = prog(t, 39.7, 40.0);
    const a = easeOut(prog(t, 34.05, 34.5)) * (1 - out);
    text("RESOURCE OPTIMIZED", 160, 150, { w: 700, px: 24, color: BLUE, alpha: a, ls: 4 });
    text("50× lighter than a typical desktop pet.", 160, 240, { w: 800, px: 76, color: "#FFFFFF", alpha: a, ls: -2 });
    text("Pure C & Objective-C AppKit. Zero Electron. Zero WebView.", 160, 300, { w: 400, px: 34, color: "#94A3B8", alpha: easeOut(prog(t, 34.3, 34.8)) * (1 - out) });
    const BX = 560, BW = 1000;
    ROWS.forEach((r, i) => {
      const y = 400 + i * 205; const ra = easeOut(prog(t, r.t0 - 0.4, r.t0)) * (1 - out); if (ra <= 0) return;
      ctx.save(); ctx.globalAlpha = ra;
      ctx.fillStyle = "rgba(255,255,255,0.06)"; rrect(140, y - 20, W - 280, 180, 24); ctx.fill();
      text(r.label, 180, y + 50, { w: 700, px: 38, color: "#FFFFFF" });
      text(r.note, 180, y + 98, { w: 500, px: 22, color: SKY });
      const g1 = easeInOut(prog(t, r.t0 - 0.3, r.t0 + 0.4));
      text(r.typ, BX, y + 22, { w: 500, px: 20, color: "#94A3B8" });
      rrect(BX, y + 34, Math.max(8, BW * g1), 34, 8); ctx.fillStyle = "#3A4560"; ctx.fill();
      text(r.tv, BX + BW * g1 + 18, y + 62, { w: 700, px: 28, color: "#CBD5E1" });
      const g2 = easeOut(prog(t, r.t0 + 0.2, r.t0 + 0.6));
      text("String Pets", BX, y + 108, { w: 700, px: 20, color: BLUE });
      const sw = Math.max(10, BW * r.frac) * g2;
      rrect(BX, y + 120, Math.max(6, sw), 34, 8); ctx.fillStyle = BLUE; ctx.fill();
      const pop = backOut(prog(t, r.t0 + 0.35, r.t0 + 0.75));
      ctx.save(); const vx = BX + Math.max(10, BW * r.frac) + 22, vy = y + 150; ctx.translate(vx, vy); ctx.scale(lerp(0.6, 1, pop), lerp(0.6, 1, pop)); ctx.globalAlpha = ra * clamp(pop * 1.5);
      text(r.sv, 0, 0, { w: 800, px: 44, color: "#FFFFFF" }); ctx.restore();
      ctx.restore();
    });
    // tiny String Cat trotting along the bottom
    const cx = lerp(-100, W + 100, prog(t, 34.0, 40.0));
    pet("string-cat", "walk", t, cx, 1040, 3, 0.9 * (1 - out));
    return;
  }
  // end card 40 – 43
  const lt = t - 40.0; const a = easeOut(prog(lt, 0, 0.45));
  const floorY = 700;
  ctx.fillStyle = "rgba(46,151,250,0.18)"; ctx.fillRect(250, floorY, 560, 2);
  const yx = 690 + Math.sin(lt * 2.6) * 50;
  thread(threadPath(tt => [690 + Math.sin(tt * 2.6) * 50, floorY - 6], Math.max(0, lt - 0.9), lt, 1 / 120, 6), 6, BLUE, 0.85 * a);
  ctx.save(); ctx.globalAlpha = a; yarn(yx, floorY - 40, 10, lt, yx); ctx.restore();
  pet("string-cat", lt % 1.6 < 0.8 ? "special" : "idle", lt % 0.8, 450, floorY, 10, a);
  const b = easeOut(prog(lt, 0.15, 0.6)), c = easeOut(prog(lt, 0.4, 0.9));
  text("String Pets", 900, 560 + (1 - b) * 30, { w: 800, px: 160, color: "#FFFFFF", alpha: b, ls: -5 });
  ctx.save(); ctx.globalAlpha = b; ctx.fillStyle = COBALT; ctx.fillRect(906, 600, R(140 * b), 8); ctx.restore();
  text("Built for the String team  ·  macOS 11+ Universal", 904, 676 + (1 - c) * 20, { w: 500, px: 38, color: "#CBD5E1", alpha: c });
}

// ---------- master timeline ----------
function fadeOverlay(color, a) { if (a <= 0) return; ctx.save(); ctx.globalAlpha = clamp(a); ctx.fillStyle = color; ctx.fillRect(0, 0, W, H); ctx.restore(); }
function render(t) {
  ctx.setTransform(1, 0, 0, 1, 0, 0); ctx.globalAlpha = 1; ctx.imageSmoothingEnabled = false;
  if (t < 5.5) act1(t); else if (t < 16.5) act2(t); else if (t < 34.0) act3(t); else act4(t);
  // act transitions: dip through ink
  const dips = [5.5, 16.5, 34.0];
  dips.forEach(d => fadeOverlay(INK, 1 - Math.abs(t - d) / 0.25));
  fadeOverlay(INK, prog(t, 0, 0.3) < 1 ? 1 - prog(t, 0, 0.3) : 0);
  fadeOverlay("#000", prog(t, 42.5, 43.0));
}
window.TOTAL_FRAMES = Math.round(DURATION * FPS);
window.FPS = FPS;
window.renderFrame = i => { render(i / FPS); return true; };
window.grabFrame = (i, q = 0.95) => { render(i / FPS); return cv.toDataURL("image/jpeg", q); };
render(0);
})();

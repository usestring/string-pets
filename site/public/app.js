// Pixel scenes for pet.usestring.ai. Sprites, colours, easing and choreography are ported from the
// launch video (video/scene.js). Every scene draws in device pixels at integer sprite scales, so the
// pixel art stays crisp; with prefers-reduced-motion each scene draws one still frame instead.
(() => {
"use strict";

// ---------- copy buttons: wired first, so they work even when the scenes can't run ----------
const status = document.querySelector("[data-copy-status]");
for (const btn of document.querySelectorAll("button[data-copy]")) {
  btn.addEventListener("click", async () => {
    let copied = false;
    try { await navigator.clipboard.writeText(btn.dataset.copy); copied = true; } catch {
      // No async clipboard (older browser or insecure origin): select the command for a manual copy.
      const code = btn.parentElement.querySelector("code");
      const range = document.createRange(); range.selectNodeContents(code);
      const sel = getSelection(); sel.removeAllRanges(); sel.addRange(range);
    }
    if (!copied) return;
    btn.textContent = "Copied";
    if (status) status.textContent = "Install command copied";
    clearTimeout(btn.resetTimer);
    btn.resetTimer = setTimeout(() => { btn.textContent = "Copy"; if (status) status.textContent = ""; }, 1600);
  });
}

const A = window.SPRITES;
if (!A) return;

const RULE = "#E2E2DC", INK = "#111318";
const SANS_T = '"SF Pro Text", -apple-system, BlinkMacSystemFont, "Helvetica Neue", Helvetica, Arial, sans-serif';

// ---------- math (video/scene.js) ----------
const clamp = (v, a = 0, b = 1) => Math.max(a, Math.min(b, v));
const lerp = (a, b, t) => a + (b - a) * t;
const prog = (t, a, b) => clamp((t - a) / (b - a));
const easeOutQuart = t => 1 - Math.pow(1 - t, 4);
const easeInOutCubic = t => t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2;
const R = Math.round;

// ---------- sprites: 1x canvases, drawn with smoothing off at integer scale + integer coords ----------
function bake(str, w, h, pal) {
  const c = document.createElement("canvas"); c.width = w; c.height = h;
  const g = c.getContext("2d"); const img = g.createImageData(w, h);
  for (let i = 0; i < w * h; i++) {
    const col = pal[parseInt(str[i], 16)];
    img.data[i * 4] = col[0]; img.data[i * 4 + 1] = col[1]; img.data[i * 4 + 2] = col[2]; img.data[i * 4 + 3] = col[3];
  }
  g.putImageData(img, 0, 0); return c;
}
function bakePet(p) {
  const out = { width: p.width, height: p.height };
  for (const a in p.anims) out[a] = p.anims[a].map(f => bake(f, p.width, p.height, p.palette));
  return out;
}
const CAT = bakePet(A.cat);
const TEAM = A.team.map(bakePet);
const TOSSER = TEAM[A.tosser], TALKER = TEAM[A.talker], GHOST = TEAM[A.ghost];
const YS = A.yarn.size;
const YARN = A.yarn.frames.map(f => bake(f, YS, YS, A.yarn.palette));

const ANIM_FPS = { idle: 2, walk: 8, sit: 1.5, cheer: 5, sleep: 1, drag: 6, special: 5 };
const frameOf = (p, anim, t) => Math.floor(Math.max(0, t) * ANIM_FPS[anim]) % p[anim].length;
// Pet anchored at bottom-centre (x, y).
function pet(ctx, p, anim, t, x, y, s, alpha = 1, fr = null) {
  const f = fr === null ? frameOf(p, anim, t) : fr;
  ctx.save(); ctx.imageSmoothingEnabled = false; ctx.globalAlpha *= alpha;
  ctx.drawImage(p[anim][f % p[anim].length], R(x - p.width * s / 2), R(y - p.height * s), p.width * s, p.height * s);
  ctx.restore();
}
// Yarn anchored at bottom-centre; frame follows distance rolled.
function yarn(ctx, x, y, s, dist) {
  const f = ((Math.floor(dist / (s * 3)) % 4) + 4) % 4;
  ctx.save(); ctx.imageSmoothingEnabled = false;
  ctx.drawImage(YARN[f], R(x - YS * s / 2), R(y - YS * s), YS * s, YS * s); ctx.restore();
}
// Light pixel thread trailing on the floor behind the yarn.
function thread(ctx, x0, x1, y, s, alpha) {
  if (x1 <= x0 || alpha <= 0) return;
  ctx.save(); ctx.fillStyle = "#2E97FA";
  const len = x1 - x0;
  for (let x = Math.ceil(x0 / s) * s; x + s <= x1; x += s) {
    const k = clamp((x - x0) / len);
    ctx.globalAlpha = alpha * k * k * 0.55;
    ctx.fillRect(x, y - s, s, s);
  }
  ctx.restore();
}
const hline = (ctx, x0, x1, y, color, lw) => { ctx.fillStyle = color; ctx.fillRect(R(x0), R(y), R(x1 - x0), lw); };
// Rounded-rectangle path by hand: the canvas roundRect() needs Safari 16, newer than the Safari
// that macOS 11 and 12 ship with.
function rrect(ctx, x, y, w, h, r) {
  ctx.beginPath(); ctx.moveTo(x + r, y);
  ctx.arcTo(x + w, y, x + w, y + h, r); ctx.arcTo(x + w, y + h, x, y + h, r);
  ctx.arcTo(x, y + h, x, y, r); ctx.arcTo(x, y, x + w, y, r); ctx.closePath();
}

// ---------- UI pieces, in video units scaled by u (device px per unit) ----------
function wrapText(ctx, str, maxW) {
  const lines = []; let cur = "";
  for (const wd of str.split(" ")) {
    const s = cur ? cur + " " + wd : wd;
    if (ctx.measureText(s).width > maxW && cur) { lines.push(cur); cur = wd; } else cur = s;
  }
  if (cur) lines.push(cur); return lines;
}
// Matches the app's SpeechBubble: white rounded card, downward triangular tail, no header.
function bubble(ctx, u, str, cx, tipY, p, maxW, minX, maxX) {
  if (p <= 0) return;
  const px = 24 * u, padX = 20 * u, padY = 16 * u, lh = 31 * u, rad = 14 * u, tail = 12 * u, half = 0.5;
  ctx.save();
  ctx.font = `500 ${px}px ${SANS_T}`;
  const lines = wrapText(ctx, str, maxW - padX * 2);
  const tw = Math.max(...lines.map(l => ctx.measureText(l).width));
  const bw = R(tw + padX * 2), bh = R(lines.length * lh + padY * 2 - 4 * u);
  const bx = R(clamp(cx - bw / 2, minX, maxX - bw)), by = R(tipY - tail - bh);
  const e = easeOutQuart(clamp(p));
  ctx.globalAlpha *= clamp(p * 1.6);
  ctx.translate(cx, tipY); ctx.scale(lerp(0.92, 1, e), lerp(0.92, 1, e)); ctx.translate(-cx, -tipY + (1 - e) * 8 * u);
  const tx = R(clamp(cx, bx + 24 * u, bx + bw - 24 * u)), tw2 = 10 * u;
  rrect(ctx, bx, by, bw, bh, rad);
  ctx.moveTo(tx - tw2, by + bh); ctx.lineTo(tx, by + bh + tail); ctx.lineTo(tx + tw2, by + bh);
  ctx.shadowColor = "rgba(17,19,24,0.10)"; ctx.shadowBlur = 18 * u; ctx.shadowOffsetY = 4 * u;
  ctx.fillStyle = "#FFFFFF"; ctx.fill(); ctx.shadowColor = "transparent";
  // hairline outline that flows into the tail
  ctx.beginPath(); ctx.moveTo(tx + tw2, by + bh - half);
  ctx.arcTo(bx + bw - half, by + bh - half, bx + bw - half, by + half, rad); ctx.arcTo(bx + bw - half, by + half, bx + half, by + half, rad);
  ctx.arcTo(bx + half, by + half, bx + half, by + bh - half, rad); ctx.arcTo(bx + half, by + bh - half, bx + bw, by + bh - half, rad);
  ctx.lineTo(tx - tw2, by + bh - half); ctx.lineTo(tx, by + bh + tail - 1); ctx.closePath();
  ctx.strokeStyle = "#DCDCD6"; ctx.lineWidth = Math.max(1, u); ctx.stroke();
  ctx.fillStyle = INK; ctx.textBaseline = "alphabetic";
  lines.forEach((l, i) => ctx.fillText(l, R(bx + padX), R(by + padY + 22 * u + i * lh)));
  ctx.restore();
}
function cursor(ctx, u, x, y, pressed, alpha) {
  if (alpha <= 0) return;
  ctx.save(); ctx.globalAlpha *= alpha; ctx.translate(R(x), R(y));
  const s = 1.4 * u * (1 - 0.1 * pressed); ctx.scale(s, s);
  ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(0, 24); ctx.lineTo(6, 18.5); ctx.lineTo(10.2, 27.5); ctx.lineTo(13.6, 26); ctx.lineTo(9.6, 17.2); ctx.lineTo(17, 17.2); ctx.closePath();
  ctx.shadowColor = "rgba(0,0,0,0.22)"; ctx.shadowBlur = 4 * u; ctx.shadowOffsetY = 1.5 * u;
  ctx.fillStyle = "#000"; ctx.fill(); ctx.shadowColor = "transparent"; ctx.lineWidth = 1.5; ctx.strokeStyle = "#FFF"; ctx.stroke();
  ctx.restore();
}

// ---------- scenes: draw(ctx, view, t, still) with view = { W, H, dpr, lw, css } ----------
const cssNumber = (el, name, fallback) => parseFloat(getComputedStyle(el).getPropertyValue(name)) || fallback;
// Integer device-pixel scale that never exceeds the CSS scale the layout reserved room for.
const deviceScale = (cssScale, dpr) => Math.max(1, Math.floor(cssScale * dpr + 0.01));

// Video beat 2: the team on a hairline, String Cat trotting in beside its yarn on the line below.
function drawHero(ctx, v, t, still) {
  const s = deviceScale(v.css.scale, v.dpr), cs = deviceScale(v.css.catScale, v.dpr), perRow = v.css.perRow;
  const rows = Math.ceil(TEAM.length / perRow), rowH = 34 * s, slot = 26.25 * s;
  for (let r = 1; r <= rows; r++) hline(ctx, 0, v.W, r * rowH, RULE, v.lw);
  const front = rows * rowH + 24 * cs + 2.5 * s;
  hline(ctx, 0, v.W, front, RULE, v.lw);
  const wave = Math.floor(t / 9) % 3, lt = t % 9;
  TEAM.forEach((p, i) => {
    const r = Math.floor(i / perRow), k = i % perRow, count = Math.min(perRow, TEAM.length - r * perRow);
    const x = v.W / 2 + (k - (count - 1) / 2) * slot, floor = (r + 1) * rowH;
    const ph = (i * 0.37) % 1;
    const blink = !still && ((t + ph * 3.1) % 3.1) < 0.22;                     // brief idle frame flip
    const bob = !still && Math.sin((t + ph * 2) * 2.4) > 0.7 ? s : 0;          // 1 sprite-pixel lift
    const ghost = i === A.ghost ? 4 * s + (!still && Math.sin(t * 2.2) > 0 ? s : 0) : 0;
    const cheer = !still && t > 1 && i % 3 === wave && lt > 1.25 && lt < 1.25 + 0.8 + ph * 0.6;
    pet(ctx, p, cheer ? "cheer" : "idle", t + ph, x, floor - bob - ghost, s, 1, cheer ? null : blink ? 1 : 0);
  });
  const catX = v.W / 2 - 10.4 * cs, yarnRest = v.W / 2 + 14 * cs;               // video: -52 and +70 at scale 5
  if (still) {
    yarn(ctx, yarnRest, front, cs, yarnRest);
    pet(ctx, CAT, "sit", 0, catX, front, cs, 1, 0);
    return;
  }
  const yx = lerp(-12 * cs, yarnRest, easeOutQuart(prog(t, 0, 1.2)));
  thread(ctx, Math.max(-8 * cs, yx - 52 * cs), yx - 4 * cs, front, cs, 1 - prog(t, 1.2, 2.0));
  yarn(ctx, yx, front, cs, yx);
  const cp = prog(t, 0.25, 1.55);
  pet(ctx, CAT, cp < 1 ? "walk" : "sit", t, lerp(-32 * cs, catX, easeOutQuart(cp)), front, cs);
}

// Video panel 1: the cursor grabs a pet and tosses it onto a window's top edge. On the page the
// pet then hops down and walks back, so the scene loops.
function drawToss(ctx, v, t, still) {
  const u = v.W / 552, U = n => n * u;
  const floor = U(470);
  const win = { x: U(232), y: U(210), w: U(280), h: U(200) };
  rrect(ctx, win.x, win.y, win.w, win.h, U(10)); ctx.fillStyle = "#FAFAF8"; ctx.fill();
  ctx.strokeStyle = "#DADAD4"; ctx.lineWidth = v.lw;
  rrect(ctx, win.x + v.lw / 2, win.y + v.lw / 2, win.w - v.lw, win.h - v.lw, U(10)); ctx.stroke();
  hline(ctx, win.x, win.x + win.w, win.y + U(30), "#E6E6E1", v.lw);
  ["#FF5F57", "#FEBC2E", "#28C840"].forEach((c, k) => { ctx.beginPath(); ctx.arc(win.x + U(18 + k * 18), win.y + U(15), U(5), 0, Math.PI * 2); ctx.fillStyle = c; ctx.fill(); });
  hline(ctx, U(40), v.W - U(40), floor, RULE, v.lw);
  const S = Math.max(1, R(5 * u));
  const start = { x: U(120), y: floor }, lift = { x: U(150), y: floor - U(150) }, land = { x: win.x + U(150), y: win.y + U(4) };
  const c = still ? 3.2 : t % 9;
  const grab = 1.0, lifted = 1.55, release = 1.75, landT = 2.55, hop = 5.6, down = 6.1, home = 8.3;
  let px = start.x, py = start.y, anim = "idle", k;
  if (c >= grab && c < release) {
    k = easeInOutCubic(prog(c, grab, lifted)); px = lerp(start.x, lift.x, k); py = lerp(start.y, lift.y, k); anim = "drag";
  } else if (c >= release && c < landT) {
    k = prog(c, release, landT); px = lerp(lift.x, land.x, k); py = lerp(lift.y, land.y, k) - Math.sin(k * Math.PI) * U(170); anim = "drag";
  } else if (c >= landT && c < hop) {
    px = land.x; py = land.y; anim = "sit";
  } else if (c >= hop && c < down) {
    k = prog(c, hop, down); px = land.x; py = lerp(land.y, floor, k * k) - Math.sin(k * Math.PI) * U(30); anim = "drag";
  } else if (c >= down && c < home) {
    px = lerp(land.x, start.x, easeInOutCubic(prog(c, down, home))); anim = "walk";
  }
  pet(ctx, TOSSER, anim, c, px, py, S);
  // cursor: travel to the pet, grab, drag, release with a small follow-through, then drift away
  let cx, cy, press = 0;
  const handle = { dx: U(-6), dy: U(-112) };
  if (c < grab) { k = easeInOutCubic(prog(c, 0.15, grab)); cx = lerp(v.W - U(60), start.x + handle.dx, k); cy = lerp(U(150), start.y + handle.dy, k); }
  else if (c < release) { cx = px + handle.dx; cy = py + handle.dy; press = 1; }
  else { k = easeOutQuart(prog(c, release, release + 0.9)); cx = lerp(lift.x + handle.dx, lift.x + U(70), k); cy = lerp(lift.y + handle.dy, lift.y - U(160), k); }
  if (!still) cursor(ctx, u, cx, cy, press, Math.min(prog(c, 0, 0.3), 1 - prog(c, 3.4, 3.9)));
}

// Video panel 2: click a pet and it answers with a line; then String Cat says meow.
function drawTalk(ctx, v, t, still) {
  const u = v.W / 552, U = n => n * u;
  const floor = U(470);
  hline(ctx, U(40), v.W - U(40), floor, RULE, v.lw);
  const lx = U(236), catX = U(410), S = Math.max(1, R(6 * u)), catS = Math.max(1, R(4 * u));
  const c = still ? 1.6 : t % 8;
  const click = 0.6, meowT = 3.9;
  pet(ctx, TALKER, !still && c >= click && c < click + 1.4 ? "cheer" : "idle", c, lx, floor, S);
  pet(ctx, CAT, !still && c > meowT && c < meowT + 1.0 ? "idle" : "sit", c, catX, floor, catS);
  if (!still) {
    const k = easeInOutCubic(prog(c, 0.15, click));
    const away = easeOutQuart(prog(c, click + 0.35, click + 1.2));
    cursor(ctx, u, lerp(v.W - U(70), lx + U(10), k) + away * U(60), lerp(U(130), floor - U(90), k) + away * U(70),
      c >= click && c < click + 0.18 ? 1 : 0, Math.min(prog(c, 0, 0.3), 1 - prog(c, 2.4, 2.9)));
  }
  const headY = floor - 28 * S - U(18);
  bubble(ctx, u, "Did you really need Opus for that?", lx, headY,
    still ? 1 : prog(c, click + 0.06, click + 0.4) - prog(c, 3.35, 3.65), U(330), U(28), v.W - U(28));
  if (!still) bubble(ctx, u, "meow.", catX, floor - 24 * catS - U(10), prog(c, meowT, meowT + 0.35) - prog(c, 6.6, 6.9), U(200), U(28), v.W - U(28));
}

// Video panel 3: String Cat crouches, bats the yarn ball off the wall, hops.
function drawYarn(ctx, v, t, still) {
  const u = v.W / 552, U = n => n * u;
  const floor = U(470);
  hline(ctx, U(40), v.W - U(40), floor, RULE, v.lw);
  const S = Math.max(1, R(6 * u)), catX = U(150), rest = U(262), wall = v.W - U(40) - YS * S / 2;
  const c = still ? 1.5 : t % 4.5;
  const bat = 0.75, hitWall = 1.45, settle = 3.4;
  let yx;
  if (c < bat) yx = rest;
  else if (c < hitWall) yx = lerp(rest, wall, 1 - Math.pow(1 - prog(c, bat, hitWall), 1.4));
  else yx = lerp(wall, rest + U(8), easeOutQuart(prog(c, hitWall, settle)));
  yarn(ctx, yx, floor, S, c < hitWall ? yx : 2 * wall - yx);
  let anim = "idle", fr = null, hp = 0;
  if (c < bat) { anim = "special"; fr = c < bat * 0.5 ? 0 : 1; }
  else if (c < bat + 0.25) { anim = "special"; fr = 2; }
  else if (c < 2.6) { anim = "cheer"; if (still) fr = 0; else hp = Math.sin((((c - bat - 0.25) % 0.6) / 0.6) * Math.PI) * U(30); }
  pet(ctx, CAT, anim, c, catX, floor - R(hp / S) * S, S, 1, fr);
}

// Video beat 4: the ghost asleep on the band's baseline.
function drawGhost(ctx, v, t, still) {
  const s = deviceScale(v.css.scale, v.dpr);
  pet(ctx, GHOST, "sleep", t, v.W / 2, v.H, s, 1, still ? 1 : null);
}

// Video beat 5: String Cat beside its yarn on a short hairline, blinking now and then.
function drawClosing(ctx, v, t, still) {
  const s = deviceScale(v.css.scale, v.dpr), floor = v.H - v.lw;
  hline(ctx, 0, v.W, floor, RULE, v.lw);
  pet(ctx, CAT, "sit", t, v.W / 2 - 8.75 * s, floor, s, 1, !still && t % 2.6 < 0.2 ? 1 : 0);
  yarn(ctx, v.W / 2 + 17.5 * s, floor, s, 0);
}

const DRAW = { hero: drawHero, toss: drawToss, talk: drawTalk, yarn: drawYarn, ghost: drawGhost, closing: drawClosing };
// Frames per second each scene needs: full rate while something travels across it, otherwise
// just fast enough for the sprites' own 1-8 fps animations.
const FPS = { hero: t => (t < 2 ? 60 : 12), toss: () => 60, talk: () => 60, yarn: () => 60, ghost: () => 2, closing: () => 12 };

// ---------- running the scenes ----------
const reduce = matchMedia("(prefers-reduced-motion: reduce)");
const scenes = [...document.querySelectorAll("canvas[data-scene]")].map(canvas => ({
  canvas, ctx: canvas.getContext("2d"), draw: DRAW[canvas.dataset.scene], fps: FPS[canvas.dataset.scene], frame: -1,
  // The hero starts on load; the cards start the first time they scroll into view.
  t0: canvas.dataset.scene === "hero" ? performance.now() : null, visible: false, view: null,
}));

function measure(sc) {
  const rect = sc.canvas.getBoundingClientRect(), dpr = window.devicePixelRatio || 1;
  const W = Math.max(1, R(rect.width * dpr)), H = Math.max(1, R(rect.height * dpr));
  if (sc.canvas.width !== W) sc.canvas.width = W;
  if (sc.canvas.height !== H) sc.canvas.height = H;
  sc.view = { W, H, dpr, lw: Math.max(1, R(dpr)),
    css: { scale: cssNumber(sc.canvas, "--scale", 3), catScale: cssNumber(sc.canvas, "--cat-scale", 4),
      perRow: cssNumber(sc.canvas, "--per-row", 17) } };
}
function render(sc, now) {
  if (!sc.view) measure(sc);
  const { ctx, view } = sc;
  const still = reduce.matches;
  ctx.setTransform(1, 0, 0, 1, 0, 0); ctx.clearRect(0, 0, view.W, view.H); ctx.imageSmoothingEnabled = false;
  sc.draw(ctx, view, still || sc.t0 === null ? 0 : (now - sc.t0) / 1000, still);
}

let raf = 0;
function tick(now) {
  raf = 0;
  for (const sc of scenes) {
    if (!sc.visible) continue;
    if (sc.t0 === null) sc.t0 = now;
    const t = (now - sc.t0) / 1000, frame = Math.floor(t * sc.fps(t));
    if (frame !== sc.frame) { sc.frame = frame; render(sc, now); }
  }
  schedule();
}
function schedule() {
  if (!raf && !reduce.matches && !document.hidden && scenes.some(sc => sc.visible)) raf = requestAnimationFrame(tick);
}
function renderAll() { const now = performance.now(); scenes.forEach(sc => render(sc, now)); }

const io = new IntersectionObserver(entries => {
  for (const e of entries) { const sc = scenes.find(s => s.canvas === e.target); if (sc) sc.visible = e.isIntersecting; }
  schedule();
}, { rootMargin: "64px 0px" });
const ro = new ResizeObserver(entries => {
  const now = performance.now();
  for (const e of entries) { const sc = scenes.find(s => s.canvas === e.target); if (sc) { measure(sc); render(sc, now); } }
});
scenes.forEach(sc => { measure(sc); io.observe(sc.canvas); ro.observe(sc.canvas); });
renderAll();

let dprQuery = null;
function watchDpr() {
  dprQuery?.removeEventListener("change", onDpr);
  dprQuery = matchMedia(`(resolution: ${window.devicePixelRatio || 1}dppx)`);
  dprQuery.addEventListener("change", onDpr);
}
function onDpr() { scenes.forEach(measure); renderAll(); watchDpr(); }
watchDpr();
reduce.addEventListener("change", () => { renderAll(); schedule(); });
document.addEventListener("visibilitychange", schedule);
})();

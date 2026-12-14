#!/usr/bin/env bun
// Deterministic renderer: Bun.serve + raw Chrome DevTools Protocol + ffmpeg (zero npm deps).
// Usage: bun video/render.mjs [--frames N] [--keyframes-only]
import { mkdtemp, mkdir, rm, readFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join, extname, normalize, resolve, sep, dirname } from "node:path";

const ROOT = dirname(new URL(import.meta.url).pathname);
const OUT = join(ROOT, "out");
const CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const FFMPEG = "/opt/homebrew/bin/ffmpeg";
const FPS = 60, TOTAL = 1740; // 29.0s @ 60fps
const WORKERS = 4;
const args = process.argv.slice(2);
const LIMIT = args.includes("--frames") ? Number(args[args.indexOf("--frames") + 1]) : TOTAL;
const KEYFRAMES = [ // [name, seconds] — covers all 5 beats, each panel entrance, and the final frame
  ["kf_01_b1_chase", 1.5], ["kf_02_b1_bat", 2.0], ["kf_03_b1_chase", 3.2], ["kf_04_b2_yarn", 4.8], ["kf_05_b2_title", 6.5],
  ["kf_06_b2_team", 8.5], ["kf_07_b3_panel1_in", 10.6], ["kf_08_b3_panel1", 11.2], ["kf_09_b3_panel2_in", 13.0],
  ["kf_10_b3_panel2", 13.6], ["kf_11_b3_panel3_in", 15.4], ["kf_12_b3_panel3", 16.2], ["kf_13_b3_meow", 18.2],
  ["kf_14_b4_metrics", 21.5], ["kf_15_b4_cat", 23.5], ["kf_16_b5_download", 27.0], ["kf_17_final", 28.98],
];
const MIME = { ".html": "text/html", ".js": "text/javascript", ".css": "text/css" };

const server = Bun.serve({ hostname: "127.0.0.1", port: 0, async fetch(req) {
  let rel = decodeURIComponent(new URL(req.url).pathname); if (rel.endsWith("/")) rel += "index.html";
  const full = resolve(ROOT, "." + normalize("/" + rel));
  if (!full.startsWith(ROOT + sep)) return new Response("Forbidden", { status: 403 });
  const f = Bun.file(full); if (!(await f.exists())) return new Response("nf", { status: 404 });
  return new Response(f, { headers: { "Content-Type": MIME[extname(full)] || "application/octet-stream" } });
} });

const udd = await mkdtemp(join(tmpdir(), "sp-chrome-"));
const chrome = Bun.spawn([CHROME, "--headless=new", "--disable-gpu", "--remote-debugging-port=0", "--no-first-run",
  "--no-default-browser-check", "--hide-scrollbars", "--force-device-scale-factor=1", `--user-data-dir=${udd}`, "about:blank"],
  { stdout: "ignore", stderr: "ignore" });
let port;
for (let i = 0; i < 100 && !port; i++) { try { port = (await readFile(join(udd, "DevToolsActivePort"), "utf8")).split("\n")[0]; } catch { await Bun.sleep(100); } }
const ver = await (await fetch(`http://127.0.0.1:${port}/json/version`)).json();
const ws = new WebSocket(ver.webSocketDebuggerUrl);
await new Promise(r => ws.addEventListener("open", r, { once: true }));
let nextId = 1; const pending = new Map();
ws.addEventListener("message", e => { const m = JSON.parse(e.data); if (m.id && pending.has(m.id)) { const p = pending.get(m.id); pending.delete(m.id); m.error ? p.rej(new Error(JSON.stringify(m.error))) : p.res(m.result); } });
const send = (method, params = {}, sessionId) => new Promise((res, rej) => { const id = nextId++; pending.set(id, { res, rej }); ws.send(JSON.stringify({ id, method, params, sessionId })); });

async function openPage() {
  const { targetId } = await send("Target.createTarget", { url: "about:blank" });
  const { sessionId } = await send("Target.attachToTarget", { targetId, flatten: true });
  await send("Runtime.enable", {}, sessionId);
  await send("Emulation.setDeviceMetricsOverride", { width: 1920, height: 1080, deviceScaleFactor: 1, mobile: false }, sessionId);
  await send("Page.navigate", { url: `http://127.0.0.1:${server.port}/index.html` }, sessionId);
  for (let i = 0; i < 100; i++) { const r = await send("Runtime.evaluate", { expression: "typeof window.grabFrame === 'function'", returnByValue: true }, sessionId); if (r.result.value) break; await Bun.sleep(50); }
  return sessionId;
}
const evalIn = async (sid, expr) => { const r = await send("Runtime.evaluate", { expression: expr, returnByValue: true, awaitPromise: true }, sid); if (r.exceptionDetails) throw new Error(JSON.stringify(r.exceptionDetails)); return r.result.value; };

await mkdir(join(OUT, "keyframes"), { recursive: true });
const sessions = await Promise.all(Array.from({ length: WORKERS }, openPage));
const t0 = performance.now();

// Keyframes as lossless PNG straight from the canvas
for (const [name, sec] of KEYFRAMES) {
  const url = await evalIn(sessions[0], `(window.renderFrame(${Math.round(sec * FPS)}), document.getElementById('stage').toDataURL('image/png'))`);
  await Bun.write(join(OUT, "keyframes", `${name}.png`), Buffer.from(url.split(",")[1], "base64"));
}
console.log(`keyframes: ${KEYFRAMES.length} in ${((performance.now() - t0) / 1000).toFixed(1)}s`);
if (args.includes("--keyframes-only")) { cleanup(); process.exit(0); }

// Video frames: parallel pages produce JPEG q=0.97, written in order to ffmpeg stdin
const silent = join(OUT, "video_only.mp4");
const ff = Bun.spawn([FFMPEG, "-y", "-loglevel", "error", "-f", "image2pipe", "-framerate", String(FPS), "-c:v", "mjpeg", "-i", "-",
  "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "17", "-preset", "medium", "-r", String(FPS), silent], { stdin: "pipe" });
const results = new Map(); let nextWrite = 0, nextFrame = 0;
async function worker(sid) {
  while (nextFrame < LIMIT) { const i = nextFrame++; const url = await evalIn(sid, `window.grabFrame(${i}, 0.97)`); results.set(i, Buffer.from(url.split(",")[1], "base64"));
    while (results.has(nextWrite)) { ff.stdin.write(results.get(nextWrite)); results.delete(nextWrite); nextWrite++; if (nextWrite % 300 === 0) console.log(`frame ${nextWrite}/${LIMIT} ${((performance.now() - t0) / 1000).toFixed(1)}s`); } }
}
await Promise.all(sessions.map(worker));
ff.stdin.end(); await ff.exited;
console.log(`frames: ${LIMIT} in ${((performance.now() - t0) / 1000).toFixed(1)}s`);

const wav = join(OUT, "soundtrack.wav"), final = join(OUT, "string-pets-launch.mp4");
const mux = Bun.spawn([FFMPEG, "-y", "-loglevel", "error", "-i", silent, "-i", wav, "-map", "0:v", "-map", "1:a", "-c:v", "copy",
  "-c:a", "aac", "-b:a", "192k", "-shortest", "-movflags", "+faststart", final]);
await mux.exited; await rm(silent, { force: true });
console.log(`wrote ${final}`);
cleanup();
function cleanup() { try { ws.close(); } catch {} chrome.kill(); server.stop(true); rm(udd, { recursive: true, force: true }); }

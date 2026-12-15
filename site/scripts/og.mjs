#!/usr/bin/env bun
// Captures public/og.png, the link preview image: the page's hero at exactly 1200x630, as a still
// frame (reduced motion). The build command in wrangler.jsonc runs it after build-assets.mjs.
// No npm dependencies: Chrome opens public/index.html from disk and is driven over the raw Chrome
// DevTools Protocol, as in video/render.mjs.
// CHROME=<path> picks another browser than macOS Google Chrome; CHROME_FLAGS adds launch flags.
import { mkdtemp, readFile, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const PUBLIC = resolve(dirname(fileURLToPath(import.meta.url)), "..", "public");
const CHROME = process.env.CHROME || "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const NO_CHROME = `Could not start Chrome at ${CHROME}. Set CHROME to a Chrome or Chromium binary (see site/README.md).`;
const W = 1200, H = 630;

const profile = await mkdtemp(join(tmpdir(), "string-pets-og-"));
let chrome;
// A stalled Chrome (seen on a heavily loaded machine) would otherwise hang `wrangler deploy` silently.
const stalled = new Promise((_, reject) =>
  setTimeout(() => reject(new Error("Chrome did not finish capturing og.png within 60 s.")), 60_000).unref());
try {
  await Promise.race([writeOgImage(), stalled]);
} finally {
  chrome?.kill(); await rm(profile, { recursive: true, force: true });
}

async function writeOgImage() {
  try {
    chrome = Bun.spawn([CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--no-first-run",
      "--no-default-browser-check", "--remote-debugging-port=0", `--user-data-dir=${profile}`,
      ...(process.env.CHROME_FLAGS || "").split(" ").filter(Boolean), "about:blank"],
      { stdout: "ignore", stderr: "ignore" });
  } catch (err) {
    throw new Error(NO_CHROME, { cause: err });
  }
  let port;
  for (let i = 0; i < 100 && !port; i++) {
    try { port = (await readFile(join(profile, "DevToolsActivePort"), "utf8")).split("\n")[0]; } catch { await Bun.sleep(100); }
  }
  if (!port) throw new Error(NO_CHROME);
  const { webSocketDebuggerUrl } = await (await fetch(`http://127.0.0.1:${port}/json/version`)).json();
  const ws = new WebSocket(webSocketDebuggerUrl);
  await new Promise(r => ws.addEventListener("open", r, { once: true }));
  let nextId = 1; const pending = new Map(); let onLoad;
  ws.addEventListener("message", e => {
    const m = JSON.parse(e.data);
    if (m.method === "Page.loadEventFired") onLoad?.();
    const p = pending.get(m.id); if (!p) return;
    pending.delete(m.id); m.error ? p.reject(new Error(m.error.message)) : p.resolve(m.result);
  });
  const send = (method, params = {}, sessionId) => new Promise((resolve, reject) => {
    const id = nextId++; pending.set(id, { resolve, reject }); ws.send(JSON.stringify({ id, method, params, sessionId }));
  });
  const { targetId } = await send("Target.createTarget", { url: "about:blank" });
  const { sessionId } = await send("Target.attachToTarget", { targetId, flatten: true });
  await send("Emulation.setDeviceMetricsOverride", { width: W, height: H, deviceScaleFactor: 1, mobile: false }, sessionId);
  await send("Emulation.setEmulatedMedia", { features: [{ name: "prefers-reduced-motion", value: "reduce" }] }, sessionId);
  await send("Page.enable", {}, sessionId);
  const loaded = new Promise(r => { onLoad = r; });
  await send("Page.navigate", { url: pathToFileURL(join(PUBLIC, "index.html")).href }, sessionId);
  await loaded;
  await Bun.sleep(300);
  const { data } = await send("Page.captureScreenshot", { format: "png", clip: { x: 0, y: 0, width: W, height: H, scale: 1 } }, sessionId);
  await Bun.write(join(PUBLIC, "og.png"), Buffer.from(data, "base64"));
  console.log(`wrote public/og.png (${W}x${H})`);
  ws.close();
}

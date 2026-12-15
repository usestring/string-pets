import { afterEach, expect, mock, test } from "bun:test";
import worker from "../src/worker.js";

const SCRIPT = "#!/bin/bash\necho hello\n";
const realFetch = globalThis.fetch;
afterEach(() => { globalThis.fetch = realFetch; });

const assets = { fetch: mock(() => new Response("asset")) };
const call = (url, init) => worker.fetch(new Request(url, init), { ASSETS: assets });
const github = (status, body = SCRIPT) => { globalThis.fetch = mock(async () => new Response(body, { status })); };

test("plain HTTP redirects to HTTPS, keeping path and query", async () => {
  github(200);
  const res = await call("http://pet.usestring.ai/download?x=1");
  expect(res.status).toBe(301);
  expect(res.headers.get("location")).toBe("https://pet.usestring.ai/download?x=1");
  expect(globalThis.fetch).not.toHaveBeenCalled();
});

test("curl gets install.sh from main as plain text", async () => {
  github(200);
  const res = await call("https://pet.usestring.ai/download", { headers: { accept: "*/*" } });
  expect(res.status).toBe(200);
  expect(await res.text()).toBe(SCRIPT);
  expect(res.headers.get("content-type")).toBe("text/plain; charset=utf-8");
  expect(res.headers.get("x-content-type-options")).toBe("nosniff");
  expect(res.headers.get("cache-control")).toBe("public, max-age=300");
});

test("a browser is sent to the install block", async () => {
  github(200);
  const res = await call("https://pet.usestring.ai/download", { headers: { accept: "text/html,application/xhtml+xml,*/*;q=0.8" } });
  expect(res.status).toBe(302);
  expect(res.headers.get("location")).toBe("/#install");
});

test("GitHub failing gives a 502 and no script", async () => {
  github(404, "404: Not Found");
  const res = await call("https://pet.usestring.ai/download");
  expect(res.status).toBe(502);
  expect(await res.text()).not.toContain("#!/bin/bash");

  globalThis.fetch = mock(async () => { throw new TypeError("network down"); });
  expect((await call("https://pet.usestring.ai/download")).status).toBe(502);
});

test("other paths go to the static assets", async () => {
  const res = await call("https://pet.usestring.ai/");
  expect(await res.text()).toBe("asset");
});

// pet.usestring.ai: the landing page in public/, plus the installer at /download.
// Browsers asking for /download land on the page's install block; curl and wget get install.sh
// from main, so installer changes go live without a redeploy.
const INSTALLER = "https://raw.githubusercontent.com/usestring/string-pets/main/install.sh";

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.protocol === "http:") {
      url.protocol = "https:";
      return Response.redirect(url.href, 301);
    }
    if (url.pathname === "/download" || url.pathname === "/download/") return download(request);
    return env.ASSETS.fetch(request);
  },
};

async function download(request) {
  if (request.method !== "GET" && request.method !== "HEAD") {
    return new Response("Method not allowed\n", { status: 405, headers: { allow: "GET, HEAD" } });
  }
  if ((request.headers.get("accept") || "").includes("text/html")) {
    return new Response(null, { status: 302, headers: { location: "/#install", vary: "Accept" } });
  }
  let upstream = null;
  try {
    upstream = await fetch(INSTALLER, {
      cf: { cacheEverything: true, cacheTtlByStatus: { "200-299": 300, "300-599": -1 } },
    });
  } catch {
    // Network failure: answered with the 502 below.
  }
  if (upstream?.status !== 200) {
    // curl -f prints nothing on a 502, so `| bash` runs nothing.
    return new Response("Could not fetch install.sh from GitHub. Try again in a minute.\n", {
      status: 502,
      headers: { "content-type": "text/plain; charset=utf-8", "cache-control": "no-store", vary: "Accept" },
    });
  }
  if (request.method === "HEAD") await upstream.body?.cancel();
  return new Response(request.method === "HEAD" ? null : upstream.body, {
    headers: {
      "content-type": "text/plain; charset=utf-8",
      "x-content-type-options": "nosniff",
      "cache-control": "public, max-age=300",
      vary: "Accept",
    },
  });
}

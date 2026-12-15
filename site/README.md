# pet.usestring.ai

The String Pets website and its one-line installer, served by a Cloudflare Worker named
`string-pets`.

- `public/` is the static page. Its sprites, colours, type and animation come from the launch
  video in `../video/`.
- `src/worker.js` handles `/download`:
  - Browsers (an `Accept` header with `text/html`) are redirected to `/#install`.
  - Anything else (curl, wget) gets the current `install.sh` from this repo's `main` branch,
    cached at the edge for 5 minutes, so installer changes go live without a redeploy. If GitHub
    doesn't answer with a 200, the Worker returns a 502, so `curl -fsSL ... | bash` runs nothing.
  - Plain HTTP is redirected to HTTPS for every path.

## Run locally

Needs Bun and Google Chrome (see [Generated files](#generated-files)).

```bash
cd site
bunx wrangler@4.169.1 dev          # http://localhost:8787
curl -fsSL http://localhost:8787/download | bash -n
bun test                           # Worker tests
```

## Generated files

`public/sprites.js`, `public/favicon.ico`, `public/apple-touch-icon.png` and `public/og.png` are not
committed. The `build` command in `wrangler.jsonc` makes them before every `wrangler dev` and
`wrangler deploy`:

- `scripts/build-assets.mjs` takes the sprites and icons from the launch video's sprite export
  (`video/assets_data.js`).
- `scripts/og.mjs` captures the link preview image, the hero at 1200x630, in headless Google
  Chrome. It looks for Chrome at its macOS path. Elsewhere, set `CHROME` to a Chrome or Chromium
  binary, plus `CHROME_FLAGS=--no-sandbox` where Chrome's sandbox can't start (in a container,
  say).

## Deploy

Uses wrangler 4.169.1, and runs the same build as `wrangler dev`, so it needs Chrome too. Run from
`site/`:

```bash
CLOUDFLARE_API_TOKEN=... CLOUDFLARE_ACCOUNT_ID=... bunx wrangler@4.169.1 deploy
```

The route in `wrangler.jsonc` makes `pet.usestring.ai` a Workers custom domain, which Cloudflare
sets up on deploy. The `workers.dev` URL is off.

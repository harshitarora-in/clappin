# Host Clappin on clappin.app (Cloudflare Containers)

This is not needed for the hackathon run (`docker compose up --build` from the repo root is). It only puts the same Docker image on the public domain.

You need: the Workers Paid plan ($5/month), the `clappin.app` zone active in your Cloudflare account, and Docker running locally (Wrangler builds the image).

```sh
cd deploy/cloudflare
npm install
npx wrangler login          # opens the browser, no key is stored in the repo
npx wrangler deploy         # builds web/Dockerfile and publishes it on clappin.app
```

To turn on the sound-by-sound check, set the key as a secret (it never goes in a file):

```sh
npx wrangler secret put AZURE_SPEECH_KEY
npx wrangler secret put AZURE_SPEECH_REGION
```

Without it the site works and shows "Key not set".

Keep the site private with a password (the browser shows its own sign-in box; any user name works):

```sh
npx wrangler secret put SITE_PASSWORD
```

- Without `SITE_PASSWORD` the site stays locked (503), so a missing secret never leaves it open.
- To open it to everyone later, run `npx wrangler secret delete SITE_PASSWORD` and set `ALLOW_PUBLIC` to `"true"` under `vars` in `wrangler.jsonc`, then deploy.
- `/api/health` stays open and reveals nothing. `docker compose up` is not affected, because the password lives only in this Worker.

Check it: `curl https://clappin.app/api/health`

Notes
- The first visit after idle takes a few seconds while the container wakes (`sleepAfter` is 10 minutes).
- All requests go to one container, so the per-visitor and per-day limits stay accurate.
- Browsers need HTTPS for the microphone. Cloudflare provides it on the custom domain.

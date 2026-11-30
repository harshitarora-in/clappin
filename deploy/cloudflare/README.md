# Host Clappin on clappin.app (Cloudflare Containers)

This is not needed for the hackathon run (`docker compose up --build` from the repo root is). It only puts the same Docker image on the public domain.

You need: the Workers Paid plan ($5/month), the `clappin.app` zone active in your Cloudflare account, and Docker running locally (Wrangler builds the image).

```sh
cd deploy/cloudflare
npm install
npx wrangler login          # opens the browser, no key is stored in the repo
npx wrangler deploy         # builds web/Dockerfile and publishes it on clappin.app
```

The sound-by-sound check and the tidy-up step go to the Clappin platform (`api.clappin.app`, see `deploy/platform`), which holds the keys. This Worker needs no keys. Setting `AZURE_SPEECH_KEY` here as a secret makes the site call Azure directly instead; that is only needed if the platform is not used.

If the platform is unreachable, the site still works and says so.

The site is open to everyone (`ALLOW_PUBLIC` is `"true"` in `wrangler.jsonc`, and no `SITE_PASSWORD` secret is set).

To lock it again with a password (the browser shows its own sign-in box; any user name works):

```sh
npx wrangler secret put SITE_PASSWORD
```

- With `SITE_PASSWORD` set, the password is required. Without it and without `ALLOW_PUBLIC`, the site stays locked (503), so a missing secret never leaves it open by accident.
- `/api/health` stays open and reveals nothing. `docker compose up` is not affected, because the password lives only in this Worker.

Check it: `curl https://clappin.app/api/health`

Notes
- The first visit after idle takes a few seconds while the container wakes (`sleepAfter` is 10 minutes).
- All requests go to one container, so the per-visitor and per-day limits stay accurate.
- Browsers need HTTPS for the microphone. Cloudflare provides it on the custom domain.

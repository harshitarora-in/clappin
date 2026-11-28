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

Check it: `curl https://clappin.app/api/health`

Notes
- The first visit after idle takes a few seconds while the container wakes (`sleepAfter` is 10 minutes).
- All requests go to one container, so the per-visitor and per-day limits stay accurate.
- Browsers need HTTPS for the microphone. Cloudflare provides it on the custom domain.

# Clappin platform (api.clappin.app)

The one private place that holds the paid keys (Azure Speech for the sound check, OpenRouter for tidy-up). The web app
calls it; browsers and public repositories never see a key.

- `POST /v1/assess`: the sound check, through Azure.
- `POST /v1/cleanup`: the tidy-up, through OpenRouter. The model is fixed in the code.
- `POST /v1/issues` and `POST /v1/lesson`: the coach (grammar and wording slips in a sentence, and a short written lesson for
  a slip someone repeats), through OpenRouter. The model is fixed in the code. Counted as `coachPerDay`.
- `GET /v1/status`: whether each service is set up. Booleans only.
- `/admin`: the admin page. Only your email, through Cloudflare Access. Pause, limits, usage, and shared tokens.

## What protects your money

1. **A daily total for everyone** (`assessPerDay`, `cleanupPerDay`, `coachPerDay`), on the admin page. It stops every paid call once
   the day's number is reached.
2. **A kill switch**: Pause on the admin page stops every paid call immediately.
3. **Shared tokens** for people you choose: one per person, revocable, each with an hourly limit (`tokenPerHour`).
   The token is shown once when created, and only its hash is stored.
4. **A per-visitor limit** in the web server, which is where the real visitor is visible.
5. **Provider caps**, which are the real backstop: set a spend limit on the OpenRouter key and a budget alert on the
   Azure resource. Do this even though the platform has its own limits.

Keys are Worker secrets. They are never returned by any route, never logged, and never in this repository.

## Setup (once)

Run these in your own terminal, from `deploy/platform`, with your Cloudflare API token exported as before.

```sh
npm install
npx wrangler d1 create clappin-api            # copy the database_id it prints into wrangler.jsonc
npx wrangler d1 execute clappin-api --remote --file=migrations/0001_init.sql

npx wrangler secret put AZURE_SPEECH_KEY
npx wrangler secret put OPENROUTER_API_KEY
npx wrangler secret put ADMIN_EMAIL          # your email, the only one that can open /admin
npx wrangler secret put ACCESS_TEAM_DOMAIN   # e.g. yourteam.cloudflareaccess.com (Zero Trust → Settings)
npx wrangler secret put ACCESS_AUD           # from step 3 below

npx wrangler deploy
```

Then, in the Cloudflare dashboard:

1. The `clappin.app` zone must be active in the account, because `api.clappin.app` is a custom domain on it.
2. **Zero Trust → Settings**: note your team domain (for `ACCESS_TEAM_DOMAIN`).
3. **Zero Trust → Access controls → Applications → Add a self-hosted application**:
   - Domain `api.clappin.app`, path `/admin*`.
   - Policy: Allow, include Emails equal to your email.
   - Copy the **Application Audience (AUD) tag** into `ACCESS_AUD` (step above).

Only `/admin` sits behind Access. `/v1/*` stays public, so the web app and judges can use it.

## Using it

- Open `https://api.clappin.app/admin`, sign in with your email, and check that both keys show as set.
- Set the limits you want, and create a token for each person you share with. Give them the token once, and revoke it
  when they're done.
- Judges need nothing. The Docker app calls `/v1/*` with no token, and the daily total protects the budget.

## Checking it

```sh
npm test    # runs the platform's tests (no network, no keys)
```

## What this does not do

- The public routes can be called by anyone who finds them. The daily total is what limits that, so keep it at a number
  you are happy to spend in a day.
- The per-visitor limit is per visitor the web server sees. A direct caller can use a new address to avoid it, which is
  why the daily total and the provider cap matter.

# Clappin

A speaking coach that tells you **which sound to fix**, not just that you got it wrong.

Say a tricky word, then a sentence with it. Clappin scores it sound by sound, explains where to put your tongue, and checks that you are not filling your pauses with "um". It is built for people who learned English as a second language, with the usual slips in mind: *th* said as *t*, *v* as *w*, short and long vowels, dropped endings.

There are two ways to use it, from the same repository:

| | What it is | Where |
|---|---|---|
| **Web app** | Practise in your browser. Dockerised, runs with one command. | [`web/`](web) |
| **Mac app** | A native menu-bar app. Hold Right ⌘ in any app to dictate and get coached as you work. | [`Sources/`](Sources) |

## Run it

You need Docker. Then:

```bash
docker compose up --build
```

Open **http://localhost:3000**.

That is all. **No keys and no `.env` file are needed.** The main screen loads straight away, and anything that needs a key says so instead of failing.

### What to try

1. Click **Try the demo**. It plays a scripted session with no microphone, so you can see the whole flow on any browser: a word that needs a second try, the sound-by-sound feedback, rhythm advice on a sentence, and the no-fillers talk drill.
2. Click **Start today's practice** to speak for real (see below).

### Turning on the sound-by-sound check (optional)

Without a key the sound check shows **"Key not set"** and Clappin judges words from what the browser heard. To get the full scoring, copy `.env.example` to `.env` and add an Azure AI Speech key (the free F0 tier is enough):

```bash
cp .env.example .env
# edit .env, then:
docker compose up --build
```

The key lives only on the server. It is never sent to the browser, never logged, and `.env` is git-ignored.

## Speaking in the browser

- **Browser:** Chrome or Edge work best. Safari and Firefox can run the demo, but cannot listen for live practice.
- **Hold to speak:** hold the on-screen button, or hold **Right ⌘** (the Windows key on a PC). Let go to finish. Right ⌘ only works while the Clappin tab is in front, because a web page cannot listen for keys in the background. The Mac app does that.
- **Talk drill:** tap to start, tap to stop. If the microphone is not available you can type instead.
- **Privacy:** audio is recorded only while you hold the key or button. The recording is turned into one short clip, scored if the sound check is on, and dropped. Nothing is stored. Chrome's built-in speech recognition may send audio to Google to write down what it heard; that is a browser feature, not something Clappin controls.

## The Mac app

The native app has everything above, plus the global Right ⌘ dictation, progress charts, and delivery coaching (pace, fillers, which words to push or keep quick).

```bash
./scripts/build_app.sh     # builds build/Clappin.app (macOS 14+, Swift 5.10+)
```

Downloads are on the [releases page](https://github.com/harshitarora-in/clappin/releases/latest). Early builds are not notarised, so macOS may say it "can't check it for malicious software". Open **System Settings → Privacy & Security** and choose **Open Anyway**.

## How the web app is built

```
web/
  server.js          Node http server, no dependencies: static files + /api routes
  lib/azure.js       Azure Pronunciation Assessment client and response parser
  lib/limits.js      Per-visitor and daily limits on scored recordings
  public/            The app: plain JavaScript modules, no build step
    js/coach.js      Scores to plain advice (ported from the Mac app's SoundCoach)
    js/session.js    The session rules: 75 passes, two misses show the answer
    js/capture.js    Microphone, speech recognition, WAV encoding, Right ⌘ hold
    js/views.js      Screens as HTML builders
    js/main.js       Wiring
  test/              Node's built-in test runner
shared/              Words, sentences and sound tips, exported from the Swift source
```

- **Routes:** `GET /api/health`, `GET /api/status` (is the sound check set up), `POST /api/assess?reference=<text>` (a 16 kHz mono WAV, up to 30 s, answered with per-sound scores and prosody).
- **Spend guard:** scored recordings are limited per visitor per hour and for the whole server per day (`ASSESS_PER_VISITOR_PER_HOUR`, `ASSESS_TOTAL_PER_DAY`). Requests are only counted when a key is set.
- **One source of truth:** the 43 practice words and 40 sound tips come from the Mac app's Swift files. After editing them, run `python3 scripts/export_shared.py` to refresh `shared/`.

### Tests

```bash
cd web && npm test     # Node 20+, no install step
```

They cover the Azure response parser, the limits, WAV validation, the server with no key set, and the session rules (pass mark, two misses, "different word" versus "couldn't make that out", the no-fillers drill).

## What is not in the web version

The browser cannot do these, so they are Mac-only: dictating into any app, the always-on menu-bar pill, and the word-by-word loudness and pitch analysis that tells you which words to push (the browser does not give the app raw audio levels per word). The web version still gives rhythm and pitch advice for sentences when the sound check is on.

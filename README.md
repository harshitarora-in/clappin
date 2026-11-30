# Clappin

**Speak as usual. Get coached tonight.**

During the day you talk the way you already do: your prompts, your emails, your messages. Clappin captures it, trims the fillers, and types the cleaned-up version into whatever box you were using. When the day ends, it trains you on the mistakes you actually made today, and tells you **which sound to fix**, not just that you got it wrong.

The coaching scores a word sound by sound, explains where to put your tongue, offers an easier way to say it, and checks that you are not filling your pauses with "um". It is built for people who learned English as a second language, with the usual slips in mind: *th* said as *t*, *v* as *w*, short and long vowels, dropped endings.

There are two ways to use it, from the same repository:

| | What it is | Where |
|---|---|---|
| **Web app** | Try the coaching in your browser: sessions, a daily wrap-up, practice. It listens only while the tab is open, so it can't follow you into other apps. That is the Mac app. Dockerised, runs with one command. | [`web/`](web) |
| **Mac app** | A native menu-bar app. Hold Right ⌘ in any app to dictate and get coached as you work. | [`Sources/`](Sources) |

## How it works

| Mac app | Web app |
|---|---|
| [![Mac flowchart](docs/flowcharts/mac-flow.png)](docs/flowcharts/mac-flow.png) | [![Web flowchart](docs/flowcharts/web-flow.png)](docs/flowcharts/web-flow.png) |

Click a chart to see it full size. `python3 scripts/make_flowcharts.py` redraws them.

## Run it

You need Docker. Then:

```bash
docker compose up --build
```

Open **http://localhost:3000**.

That is all. **No keys and no `.env` file are needed.** The main screen loads straight away, and anything that needs a key says so instead of failing.

### What to try

1. On the first screen choose **Skip setup and look around with sample data**. It fills the boards (Today, Wrap-up, Progress) with two weeks of sample practice, and says so at the top of every screen. Practice itself is always live: you speak, and the scores are real.
2. Or do the setup: a short onboarding (your name, your goals, a hold-to-talk key, microphone check), then **Start today's session** on the Today screen.
3. **Settings → Demo data** adds sample progress, a transcript from a file or pasted text, and a button to remove it all again.
4. A session is a few drills, each with a short lesson, a few tries and a recap, then a summary. Today picks them from your goals.

The web app has the same screens as the Mac app: onboarding, **Today**, **Daily Wrap-up**, **Practice**, **Progress** and **Settings**, with the same look and the same session rules (a score of 75 passes, two misses show the answer). Finishing onboarding plays the same clap celebration as the Mac app.

The **Daily Wrap-up** is built from the sentences you speak today (three words or more), in sessions or with the **capture bar**: hold Right ⌥ (or the shortcut you chose) on any screen, or hold the button at the bottom, and what you say goes into the Wrap-up. It shows how many sentences, how many words, time spoken, words a minute, your fillers with the words marked, a **Tidy up** button on each sentence and a **Slips to work on** panel (see below). The browser can only listen while the tab is open and in front, so this is capture while you use Clappin, not all day. The words are kept in this browser only, and "Delete all" in Settings removes them.

**Word stress and emphasis.** After a "say it" try, the sound check also measures the recording, the same way as the Mac app: for a word it shows which syllable you stressed and whether it is the right one, and for a sentence it shows which words to **push** and which to **keep quick**, with a rhythm score. A try passes only if the sounds are clear and the stress is right.

**Slips and AI-written lessons.** Sentences of six words or more that you say in capture or in the talk drills are checked for grammar slips (for example "less people" for "fewer people"). Slips are grouped into patterns in the Wrap-up. For each pattern, Clappin writes a short lesson with examples and practice sentences, and puts it first in your next session as a "Your slip" drill. Built-in lessons are used when one fits.

### The paid features (no setup for you)

Three features use paid services: the **sound-by-sound check** on the "say it" drills (which also gives the stress and emphasis measurements), **Tidy up what I said**, which offers a cleaner way to say a sentence, and the **slip finder with AI-written lessons**. All go to the Clappin platform at `api.clappin.app`, which holds the keys. You don't need any keys to run the app.

- The keys live only on that platform, as server secrets. They are never in this repository, never in the Docker image, never sent to a browser and never logged.
- Usage is capped per visitor, per day for everyone, and by a kill switch on the platform. The caps are in `.env.example`.
- If the platform is unreachable, the app says so, and "say it" drills judge the words the browser heard instead.
- To use your own Azure key instead, set `AZURE_SPEECH_KEY` in `.env` (copy `.env.example`). The app then calls Azure directly and never uses the platform.
- The platform itself lives in [`deploy/platform`](deploy/platform). It is private: only its admin can change limits or create access tokens.

## Speaking in the browser

- **Browser:** Chrome or Edge work best. Safari and Firefox can show the sample data and take typed answers, but cannot listen for live practice, so the app asks you to open it in Chrome or Edge to speak.
- **Hold to talk:** hold **Right ⌘** (the Windows key on a PC), Right ⌥, or a key you choose in setup. Let go to finish. The key only works while the Clappin tab is in front, because a web page cannot listen for keys in the background. The Mac app does that.
- **Talk drills:** the fillers and "how you sound" drills are hold-to-talk too, up to a minute. If the microphone is not available you can type instead.
- **Privacy:** audio is recorded only while you hold the key. It becomes one short clip. If the sound check is on, that clip is sent to the Clappin platform for scoring and is not kept. The tidy-up step sends only the text of what you said, never audio. Your name, goals, progress and the words of the sentences you said stay in this browser's local storage. Chrome's built-in speech recognition may send audio to Google to write down what it heard; that is a browser feature, not something Clappin controls.

## The Mac app

The native app has everything above, plus the global Right ⌘ dictation, progress charts, and delivery coaching (pace, fillers, which words to push or keep quick).

```bash
./scripts/build_app.sh     # builds build/Clappin.app (macOS 14+, Swift 5.10+)
```

**Online help (Mac):** with no key of your own, the Mac app can use the same Clappin platform as the web app, so the sound-by-sound check and the tidy-up work without setup. It is **on for a new install**, and the last onboarding screen shows the switch with what it sends (a short practice recording, or the text of one sentence). Turn it off any time in **Settings → Privacy → Online help** and everything stays on your Mac. Profiles saved before this existed stay off until you turn it on.

- **Sound check:** a practice word or sentence recording is sent to `api.clappin.app`, scored by Azure, and deleted from your Mac. Everyday dictation is never sent there. If the platform can't be reached or is paused, the app scores on your Mac instead.
- **Tidy-up:** the text of a dictated sentence (never the recording) is sent to be cleaned. Each Mac is also capped at 150 sound checks and 100 tidy-ups a day, so one Mac can't use up the shared allowance.

**Privacy (Mac):** if you add your own OpenRouter key, each dictated clip is sent to OpenRouter as audio, which writes it down and cleans it up, and the text comes back. Your key is stored in your Keychain, never in the app or this repository. With online help off and no key, nothing leaves your Mac. Release builds never contain a key: only a developer build made on the developer's own Mac reads one from `.env.local`.

Downloads are on the [releases page](https://github.com/harshitarora-in/clappin/releases/latest). Early builds are not notarised, so macOS may say it "can't check it for malicious software". Open **System Settings → Privacy & Security** and choose **Open Anyway**.

## How the web app is built

```
web/
  server.js          Node http server, no dependencies: static files + /api routes
  lib/azure.js       Azure Pronunciation Assessment client and response parser
  lib/limits.js      Per-visitor and daily limits on scored recordings
  public/            The app: plain JavaScript modules, no build step
    js/runner.js     The session rules (ported from the Mac app's SessionRunner)
    js/plan.js       Goals, today's drills, Practice list, what the start button says
    js/coach.js      Scores to plain advice, text matching, fillers, vocabulary
    js/delivery.js   Pace, pauses, pitch and endings, measured in the browser
    js/stress.js     Which syllable and which words you stressed (ported from the Mac app)
    js/stressview.js The stress strip and the rhythm card
    js/insights.js   Groups the slips you made into patterns and picks the lessons to write
    js/capture.js    Microphone, speech recognition, WAV encoding, hold-to-talk key
    js/store.js      Profile, daily progress and practice log in local storage
    js/stats.js      The practice log as the numbers Progress draws
    js/charts.js     Small SVG charts
    js/onboarding.js, shell.js, sessionview.js   The screens, as HTML builders
    js/main.js       Wiring: state, recording, events
  test/              Node's built-in test runner
shared/              Words, sound tips, lessons and vocabulary, exported from the Swift source
```

- **Routes:** `GET /api/health`, `GET /api/status` (is the sound check, tidy-up and coach set up), `POST /api/assess?reference=<text>` (a 16 kHz mono WAV, up to 30 s, answered with per-sound scores, prosody and per-word timings), `POST /api/cleanup` (tidy a sentence), `POST /api/issues` (find grammar slips in a sentence) and `POST /api/lesson` (write a short lesson for a slip pattern).
- **Spend guard:** scored recordings are limited per visitor per hour and for the whole server per day (`ASSESS_PER_VISITOR_PER_HOUR`, `ASSESS_TOTAL_PER_DAY`). Requests are only counted when a key is set.
- **One source of truth:** the practice words, sound tips, grammar lessons and vocabulary come from the Mac app's Swift files. After editing them, run `python3 scripts/export_shared.py` to refresh `shared/`.

### Tests

```bash
cd web && npm test     # Node 20+, no install step
```

They cover the Azure response parser, the limits, WAV validation, the server with no key set, the stress and emphasis analysis (on synthetic audio), the slip patterns and the capture bar, and the rules: the runner (pass mark, two misses, empty tries), the daily plan, the start button, answer matching and the progress numbers.

## Security

- **No secrets in the repository, the Docker image or any browser.** The Azure and OpenRouter keys are secrets on the Clappin platform (`api.clappin.app`) only. The web server and the app never see them. Git history was scanned for keys and has none.
- **The platform's public routes are open on purpose, and capped.** Anyone can call `/v1/assess`, `/v1/cleanup`, `/v1/issues` and `/v1/lesson`, so that your Docker copy works with no keys. They accept only small, checked inputs (a short 16 kHz WAV, or a few hundred characters of text), and stop for everyone when the shared daily total is used up (400 sound checks, 300 tidy-ups, 250 slip or lesson calls). An admin kill switch pauses them at once, and spend limits are also set at Azure and OpenRouter.
- **The admin page is not public.** `/admin` sits behind Cloudflare Access, and the Worker checks the signed Access token itself (signature, audience, expiry and email). Shared tokens are stored only as hashes.
- **The web app** sends a strict Content-Security-Policy (only its own scripts run, no framing), escapes everything it shows, including text written by the AI, has no dependencies to install, and runs in Docker as a non-root user. `docker compose` listens on `127.0.0.1` only.
- **Privacy:** your words, scores and lessons stay in this browser. Only the short recording or sentence being checked is sent, and it isn't stored. See "Speaking in the browser" and "The Mac app" for what each feature sends.

## What differs from the Mac app

The browser cannot do these, so they are Mac-only: dictating into any app, the always-on menu-bar pill, listening all day outside the Clappin tab, reminders, and a personal dictionary. Everything else in the coaching is on both: the sound-by-sound check, word stress and emphasis, the Daily Wrap-up (on the web it is built from what you say while the tab is open), the slip finder and AI-written lessons, and tidy-up. The web version also has a built-in set of lessons, words and vocabulary, and its delivery drill covers pace, pauses, pitch and sentence endings.

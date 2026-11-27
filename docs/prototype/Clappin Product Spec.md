# Clappin: product spec and build starting point

A macOS menu-bar app that listens to how you speak during the day (only when you use a shortcut, or in calls you opt into), finds patterns (fillers, grammar slips, mispronounced words, long explanations), and gives you a short evening wrap-up plus a 7-minute coaching session built from your own sentences.

This file exports what the prototype (`Clappin v6.dc.html`) designs and does. Use it as a reference, not a strict spec. Data in the prototype is mocked.

**Why things are the way they are:** see `Clappin Design History.md` (v1 to v6 changes, feedback and principles).

---

## 1. Product summary

- **Platform:** macOS desktop app (window plus menu-bar item). Target window around 1280 × 840, min height 620.
- **User:** professionals who speak English at work, often non-native (Hinglish and Hindi speakers are first-class).
- **Core loop:**
  1. You talk as usual (AI chat, email dictation, calls, brainstorming).
  2. Clappin notices patterns across conversations.
  3. Each evening: wrap-up (what happened) and session (practise it), about 7 minutes.
- **Mascot:** Clapp, a cream cloud-like performer with amber-and-green headphones. Friendly coach voice, first person ("Hi, I'm Clapp").
- **Tone rules:** short sentences, no em dashes, start with what went well, never shame. Hindi words inside Hinglish are never marked as mistakes. Tone and confidence are labelled as estimates.

---

## 2. Brand and visual system

### Colours
| Token | Hex | Use |
|---|---|---|
| `deep` (Stage Green) | `#0F3B2E` | Primary dark surfaces, headings, primary buttons on light |
| `primary` | `#13865B` | Progress fills, toggles on, links, eyebrow on light |
| `soft` | `#A8D5B5` | Mint cards, stat circle, eyebrow on dark |
| `tint` | `#E1F1E6` | Light green step backgrounds |
| `cream` | `#FBF4EA` | App background, text on dark |
| `side` | `#F4EBDD` | Sidebar, small chip buttons |
| `panel` | `#FFFAF3` | Cards |
| `peach` | `#FDEBD3` | Warm cards, icon tiles, unselected pills |
| `ink` | `#242622` / `#1E2A24` | Body text, text on amber |
| `mute` | `#62675F` / `#4B544D` | Secondary text |
| `mark` (Spotlight Amber) | `#F27A1A` | Accent, primary CTA on dark, highlights, rank dots |
| `markInk` | `#B8520A` | Warning text on light ("Not set", nudges) |
| `line` | `rgba(36,38,34,.1)` | Dividers |

Alternate theme (prop `theme`): **burgundy** `deep #481D32`, `primary #74354E`, `soft #C78C9D`, `tint #EBD2D6`.

### Type
- **Sora** (500/600/700): headings, buttons, numbers, nav. Tight tracking (-0.02 to -0.05em).
- **Inter** (400/500/600): body, labels. Base 13px.
- Eyebrows: 11 to 11.5px, 700, uppercase, 0.08em tracking.
- Big numbers use `font-variant-numeric: tabular-nums`.

### Shape and depth
- Everything rounded: pills `999px` for buttons/chips/nav, cards 24 to 34px radius, icon tiles 11px.
- Soft green-tinted shadows: `0 12px 32px rgba(15,59,46,.07)`.
- Primary button height 48 to 50px.
- Icons: 24px viewBox line icons, 1.8 stroke, round caps (set: chat, mail, phone, brief, present, bulb, plus, wave, star, lines, check, chevron, close, volume, today, wrapup, practice, progress, profile, settings, keyboard, mic, globe, shield, bell, coach, user).

### Motion
- `fadeIn` on screen change (0.3s, 4px rise).
- `bob` on floating badges, `pop` on selection, `ripple` / `rec` pulse while recording, `nudge` (shake) on invalid continue, `sheet` slide-in for the drawer.
- Onboarding background colour cross-fades per step (0.5s).

### Logo
Waving hand mark (four fingers + thumb, rotated -22°) with three amber burst lines, plus lowercase "clappin" wordmark in Sora 700.

---

## 3. App structure

```
Onboarding (9 steps)  →  App shell
                          ├─ Sidebar (logo, nav, listening status card)
                          ├─ Toolbar (screen title, day switcher on Wrap-up, session CTA)
                          └─ Screens: Today, Daily Wrap-up, Practice, Progress, Profile, Settings
                             + Coaching session (full screen inside main)
                             + Insight detail drawer (right side sheet)
```

### Navigation
| Screen | Shortcut |
|---|---|
| Today | ⌘1 |
| Daily Wrap-up | ⌘2 |
| Practice | ⌘3 |
| Progress | ⌘4 |
| Profile | ⌘5 |
| Settings | ⌘6 |

- Esc closes menu, then drawer, then exits session to Wrap-up.
- Sidebar bottom card: listening status (green dot, "Listening" / paused, sub line), opens a small menu (pause, etc.).
- State persists in localStorage (screen, onboarding step, name, goals, where, feedback language, reminder time).

---

## 4. Onboarding (9 steps, 4 groups)

Group rail at top: **Intro · About you · Set up · Review**. Current group is a filled pill with amber dot; done groups show a check; reached groups are clickable. Thin progress bar. No "Step X of Y" labels shown. Bottom bar: Back (left), hint text, primary CTA (right). Invalid continue shakes the hint and turns it amber.

Keyboard: Enter = continue, ← = back, → advances on How it works, 1 to 9 toggles options on choice steps, Space = hold-to-talk on Try it.

| # | Step | Background | Content | Validation / CTA |
|---|---|---|---|---|
| 1 | Welcome | Stage Green (dark) | "Your voice deserves a **stage.**" (amber). Sub: turn everyday conversations into personalised insights and practice. Clapp performer on gold podium. | CTA "Get started", hint "About 2 minutes" |
| 2 | How it works | Cream | Three beats with tabs: **You talk** ("You talk, like always."), **Clapp notices** ("Clapp notices patterns."), **You practise** ("Each evening, seven minutes."). Visual: app tiles (AI chat, Mail, Calls, Notes) flowing to Clapp to a wrap-up card; later beats fade/scale in. | "Next" ×2 then "Continue" |
| 3 | Your name | Tint green | "First, what should Clapp call you?" Text input (max 24, autofocus). Clapp bubble changes: "Hi, I'm Clapp, your speaking coach." → "Nice to meet you, {name}." | Name required |
| 4 | Your goals | Peach | "What do you want to get better at?" Pick up to 3, ranked (order shown as numbered amber dot). Cards with icon in a rounded tile. | ≥1; custom needs text; 4th pick blocked with nudge. Hint "2 of 3 picked" |
| 5 | Where you speak | Cream | "Where do you speak during the day?" Multi-select chips with icons. "Other" reveals text input. | ≥1; other needs text |
| 6 | Feedback language | Tint green | "How should Clapp explain feedback?" Two cards (English, Hinglish), each showing a sample of how the same tip reads, for comparison. | One required |
| 7 | Try it | Stage Green (dark) | "Hold fn. Say anything." Big key visual; holding fn or Space types the sample sentence live ("So basically, I'll send the deck to Priya tomorrow."), release shows a check. Too-short hold shows a retry message. | Optional. CTA "Skip for now" until done |
| 8 | Permissions | Peach | "Three quick permissions." Microphone, Accessibility, Notifications. Each Allow opens a fake macOS system dialog. | Optional, "Skip for now" if < 3 |
| 9 | Review | Stage Green (dark) | "Looks good, {name}?" Rows with Edit buttons: Name, Goals (ranked pills, #1 in green), Where you speak, Clapp explains in, Shortcut (tested / not tried yet, button "Try"), Permissions (x of 3, button "Fix"). Missing values in amber "Not set". | CTA "Open Clappin" |

Editing from Review jumps to that step; CTA becomes "Save changes", Back becomes "Back to review".

### Goals (onboarding step 4)
| id | Label | Sub | Icon |
|---|---|---|---|
| ai | Lead meetings | Run stand-ups and updates without rambling | brief |
| clear | Pitch your ideas | Explain a plan so people say yes | bulb |
| interview | Ace interviews | Answer clearly under pressure | present |
| conf | Sound confident on calls | A steady voice with clients and seniors | phone |
| fillers | Drop the fillers | Fewer "basically", "like" and "um" | lines |
| custom | Something else | Tell Clapp in a few words | plus |

### Where you speak (step 5)
AI chat, Email & messages, Calls, Interviews, Presentations, Brainstorming, Other.

### Permission dialog copy
- Mic: "Clappin listens only while you hold your shortcut."
- Accessibility: "This lets the fn shortcut work in every app."
- Notifications: "Only for your evening wrap-up."

---

## 5. Today (dashboard)

1. **Hero (Stage Green card, 34px radius)**
   - Eyebrow: date · minutes · conversations.
   - "Good evening, **{name}**." (name in amber).
   - Clapp avatar + cream speech bubble with a one-line echo of the day.
   - Buttons: **Review my day →** (amber) and **Start today's session** (outline).
   - Right: mint circle stat "Fillers 31% fewer since Monday" with a bobbing amber badge "↓ 26 → 18 a day".
2. **Worth your attention**: 4 tappable colour tiles (kind eyebrow, title, big metric, trend pill). Open the insight drawer. Link "Full wrap-up →".
3. **Three cards row**
   - **Your goals**: ranked goals with progress bars and status line (e.g. "Basically down 31% since Monday", 68%). Edit button.
   - **Where you spoke today**: icon tile + amber bar + minutes per context. Edit button.
   - **This week** (mint): 7 day dots (done, today, future) and a streak sentence.

---

## 6. Daily Wrap-up

- Toolbar day switcher (← Thu / Today →, arrow keys too). Five mock days with their own stats and "what went well".
- Header "Your day in words." + chips: date, minutes, conversations, words, busiest period.
- **Annotated sentence card**: a real quote with numbered amber highlights:
  1. filler (filled amber) 2. grammar (filled amber) 3. pronunciation (amber outline = heard in audio) 4. clarity (light amber span). Tap opens the drawer.
- **Notes list**: numbered rows matching highlights, each opens the drawer.
- Three cards: **What went well** (mint, cheering Clapp), **By the numbers** (2.8 fillers/100 words, +37 new words, 5/5 "specifically"), **Keeps coming up** (peach; recurring issues with day counts).
- **Today's assignment** (Stage Green bar): "Explain your favourite topic in 60 seconds without saying basically." CTA starts session.

## 7. Insight detail drawer

Right sheet (max 440px) over a dim scrim. Shows: kind · source (Audio / Transcript), title, summary, 3 stats, examples (context + timestamp, what you said, better version), tip box, listen button (text-to-speech for pronunciation), CTA that starts the session at the relevant step. Also used for Profile dimensions.

Insight types in the mock: Pronunciation ("particularly"), Grammar (past tense), Filler words ("basically"), Clarity (long explanations).

---

## 8. Coaching session

Two columns: left step list (progress bar, steps with dots/checks and durations), right exercise area.

Steps: **Overview → Three words (2 min) → Past tense (2 min) → One minute (2 min) → Summary**.

- **Pronunciation item:** word, syllables with stress ("par · TIC · u · lar · ly"), IPA, example sentence, Listen (TTS at 0.8 rate), Record (max 15s), feedback.
- **Grammar item:** your own wrong sentence with the verb highlighted, hint, say it corrected aloud.
- **Fluency item:** speak for 60 seconds without the filler; timer.
- Recording flow: idle → rec (pulse, timer) → analysing (~1s) → feedback (title, tag, body, good/needs work).
- Space = record/stop, Enter = next. Coach line above each item in Clapp's voice.

## 9. Practice

Header, filter chips (All, Pronunciation, Grammar, Filler words, Clarity, Vocabulary, Fluency), list of exercises with category, duration, title, description, Start/Done. Six exercises in mock.

## 10. Progress

Two-column grid: filler-rate line chart over 6 weeks (4.1 → 2.8 per 100 words), plus other trend summaries.

## 11. Profile ("How you communicate")

Eight dimensions, each with level (1 to 5), status (Strength, Improving, Steady, Focus), observation, trend (5 weeks ago vs this week), example. Tapping opens the drawer.

Pronunciation, Grammar, Vocabulary, Fluency, Clarity, Filler words, Speaking pace, Expression (marked "estimate").

## 12. Settings (single scrolling page)

Seven sections, each with an icon, title and description, rows grouped in rounded cards.

1. **Shortcuts** (keyboard): rebindable shortcuts (click, press keys, Esc cancels): Listen `fn`, Start today's session `⌃⌥S`, Open Clappin `⌃⌥C`, Pause listening `⌃⌥P`. While listening: Hold to talk / Press to toggle, Floating pill / Menu bar only, start/stop sounds, mic name. On this Mac: show in menu bar, open at login, open wrap-up at reminder time.
2. **Listening** (mic): sources with toggles and today's stat: Shortcut listening, Calls and voice chats (Zoom, Meet, ChatGPT voice), Dictation transcripts, Imported recordings. Audio needed for pronunciation and pace.
3. **Language** (globe): You usually speak (Mostly English / Hinglish / Mostly Hindi); Explain feedback in (English / Hinglish). Exercises always in English.
4. **Privacy** (shield): analyse audio on this Mac (only text sent), keep original audio (off = deleted after analysis), keep transcripts 30 days.
5. **Notifications** (bell): wrap-up ready at 6/7/8/9 pm, weekly summary (Sunday), practice reminder (9 pm if not practised).
6. **Coaching**: start with what went well, use my own sentences, session length 5/7/10 min, start session after wrap-up.
7. **Account** (user): name, goals, plan (Clappin Personal), email.

Control types: toggle switch (green on), segmented control (macOS style), key caps, value row.

---

## 13. Data model (suggested, from the mock)

```ts
User { name; goals: GoalId[] (ranked, max 3); customGoal?; where: WhereId[]; otherWhere?;
       speakAs: 'en'|'hinglish'|'hi'; feedbackLang: 'en'|'hinglish'; reminder: '6 pm'|...; theme }
Source { id: 'listen'|'auto'|'dict'|'imp'; enabled; audio: boolean }
Utterance { id; ts; context ('Email dictation', 'Research with AI', ...); app; text; audioRef? }
Insight { id; kind: 'Pronunciation'|'Grammar'|'Filler words'|'Clarity'|...; source: 'Audio'|'Transcript';
          title; summary; stats[]; examples: {ctx, said, better}[]; tip; practiceStep }
Day { date; minutes; conversations; words; busiestPeriod; wentWell; insights: Insight[] }
Dimension { id; name; source; level 1-5; status; observation; trend: [then, now]; example }
Session { steps: { label, minutes, items: Exercise[] }[] }
Exercise { kind; coachLine; payload (word/syll/ipa/sentence | wrong sentence + hint | prompt); feedback }
GoalProgress { goalId; statusLine; pct }
Settings { shortcuts{listen, session, open, pause}; toggles{...}; mode; indicator; sessionLength }
```

## 14. Behaviour to build for real

- Global hotkey (hold fn or custom), floating listening pill, menu-bar item.
- Local speech-to-text and audio analysis on device; only text sent for coaching (LLM).
- Pattern detection: filler counts, tense errors, syllable drops/stress, sentence length, pace (wpm), rising endings (estimate).
- Hinglish awareness: do not flag Hindi words.
- Daily aggregation at reminder time, notification, wrap-up generation, session built from the day's top issues.
- Retention: delete audio after analysis by default, transcripts 30 days.

---

## 15. Assets still to produce

See `Clappin v6 image list.md` and `Clapp mascot prompts.md`.

- **Backgrounds:** `bg-stage-welcome.png` (2400×1500), `bg-stage-dark.png` (2400×1500, Try it + Review), `bg-hero-today.png` (2400×700).
- **Mascot (1024² transparent):** performer (welcome, with podium), listening (how it works), curious (name), presenter (goals), explaining (language cards), coach (tips), happy (review), achiever (Today header), cheering (what went well), thinking (analysing), sleeping (paused), oops (errors/permission denied), empty (no exercises).
- **Logo:** `logo-mark.png` (green + cream), `logo-wordmark.png` (2000×600), `app-icon.png` (1024², macOS rounded square).

In the prototype, mascot spots are circular placeholders with `data-mascot="<pose>"` attributes; swap them for the PNGs.

---

## 16. Suggested stack (if starting fresh)

- Native: SwiftUI + AppKit menu-bar extra, `Speech` / Whisper.cpp for on-device STT, global hotkey via `CGEventTap` (needs Accessibility).
- Or cross-platform: Tauri/Electron + React, with a native helper for hotkey and audio.
- Coaching text: LLM API with the user's own sentences; keep prompts in feedback language.

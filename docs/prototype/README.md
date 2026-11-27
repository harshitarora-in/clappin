# Clappin

> Start here. This is the entry point for anyone (or any AI) building Clappin.

## The idea

People who speak English at work, often as a second language, rarely get feedback on how they actually speak. Courses use generic material. Real conversations go by without anyone noticing the patterns.

**Clappin is a speaking coach that learns from your real day.** It runs quietly on your Mac and listens only when you hold a shortcut or join a call you've opted into. It notices patterns across all your conversations: filler words, repeated grammar slips, words you mispronounce, explanations that ramble. Each evening it gives you a short wrap-up and a 7-minute practice session built from your own sentences.

**One line:** Your voice deserves a stage.

### Who it's for
- Professionals who speak English at work: meetings, pitches, interviews, client calls, AI chats, dictated emails.
- Especially Hinglish and Hindi speakers. Mixing languages is normal, not an error.

### What makes it different
- **Your own words.** Exercises come from what you said today, not a textbook.
- **Passive.** No extra effort during the day. You talk as you already do.
- **Tiny daily habit.** About 7 minutes in the evening.
- **Private by default.** Audio is analysed on device and deleted after analysis. Only text goes to the coach.
- **Kind coach.** Clapp, a performer mascot, starts with what went well.

### Not in scope (for now)
- Not a full language course or a grammar textbook.
- Not real-time correction during calls. Feedback comes later, in the evening.
- Not a meeting recorder or transcription product.
- Not scoring people's accent. The goal is clarity, not a "native" accent.

### TODO (fill in)
- Business model / pricing (the prototype only shows "Clappin Personal"):
- Platforms after macOS:
- Success metrics (e.g. day-7 retention, sessions per week, filler rate drop):
- Competitors / references:
- Launch market:

## Files

| File | What it is |
|---|---|
| `README.md` | This file. The idea and how to read the rest |
| `Clappin Product Spec.md` | Features, screens, copy, brand tokens, data model, behaviour |
| `Clappin Design History.md` | v1 to v6 changes and why. Read this before changing direction |
| `Clappin v6.dc.html` | Current clickable prototype. Open in a browser. Source of truth for layout and copy |
| `Clappin v1 to v5`, `Onboarding Directions` | Earlier versions, for reference only |
| `Clappin v6 image list.md`, `Clapp mascot prompts.md` | Image and mascot generation briefs |
| `uploads/Refined Dark Green Brand Board v3.png` | Brand board |

## How to use this with Cursor

- Treat the prototype as a **reference, not code to port**. It is a single-file design mock with fake data and inline styles. Rebuild it properly.
- Keep the **principles** in the Design History file. Feel free to change layouts.
- Data in the prototype is mocked. Real detection logic needs to be built (see Spec section 14).

## Suggested build order

1. App shell: menu-bar item, main window, sidebar nav, settings storage.
2. Global hold-to-talk shortcut and floating listening pill (needs Accessibility and Microphone permissions).
3. On-device speech-to-text. Store utterances with context and timestamp.
4. Onboarding (9 steps), wired to real settings and permissions.
5. Analysis v1: filler counts, sentence length, pace. Then grammar (past tense) via LLM. Then pronunciation.
6. Daily aggregation, Today and Wrap-up screens, evening notification.
7. Coaching session generated from the day's top 3 issues.
8. Practice, Progress, Profile.
9. Brand pass: mascot images, backgrounds, app icon.

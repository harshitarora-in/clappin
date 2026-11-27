# Clappin: design history, v1 to v6

Why each version changed. Read this with `Clappin Product Spec.md`. The rationale comes from our review rounds and from comparing the version files. Where a reason is inferred rather than stated, it is marked *(inferred)*.

Files: `Clappin.dc.html` (v1), `Clappin v2.dc.html`, `Clappin v3.dc.html`, `Clappin Onboarding Directions.dc.html` (v4 exploration), `Clappin v5.dc.html`, `Clappin v6.dc.html` (current). Brand reference: `uploads/Refined Dark Green Brand Board v3.png`.

---

## v1: first full prototype

**What it was**
- macOS window with sidebar plus every core screen: Onboarding, Personalisation, Sources, Today, Daily Wrap-up, Insight drawer, Coaching session, Practice, Progress, Profile, Settings.
- Muted forest palette (`#153D32` deep, `#286B50` primary, cream `#F6F2E9`) with a **coral** accent (`#E98768`).
- Onboarding headline: "Your everyday conversations can make you a better communicator."
- Settings split into tabs.

**What we learned**
- The core loop worked: listen, notice, wrap-up, practise. Every later version kept it.
- The annotated sentence (highlights you tap for detail) in Wrap-up was the strongest idea and stayed through v6.
- Onboarding was just three generic screens: intro, personalisation, sources. It didn't feel personal and didn't show the product working.

## v2: richer onboarding and personalisation

**Changes**
- Onboarding grew into a long personalisation flow: goals, which language you usually speak (`SPEAK`: English / Hinglish / Hindi), feedback language (`FB`), use cases (`USES`), shortcut choice (`SC`), apps (`APPS`).
- Sources became part of onboarding instead of a separate screen.

**Why**
- To make Clappin feel built for the user from the first minute.
- Hinglish support became a core idea: the target user mixes Hindi and English, so Hindi words must never be marked as mistakes, and feedback can be explained in Hinglish.

**Problem it created**
- Too many questions and too many screens (the file nearly doubled in size). Onboarding felt like a form.

## v3: simplify and calm down

**Changes**
- Code and UI cut back by about a third. Onboarding questions trimmed, `USES` and `APPS` dropped.
- Typography made lighter (Sora max 600), tokens tidied (`panel`, `faint`, `mark` / `markInk` instead of coral and coral tint).
- Copy got more human: Profile became "How you communicate". The session got an intro: "Seven minutes, three things from today." and an end: "Done for today."
- Goals became skill-based: Speak more confidently, Communicate more clearly, Improve pronunciation, Reduce filler words, Fix grammar I repeat, Build vocabulary.

**Why**
- v2 was too dense. The aim was less on screen, more whitespace, a calmer coaching tone.
- The Coaching, Practice, Progress and Profile layouts settled here. v6 still uses the v3 layouts, restyled.

## v4: onboarding directions exploration (`Clappin Onboarding Directions.dc.html`)

Three onboarding directions compared side by side:
- **A, Marks:** editorial, built around the highlight marks from Wrap-up.
- **B, Clap:** playful and stage-like, with the mascot (`B_STAGE`), the first appearance of Clapp.
- **C, Console:** technical, with mono type (JetBrains Mono), terminal feel.

Also tried: the **3-beat "How it works"** (`BEATS`), sample feedback per language (`SAMPLES`), and the hold-to-talk **try-it sentence** (`SENT`).

**Outcome**
- The mascot and stage direction (B) won, which led to the name "Clapp" and the "stage" metaphor.
- The 3 beats, the language samples and the try-it moment were carried into v5.
- Console was dropped: too cold for a confidence product. *(inferred)*

## v5: structured 9-step onboarding and a goal-driven dashboard

**Changes**
- Onboarding rebuilt as **9 steps in 4 groups** (Intro, About you, Set up, Review): Welcome, How it works, Name, Goals, Where you speak, Feedback language, Try it, Permissions, Review.
- Each step gets its own background colour. Dark steps are used for the big moments (Welcome, Try it).
- Validation with hints and a shake nudge. Keyboard support (Enter, arrows, number keys, Space to talk).
- Review screen with Edit per row, which returns you to Review after saving.
- Fake macOS permission dialogs, each with a one-line reason.
- **Goals rewritten as concrete use cases** instead of abstract skills: Lead meetings, Pitch your ideas, Ace interviews, Sound confident on calls, Drop the fillers, Something else (custom text). Pick up to 3, ranked.
- New "Where you speak" step (AI chat, Email & messages, Calls, Interviews, Presentations, Brainstorming, Other).
- Today shows goal progress (`GOAL_PROG`) and minutes per context (`WHERE_MIN`) tied to onboarding answers.

**Why**
- Users relate to situations ("I have to pitch") more than to skills ("improve clarity").
- Grouped steps make a 9-step flow feel short. Each answer visibly shapes the dashboard, so the questions feel worth answering.

**Problems flagged**
- Visuals still felt generic. The Review step on coral (`#E98768`) clashed. The brand needed a stronger identity.

## v6: Stage brand, polish and simplification (current)

**Brand**
- New Stage brand from the brand board: **Stage Green `#0F3B2E`**, brighter primary `#13865B`, mint `#A8D5B5`, warmer cream `#FBF4EA`, peach `#FDEBD3`, **Spotlight Amber `#F27A1A`** replacing coral.
- Welcome copy: "Your voice deserves a **stage.**" Clapp the performer sits on a gold podium.
- Clapp mascot placeholders (amber headphones) at key moments, each tagged with `data-mascot="<pose>"`.
- Shapes rounder everywhere: pill buttons, cards with 24 to 34px radius, soft green shadows.

**Onboarding feedback applied**
- Removed "Step X of Y" labels. The group rail plus progress bar is enough.
- Removed em dashes from all copy (tone rule).
- Goal and app cards simplified, with icons in rounded tiles.
- The feedback language step shows a side-by-side sample of how a tip reads in English vs Hinglish.
- Review is a dark, full summary with Edit / Try / Fix buttons. Missing values are shown in amber.

**Dashboard feedback applied**
- Today simplified and spaced out: a dark hero with the greeting, a Clapp speech bubble, two CTAs and a single big stat (fillers −31%). Then "Worth your attention" tiles. Then three cards (goals, where you spoke, this week).
- Wrap-up: a clearer annotated sentence, numbered notes, "What went well" / "By the numbers" / "Keeps coming up", and the assignment bar.
- Fewer elements per card, more gap between sections.

**Tried and removed**
- **Spotlight and curtain effects** (CSS light cones and curtains on the stage screens) looked cheap and fought the content. They were replaced with placeholder backgrounds, to be swapped for generated images (`bg-stage-welcome`, `bg-stage-dark`, `bg-hero-today`).

**Settings**
- Changed from tabs to **one scrollable page with 7 sections** (Shortcuts, Listening, Language, Privacy, Notifications, Coaching, Account), each in rounded cards with an icon and description. Easier to scan, and nothing hidden behind tabs.

**Kept from v3**
- The Coaching session, Practice, Progress and Profile layouts, restyled with the new buttons and cards.

---

## Principles that emerged (keep these)

1. **Your own words.** Every insight and exercise comes from something the user actually said.
2. **Short and evening-sized.** About 7 minutes a day. Never more than three focus items.
3. **Start with what went well.** The coach is encouraging, never scolding.
4. **Concrete over abstract.** Use cases, real sentences, real counts ("26 → 18 a day").
5. **Hinglish is not an error.** Language choice is respected, and feedback can be in Hinglish.
6. **Honest about estimates.** Tone and confidence are labelled as estimates.
7. **Privacy visible.** Listen only on shortcut, analyse audio on device, delete audio by default.
8. **Less on screen.** Each version that removed things got better feedback than each version that added them.

## Open items

- Generate the 13 mascot poses, 3 backgrounds and 3 logo files (see `Clappin v6 image list.md`, `Clapp mascot prompts.md`).
- Swap the placeholders (`data-mascot`, placeholder backgrounds) for real images.
- Coaching, Practice, Progress and Profile have not had the v6 simplification pass yet.

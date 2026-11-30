#!/usr/bin/env python3
"""Draws the two flowcharts (web app, Mac app) for the submission PDF.

    python3 scripts/make_flowcharts.py

Writes docs/flowcharts/{web,mac}-flow.html and renders each to a 2x PNG with headless Chrome. The layout is
hand-placed so the charts read left to right, one band per stage of the day. Edit the node lists below to change
a chart, then run this again.
"""
import html
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "docs", "flowcharts")
FONTS = os.path.join(ROOT, "web", "public", "fonts")
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"

W = 1640
INK, DEEP, MARK, MARK_INK, MUTE = "#1E2A24", "#0F3B2E", "#F27A1A", "#B8520A", "#62675F"
STYLE = {  # fill, stroke, title colour, detail colour
    "step": ("#FFFAF3", "#D9CDB8", DEEP, MUTE),
    "start": ("#13865B", "#13865B", "#FFFFFF", "#DDF3E8"),
    "end": ("#13865B", "#13865B", "#FFFFFF", "#DDF3E8"),
    "service": (DEEP, DEEP, "#FFFFFF", "#CFE3DA"),
    "data": ("#FDEBD3", "#F0C791", MARK_INK, "#7A4A1E"),
    "decision": ("#FFF1DE", MARK, MARK_INK, MARK_INK),
}


class Chart:
    def __init__(self, title, subtitle, height, lanes):
        self.title, self.subtitle, self.h, self.lanes = title, subtitle, height, lanes
        self.nodes, self.parts, self.n = {}, [], 0

    # ---- nodes ----
    def node(self, key, kind, x, cy, w, title, detail="", h=88, num=True):
        self.nodes[key] = (x, cy, w, h, kind)
        fill, stroke, tc, dc = STYLE[kind]
        y = cy - h / 2
        badge = ""
        if num and kind not in ("decision",):
            self.n += 1
            badge = (f'<circle cx="{x + 4}" cy="{y + 4}" r="13" fill="{MARK}"/>'
                     f'<text x="{x + 4}" y="{y + 9}" text-anchor="middle" font-family="Sora" font-weight="700" '
                     f'font-size="14" fill="#fff">{self.n}</text>')
        if kind == "decision":
            pts = f"{x},{cy} {x + w / 2},{y} {x + w},{cy} {x + w / 2},{y + h}"
            shape = f'<polygon points="{pts}" fill="{fill}" stroke="{stroke}" stroke-width="2.5"/>'
            inset, box_w = w * 0.22, w * 0.56
            body = (f'<foreignObject x="{x + inset}" y="{y}" width="{box_w}" height="{h}"><div xmlns="http://www.w3.org/1999/xhtml" '
                    f'class="t center"><b style="color:{tc}">{html.escape(title)}</b></div></foreignObject>')
        else:
            shape = f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="16" fill="{fill}" stroke="{stroke}" stroke-width="2"/>'
            d = f'<span style="color:{dc}">{html.escape(detail)}</span>' if detail else ""
            body = (f'<foreignObject x="{x + 12}" y="{y}" width="{w - 24}" height="{h}"><div xmlns="http://www.w3.org/1999/xhtml" '
                    f'class="t"><b style="color:{tc}">{html.escape(title)}</b>{d}</div></foreignObject>')
        self.parts.append(shape + body + badge)

    def at(self, key, side):
        x, cy, w, h, _ = self.nodes[key]
        return {"L": (x, cy), "R": (x + w, cy), "T": (x + w / 2, cy - h / 2), "B": (x + w / 2, cy + h / 2)}[side]

    # ---- edges ----
    def edge(self, points, label=None, label_at=None, arrow=True):
        pts = [self.at(*p.split(":")) if isinstance(p, str) else p for p in points]
        d = "M" + " L".join(f"{px},{py}" for px, py in pts)
        marker = ' marker-end="url(#arrow)"' if arrow else ""
        self.parts.append(f'<path d="{d}" fill="none" stroke="{DEEP}" stroke-width="2.2" stroke-linejoin="round"{marker}/>')
        if label:
            lx, ly = label_at or ((pts[0][0] + pts[1][0]) / 2, (pts[0][1] + pts[1][1]) / 2 - 12)
            tw = 8 * len(label) + 14
            self.parts.append(f'<rect x="{lx - tw / 2}" y="{ly - 12}" width="{tw}" height="22" rx="11" fill="#fff" stroke="{MARK}" stroke-width="1.5"/>'
                              f'<text x="{lx}" y="{ly + 4}" text-anchor="middle" font-family="Inter" font-weight="700" font-size="12.5" fill="{MARK_INK}">{html.escape(label)}</text>')

    def render(self):
        lanes = ""
        for name, y, h, note in self.lanes:
            lanes += (f'<rect x="14" y="{y}" width="{W - 28}" height="{h}" rx="22" fill="#F6EDDF" stroke="#E7DAC4"/>'
                      f'<text x="40" y="{y + 28}" font-family="Inter" font-weight="800" font-size="13" letter-spacing="1.4" fill="{MARK_INK}">{html.escape(name)}'
                      f'<tspan font-weight="500" letter-spacing="0" fill="{MUTE}" font-size="13">   {html.escape(note)}</tspan></text>')
        legend = ""
        items = [("step", "A step"), ("decision", "A choice"), ("service", "Online service"), ("data", "Saved on your device")]
        lx = W - 40 - 640
        for kind, text in items:
            fill, stroke, _, _ = STYLE[kind]
            if kind == "decision":
                legend += f'<polygon points="{lx},50 {lx + 11},40 {lx + 22},50 {lx + 11},60" fill="{fill}" stroke="{stroke}" stroke-width="2"/>'
            else:
                legend += f'<rect x="{lx}" y="40" width="22" height="20" rx="6" fill="{fill}" stroke="{stroke}" stroke-width="2"/>'
            legend += f'<text x="{lx + 30}" y="55" font-family="Inter" font-weight="600" font-size="13.5" fill="{INK}">{text}</text>'
            lx += 30 + 8 * len(text) + 28
        svg = f'''<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{self.h}" viewBox="0 0 {W} {self.h}">
<defs><marker id="arrow" viewBox="0 0 10 10" refX="8.5" refY="5" markerWidth="8" markerHeight="8" orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="{DEEP}"/></marker></defs>
<rect width="{W}" height="{self.h}" fill="#FBF4EA"/>
<text x="40" y="52" font-family="Sora" font-weight="700" font-size="30" fill="{DEEP}">{html.escape(self.title)}</text>
<text x="40" y="82" font-family="Inter" font-size="15" fill="{MUTE}">{html.escape(self.subtitle)}</text>
{legend}{lanes}{"".join(self.parts)}</svg>'''
        return f'''<!doctype html><meta charset="utf-8"><style>
@font-face {{ font-family: Inter; src: url("file://{FONTS}/Inter.ttf"); font-weight: 100 900; }}
@font-face {{ font-family: Sora; src: url("file://{FONTS}/Sora.ttf"); font-weight: 100 900; }}
html, body {{ margin: 0; background: #FBF4EA; }}
.t {{ height: 100%; display: flex; flex-direction: column; justify-content: center; font-family: Inter; font-size: 12.5px; line-height: 1.32; }}
.t b {{ font-family: Sora; font-size: 15px; line-height: 1.2; margin-bottom: 3px; font-weight: 600; }}
.t.center {{ align-items: center; text-align: center; }}
.t.center b {{ font-size: 14px; margin: 0; }}
</style>{svg}'''


def save(chart, name):
    os.makedirs(OUT, exist_ok=True)
    page = os.path.join(OUT, f"{name}.html")
    png = os.path.join(OUT, f"{name}.png")
    with open(page, "w") as f:
        f.write(chart.render())
    subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=2",
                    f"--window-size={W},{chart.h}", f"--screenshot={png}", f"file://{page}"],
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    print("wrote", png)


# ======================================================================================================================
# Mac app
# ======================================================================================================================

def mac():
    c = Chart("Clappin for Mac: how a day works",
              "Speak as usual all day. Clappin cleans it as you work, then trains you on your own mistakes when the day ends.",
              1070, [("ONE TIME", 100, 190, "First launch"),
                     ("DURING THE DAY", 310, 420, "Happens in any app, all day"),
                     ("WHEN THE DAY ENDS", 750, 290, "Coaching from what you actually said")])
    a = 200
    c.node("a1", "start", 40, a, 170, "Open Clappin", "First launch only")
    c.node("a2", "step", 250, a, 220, "Welcome", "Speak as usual. Get coached tonight.")
    c.node("a3", "step", 510, a, 220, "About you", "Your name, goals and hold-to-talk shortcut")
    c.node("a4", "step", 770, a, 250, "Allow access", "Microphone, Speech, Input Monitoring, Accessibility")
    c.node("a5", "step", 1060, a, 250, "Review", "The Online help switch is on, and says what it sends")
    c.node("a6", "end", 1350, a, 250, "Clap celebration", "Your day starts now")
    for p, q in [("a1", "a2"), ("a2", "a3"), ("a3", "a4"), ("a4", "a5"), ("a5", "a6")]:
        c.edge([f"{p}:R", f"{q}:L"])

    mid = 525
    c.node("b1", "step", 40, mid, 230, "Hold your shortcut and speak", "In any app: prompts, emails, messages")
    c.node("b2", "step", 310, mid, 250, "Speech becomes text", "On this Mac, with Apple Speech. Nothing is sent yet.")
    c.node("b3", "decision", 600, mid, 190, "How is the text cleaned?", h=130, num=False)
    c.node("b4", "service", 910, 410, 280, "Send the audio to OpenRouter", "It writes it down and tidies it. Needs your own key.", num=False)
    c.node("b6", "service", 910, mid, 280, "Tidy the text online", "Only the text goes to api.clappin.app. No key needed.", num=False)
    c.node("b7", "step", 910, 640, 280, "Trim the fillers here", "um, uh and you know are removed. Nothing is sent.", num=False)
    c.node("b8", "step", 1250, 470, 350, "The clean text is typed", "Right where your cursor is, in the app you were using")
    c.node("b9", "data", 1250, 610, 350, "Saved on this Mac", "Words, time, fillers and slips. This feeds tonight's coaching.")
    c.edge(["a6:B", (1475, 300), (28, 300), (28, mid), "b1:L"])
    c.edge(["b1:R", "b2:L"])
    c.edge(["b2:R", "b3:L"])
    c.edge(["b3:R", (845, mid), (845, 410), "b4:L"], "Own key", (852, 392))
    c.edge(["b3:R", "b6:L"], "Online help", (852, mid - 16))
    c.edge(["b3:R", (845, mid), (845, 640), "b7:L"], "Neither", (852, 622))
    for k in ("b4", "b6", "b7"):
        y = c.at(k, "R")[1]
        c.edge([f"{k}:R", (1220, y), (1220, 470)], arrow=False)
    c.edge([(1220, 470), "b8:L"])
    c.edge(["b8:B", "b9:T"])

    r1, r2 = 850, 975
    c.node("c1", "start", 40, r1, 170, "Evening reminder", "A nudge with today's numbers")
    c.node("c2", "step", 250, r1, 230, "Daily Wrap-up", "Sentences, words, time, pace and fillers from today")
    c.node("c3", "step", 520, r1, 240, "Today's session", "Drills built from the mistakes you made")
    c.node("c4", "step", 800, r1, 240, "A drill", "A short lesson, then three tries. Hear it first, or skip it.")
    c.node("c5", "service", 1080, r1, 260, "Sound-by-sound check", "Online help: Azure scores each sound. Otherwise checked on this Mac.")
    c.node("c6", "decision", 1090, r2, 240, "Score 75 or more?", h=100, num=False)
    c.node("c7", "end", 740, r2, 310, "Session summary", "What you passed, your streak, Progress charts and what to work on next")
    c.node("c8", "step", 1390, r2, 220, "Try again", "After 2 misses the answer is shown", num=False)
    c.edge(["b9:B", (1425, 740), (28, 740), (28, r1), "c1:L"])
    for p, q in [("c1", "c2"), ("c2", "c3"), ("c3", "c4"), ("c4", "c5")]:
        c.edge([f"{p}:R", f"{q}:L"])
    c.edge(["c5:B", (1210, 895), (1210, 925)])
    c.edge(["c6:L", "c7:R"], "Yes", (1070, r2 - 20))
    c.edge(["c6:R", "c8:L"], "Not yet", (1350, r2 - 20))
    c.edge(["c8:T", (1500, r1), "c5:R"])
    return c


# ======================================================================================================================
# Web app
# ======================================================================================================================

def web():
    c = Chart("Clappin on the web: try the coaching in your browser",
              "The same coaching as the Mac app, while the tab is open: sessions or hold-to-capture, then the Wrap-up finds your slips and writes lessons.",
              1210, [("START", 100, 285, "Nothing to install, no keys"),
                     ("PRACTISE", 410, 400, "Today's session"),
                     ("REVIEW", 830, 360, "What you said, and what to fix")])
    a = 205
    c.node("a1", "start", 40, a, 250, "Open the site", "clappin.app, or Docker on localhost:3000. No keys needed.")
    c.node("a2", "step", 330, a, 250, "Welcome", "Speak as usual. Get coached tonight.")
    c.node("a3", "decision", 620, a, 220, "Set up, or just look?", h=110, num=False)
    c.node("a4", "step", 900, a, 270, "Do the setup", "Name, goals, hold-to-talk key, microphone check")
    c.node("a5", "end", 1210, a, 230, "Clap celebration", "Your day starts now")
    c.node("a6", "data", 900, 315, 270, "Look around with sample data", "Sample data on the boards, with a banner saying so. Practice is still live.", h=76, num=False)
    c.edge(["a1:R", "a2:L"])
    c.edge(["a2:R", "a3:L"])
    c.edge(["a3:R", "a4:L"], "Set up", (870, a - 24))
    c.edge(["a4:R", "a5:L"])
    c.edge(["a3:B", (730, 315), "a6:L"], "Just look", (815, 300))

    m = 530
    c.node("b1", "start", 40, m, 160, "Today", "Your goals, today's session")
    c.node("b2", "step", 240, m, 190, "Overview", "The drills picked from your goals")
    c.node("b3", "step", 470, m, 210, "A drill", "A short lesson, then three tries")
    c.node("b4", "step", 720, m, 200, "You answer", "Hold to talk, or type instead")
    c.node("b5", "decision", 960, m, 210, "Is it a say-it word?", h=110, num=False)
    c.node("s1", "service", 1260, 475, 300, "Sounds, stress and rhythm", "The site's server sends a short clip to api.clappin.app (Azure). Stress and emphasis are measured in your browser. If paused, the browser checks it.", h=104, num=False)
    c.node("n1", "step", 1260, 592, 300, "Checked in your browser", "Fillers, grammar, word choice, pace and pauses", h=76, num=False)
    c.node("b6", "decision", 1000, 705, 230, "Score 75 or more?", h=110, num=False)
    c.node("r1", "step", 690, 705, 260, "Try again", "After 2 misses the answer is shown, then you move on", h=76, num=False)
    c.edge(["a5:B", (1325, 397), (28, 397), (28, m), "b1:L"])
    c.edge([(1325, 315), (1325, 250)], arrow=False)  # the demo path joins the setup path
    c.edge(["a6:R", (1325, 315)], arrow=False)
    for p, q in [("b1", "b2"), ("b2", "b3"), ("b3", "b4"), ("b4", "b5")]:
        c.edge([f"{p}:R", f"{q}:L"])
    c.edge(["b5:R", (1215, m), (1215, 475), "s1:L"], "Yes", (1238, 456))
    c.edge(["b5:R", (1215, m), (1215, 592), "n1:L"], "No", (1238, 574))
    c.edge(["s1:R", (1600, 475), (1600, 705), "b6:R"])
    c.edge(["n1:R", (1600, 592)], arrow=False)
    c.edge(["b6:L", "r1:R"], "Not yet", (975, 685))
    c.edge(["r1:T", "b4:B"])
    r1, r2 = 925, 1050
    c.node("c1", "step", 40, r1, 230, "Session summary", "What you passed, and your streak")
    c.node("c2", "step", 310, r1, 330, "Wrap-up", "Sentences from sessions and the hold-to-capture bar (any screen, tab open): words, time, fillers. Tidy up any sentence.", h=104)
    c.node("c3", "service", 680, r1, 330, "Slips and AI-written lessons", "api.clappin.app finds grammar slips in sentences of 6+ words, groups them, and writes a short lesson for each pattern.", h=104)
    c.node("c5", "step", 1050, r1, 290, "Fix drills in your next session", "\u201cYour slip\u201d drills come first, built from what you said")
    c.node("c6", "step", 40, r2, 230, "Progress", "14-day charts and what to work on next")
    c.node("c4", "data", 310, r2, 420, "Saved in this browser only", "Your words, slips, lessons and scores stay here. Delete everything any time in Settings.")
    c.edge(["b6:B", (1115, 820), (28, 820), (28, r1), "c1:L"], "Yes", (1130, 788))
    for p, q in [("c1", "c2"), ("c2", "c3"), ("c3", "c5")]:
        c.edge([f"{p}:R", f"{q}:L"])
    c.edge(["c1:B", "c6:T"])
    c.edge(["c6:R", "c4:L"])
    return c


if __name__ == "__main__":
    which = sys.argv[1:] or ["mac", "web"]
    if "mac" in which:
        save(mac(), "mac-flow")
    if "web" in which:
        save(web(), "web-flow")

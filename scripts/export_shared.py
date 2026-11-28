#!/usr/bin/env python3
"""Exports the practice content from the Swift app into JSON that the web app reads.

The Swift source stays the single source of truth for the words, sentences and sound tips, so the macOS app and
the web app teach exactly the same things. Run this again after editing either Swift file:

    python3 scripts/export_shared.py
"""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SERVICES = ROOT / "Sources" / "Clappin" / "Services"
OUT = ROOT / "shared"


def decode(text: str) -> str:
    """Swift writes curly quotes as \\u{201C}. Turn them back into characters."""
    return re.sub(r"\\u\{([0-9A-Fa-f]+)\}", lambda m: chr(int(m.group(1), 16)), text)


def words() -> list[dict]:
    source = (SERVICES / "Pronunciation.swift").read_text(encoding="utf-8")
    pattern = re.compile(r'\.init\(word: "(.*?)", respelling: "(.*?)", tip: "(.*?)", sentence: "(.*?)"\)')
    found = [
        {"word": decode(w), "respelling": decode(r), "tip": decode(t), "sentence": decode(s)}
        for w, r, t, s in pattern.findall(source)
    ]
    if not found:
        raise SystemExit("No words found in Pronunciation.swift. Has the format changed?")
    return found


def sounds() -> dict:
    source = (SERVICES / "SoundCoach.swift").read_text(encoding="utf-8")
    pattern = re.compile(r'"(\w+)": Tip\(sound: "(.*?)", how: "(.*?)", example: "(.*?)"\)')
    found = {
        phoneme: {"sound": decode(s), "how": decode(h), "example": decode(e)}
        for phoneme, s, h, e in pattern.findall(source)
    }
    if not found:
        raise SystemExit("No sound tips found in SoundCoach.swift. Has the format changed?")
    return found


# What each grammar lesson is called and what it is filed under on screen. Matches CoachingPlan.category.
LESSON_TITLES = {
    "fewer-less": "Fewer or less",
    "agreement": "Subject and verb agreement",
    "articles": "Articles: a, an, the",
    "tense": "Past and present tense",
    "prepositions": "Prepositions",
}


def strings(block: str) -> list[str]:
    return [decode(m) for m in re.findall(r'"(.*?)"', block, flags=re.S)]


def lessons() -> dict:
    source = (SERVICES / "Lesson.swift").read_text(encoding="utf-8")
    pattern = re.compile(
        r'"([a-z-]+)": Lesson\(\s*rule: "(.*?)",\s*why: "(.*?)",\s*trick: "(.*?)",\s*examples: \[(.*?)\],\s*practice: \[(.*?)\]\)',
        re.S,
    )
    found = {}
    for key, rule, why, trick, examples, practice in pattern.findall(source):
        pairs = re.findall(r'\.init\(wrong: "(.*?)", right: "(.*?)"\)', examples)
        found[key] = {
            "title": LESSON_TITLES.get(key, key),
            "rule": decode(rule),
            "why": decode(why),
            "trick": decode(trick),
            "examples": [{"wrong": decode(a), "right": decode(b)} for a, b in pairs],
            "practice": strings(practice),
        }
    if not found:
        raise SystemExit("No lessons found in Lesson.swift. Has the format changed?")
    return found


def vocab() -> list[dict]:
    source = (SERVICES / "Vocabulary.swift").read_text(encoding="utf-8")
    pattern = re.compile(
        r'VocabEntry\(word: "(.*?)", forms: \[(.*?)\],\s*why: "(.*?)",\s*swaps: \[(.*?)\],\s*accepts: \[(.*?)\],\s*tip: "(.*?)",\s*clozes: \[(.*?)\], cuttable: (true|false)\)',
        re.S,
    )
    found = []
    for word, forms, why, swaps, accepts, tip, clozes, cuttable in pattern.findall(source):
        parts = re.findall(r'\.init\(word: "(.*?)", meaning: "(.*?)", example: "(.*?)"\)', swaps)
        found.append(
            {
                "word": decode(word),
                "forms": strings(forms),
                "why": decode(why),
                "swaps": [{"word": decode(a), "meaning": decode(b), "example": decode(c)} for a, b, c in parts],
                "accepts": strings(accepts),
                "tip": decode(tip),
                "clozes": strings(clozes),
                "cuttable": cuttable == "true",
            }
        )
    if not found:
        raise SystemExit("No vocabulary entries found in Vocabulary.swift. Has the format changed?")
    return found


def main() -> None:
    OUT.mkdir(exist_ok=True)
    files = {"words.json": words(), "sounds.json": sounds(), "lessons.json": lessons(), "vocab.json": vocab()}
    for name, data in files.items():
        (OUT / name).write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print("Wrote " + ", ".join(f"{len(data)} {name.removesuffix('.json')}" for name, data in files.items()) + f" to {OUT}")


if __name__ == "__main__":
    main()

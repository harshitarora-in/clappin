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


def main() -> None:
    OUT.mkdir(exist_ok=True)
    w, s = words(), sounds()
    (OUT / "words.json").write_text(json.dumps(w, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    (OUT / "sounds.json").write_text(json.dumps(s, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"Wrote {len(w)} words and {len(s)} sound tips to {OUT}")


if __name__ == "__main__":
    main()

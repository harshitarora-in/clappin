// Tests for "say it another way": the easier words offered for each hard word. The web reads them from
// shared/words.json. The Mac app has a generated copy in Swift, and these tests fail if the two drift apart.

import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import path from 'node:path';

const root = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const words = JSON.parse(readFileSync(path.join(root, 'shared', 'words.json'), 'utf8'));
const swift = readFileSync(path.join(root, 'Sources', 'Clappin', 'Services', 'PronunciationAlternatives.swift'), 'utf8');

test('every hard word offers at least two other ways to say it', () => {
  for (const entry of words) {
    assert.ok(Array.isArray(entry.alternatives) && entry.alternatives.length >= 2, `${entry.word} has too few alternatives`);
  }
});

test('each alternative is a real swap: it has a note, and its sentence uses it but not the hard word', () => {
  for (const entry of words) {
    for (const alt of entry.alternatives) {
      assert.ok(alt.word && alt.meaning && alt.example, `${entry.word}: an alternative is missing a part`);
      assert.notEqual(alt.word.toLowerCase(), entry.word.toLowerCase());
      assert.ok(alt.example.toLowerCase().includes(alt.word.toLowerCase()), `${entry.word}: "${alt.example}" does not use "${alt.word}"`);
      assert.ok(!alt.example.toLowerCase().includes(entry.word.toLowerCase()), `${entry.word}: the example still uses the hard word`);
    }
  }
});

test('the Mac app\u2019s copy has every alternative, exactly as in the JSON', () => {
  for (const entry of words) {
    assert.ok(swift.includes(`${JSON.stringify(entry.word)}: [`), `${entry.word} is missing from the Swift table`);
    for (const alt of entry.alternatives) {
      const line = `.init(word: ${JSON.stringify(alt.word)}, meaning: ${JSON.stringify(alt.meaning)}, example: ${JSON.stringify(alt.example)})`;
      assert.ok(swift.includes(line), `${entry.word}: "${alt.word}" differs between words.json and the Swift file. Run scripts/sync_alternatives.py`);
    }
  }
});

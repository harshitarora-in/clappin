// "Hear it": the browser reads the word or sentence aloud in the accent the speaker chose.

export const ACCENTS = [
  { id: 'indian', label: 'Indian', lang: 'en-IN' },
  { id: 'american', label: 'American', lang: 'en-US' },
  { id: 'british', label: 'British', lang: 'en-GB' },
];

export const canSpeak = 'speechSynthesis' in window;

/** The best voice for a language: an exact match first, then any English one. */
function pickVoice(lang) {
  const voices = speechSynthesis.getVoices();
  return voices.find((v) => v.lang.replace('_', '-') === lang) || voices.find((v) => v.lang.toLowerCase().startsWith('en')) || null;
}

export function speak(text, { accent = 'indian', slow = false } = {}) {
  if (!canSpeak) return;
  const lang = (ACCENTS.find((a) => a.id === accent) || ACCENTS[0]).lang;
  speechSynthesis.cancel();
  const utterance = new SpeechSynthesisUtterance(text);
  utterance.lang = lang;
  utterance.voice = pickVoice(lang);
  utterance.rate = slow ? 0.7 : 0.95;
  speechSynthesis.speak(utterance);
}

export function stopSpeaking() {
  if (canSpeak) speechSynthesis.cancel();
}

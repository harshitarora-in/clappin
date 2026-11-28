// Small things kept in this browser only (localStorage): the chosen accent and the last few sessions.
// Nothing here is sent anywhere.

const PREFS = 'clappin.web.prefs.v1';
const HISTORY = 'clappin.web.history.v1';

function read(key, fallback) {
  try {
    return JSON.parse(localStorage.getItem(key)) ?? fallback;
  } catch {
    return fallback;
  }
}

function write(key, value) {
  try {
    localStorage.setItem(key, JSON.stringify(value));
  } catch {
    /* private mode or full storage: the app still works, it just forgets */
  }
}

export const prefs = {
  get: () => ({ accent: 'indian', ...read(PREFS, {}) }),
  set: (change) => write(PREFS, { ...prefs.get(), ...change }),
};

export const history = {
  all: () => read(HISTORY, []),
  add(entry) {
    write(HISTORY, [{ at: new Date().toISOString(), ...entry }, ...history.all()].slice(0, 20));
  },
  clear: () => write(HISTORY, []),
};

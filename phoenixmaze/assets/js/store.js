// localStorage can throw (private mode, blocked storage) — never let that break the game
export const store = {
  get(key) {
    try { return localStorage.getItem(key) } catch (_) { return null }
  },
  set(key, value) {
    try {
      if (value === null || value === undefined || value === "") localStorage.removeItem(key)
      else localStorage.setItem(key, value)
    } catch (_) {}
  }
}

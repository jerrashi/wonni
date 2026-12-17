Fake-Firebase fixtures go here when a flow test needs to run against seeded
data without hitting the real `wonni-app` project.

Not built yet. Pattern to follow (used once before in a session scratchpad,
not currently in the repo): a Vite alias that swaps `src/firebase.js` for a
test double backed by a static Firestore JSON snapshot, so `onSnapshot`
listeners resolve from that snapshot instead of a live connection. Rebuild
it the next time a flow test actually needs seeded data — don't speculatively
recreate it now.

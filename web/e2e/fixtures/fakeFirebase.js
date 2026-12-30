// Stands in for every firebase/* module (see vite.e2e.config.js). Docs come from
// window.__docs ({"products/p1": {...}}) set by the test; every write and callable
// call is appended to window.__log so a test can assert what was (not) saved.
const listeners = new Set();
const docs = () => (window.__docs ??= {});
const log = (entry) => (window.__log ??= []).push(entry);
const snapOf = (path) => {
  const data = docs()[path];
  return { id: path.split("/").pop(), exists: () => !!data, data: () => (data ? structuredClone(data) : undefined) };
};
const read = (target) => {
  if (target.path) return snapOf(target.path);
  const list = Object.keys(docs()).filter((p) => p.startsWith(`${target.collection}/`)).map(snapOf);
  return { docs: list, empty: !list.length, size: list.length, forEach: (f) => list.forEach(f) };
};
const write = (path, fields) => {
  docs()[path] = { ...docs()[path], ...fields };
  listeners.forEach((l) => l());
};

// app / auth
export const initializeApp = () => ({});
const user = { uid: "u1", email: "test@example.com", getIdToken: async () => "token", providerData: [] };
export const getAuth = () => ({ currentUser: user });
export class GoogleAuthProvider {}
export class OAuthProvider {}
export const onIdTokenChanged = (_auth, cb) => { cb(user); return () => {}; };
const noop = async () => {};
export {
  noop as connectAuthEmulator, noop as connectFirestoreEmulator, noop as connectFunctionsEmulator,
  noop as connectStorageEmulator, noop as fetchSignInMethodsForEmail, noop as linkWithCredential, noop as linkWithPopup, noop as signOut, noop as signInWithPopup,
  noop as signInWithEmailAndPassword, noop as createUserWithEmailAndPassword, noop as sendPasswordResetEmail,
};

// firestore
export const getFirestore = () => ({});
export const collection = (_db, ...parts) => ({ collection: parts.join("/") });
export const doc = (_db, ...parts) => ({ path: parts.join("/"), id: parts.at(-1) });
export const query = (target) => target;
export const where = () => null;
export const orderBy = () => null;
export const limit = () => null;
export const getDoc = async (ref) => read(ref);
export const getDocs = async (target) => read(target);
export const onSnapshot = (target, cb) => {
  const fire = () => cb(read(target));
  listeners.add(fire);
  queueMicrotask(fire);
  return () => listeners.delete(fire);
};
export const updateDoc = async (ref, fields) => { log({ type: "updateDoc", path: ref.path, fields }); write(ref.path, fields); };
export const setDoc = updateDoc;
export const addDoc = async () => ({ id: "new" });
export const serverTimestamp = () => null;
export const deleteField = () => null;
export const arrayUnion = (...v) => v;
export const arrayRemove = () => [];
export class Timestamp { static now() { return new Timestamp(); } toMillis() { return 0; } }

// functions
export const getFunctions = () => ({});
export const httpsCallable = (_fns, name) => async (data) => {
  log({ type: "call", name, data: structuredClone(data) });
  if (name === "publishStorageObject") {
    await new Promise((r) => setTimeout(r, window.__uploadDelay ?? 0));
    return { data: { url: `https://photos.test/${data.path}` } };
  }
  if (name === "productUpdate") {
    write(`products/${data.productId}`, data.fields);
    return { data: { productId: data.productId, platforms: {}, warnings: [] } };
  }
  return { data: {} };
};

// storage
export const getStorage = () => ({});
export const ref = (_storage, path) => ({ path });
export const uploadBytes = noop;
export const getDownloadURL = async (r) => `https://photos.test/${r.path}`;

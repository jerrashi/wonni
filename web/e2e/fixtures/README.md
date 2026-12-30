`fakeFirebase.js` replaces every `firebase/*` import (alias in `vite.e2e.config.js`, the
config Playwright's dev server uses), so no test touches the real `wonni-app` project.

Seed docs with `page.addInitScript` → `window.__docs = { "products/p1": {...} }`. Writes and
callable calls land in `window.__log`. See `staged-edits.spec.js`.

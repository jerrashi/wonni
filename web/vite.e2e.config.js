import { fileURLToPath } from "node:url";
import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";

// Playwright's dev server: the real app over e2e/fixtures/fakeFirebase.js, so no test
// can read or write the live wonni-app project.
export default defineConfig({
  plugins: [react()],
  base: "/",
  cacheDir: "node_modules/.vite-e2e",
  resolve: {
    alias: [{ find: /^firebase\/.*/, replacement: fileURLToPath(new URL("./e2e/fixtures/fakeFirebase.js", import.meta.url)) }],
  },
});

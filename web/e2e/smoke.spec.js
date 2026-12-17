import { test, expect } from "@playwright/test";

// Proves the Playwright harness itself works (dev server boots, page
// responds) without needing seeded Firestore data or auth. Flow tests that
// need real app state should use the fake-Firebase fixture described in
// e2e/fixtures/README.md once it exists.
test("app shell loads", async ({ page }) => {
  await page.goto("/");
  await expect(page).toHaveTitle(/.+/);
});

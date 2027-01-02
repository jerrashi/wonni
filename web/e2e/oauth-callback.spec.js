// The AliExpress / TikTok sign-in callback pages (public/oauth/*), served from
// disk with the Firebase CDN modules faked. They used to hand the code to
// window.opener and wait forever when that window wasn't a listening dashboard.
import { test, expect } from "@playwright/test";
import { readFileSync } from "node:fs";

const ORIGIN = "https://wonni-app.web.app";

async function setup(context, platform, { user, fail } = {}) {
  const calls = [];
  const html = readFileSync(new URL(`../../public/oauth/${platform}/index.html`, import.meta.url), "utf8");
  await context.exposeFunction("recordCall", (name, data) => { calls.push({ name, data }); });
  await context.route("**/*", (route) => {
    const url = route.request().url();
    const js = (body) => route.fulfill({ contentType: "text/javascript", headers: { "access-control-allow-origin": "*" }, body });
    if (url.endsWith("firebase-app.js")) return js("export const initializeApp = () => ({});");
    if (url.endsWith("firebase-auth.js")) return js(`export const onAuthStateChanged = () => () => {};
      export const getAuth = () => ({ currentUser: ${user ? '{ uid: "u" }' : "null"}, authStateReady: async () => {} });`);
    if (url.endsWith("firebase-functions.js")) return js(`export const getFunctions = () => ({});
      export const httpsCallable = (_, name) => async (data) => { await window.recordCall(name, data);
        ${fail ? `throw new Error("${fail}");` : 'return { data: { username: "shop" } };'} };`);
    if (url.includes("/web/oauth/")) return route.fulfill({ contentType: "text/html", body: html });
    return route.fulfill({ contentType: "text/html", body: "<p>opener</p>" });
  });
  return calls;
}

async function openFrom(context, openerUrl, platform) {
  const opener = await context.newPage();
  await opener.goto(openerUrl);
  await opener.evaluate(() => {
    window.got = [];
    window.addEventListener("message", (e) => window.got.push(e.data));
  });
  const [popup] = await Promise.all([
    context.waitForEvent("page"),
    opener.evaluate((u) => { window.open(u, "p", "width=600,height=700"); }, `${ORIGIN}/web/oauth/${platform}?code=c1&state=s1`),
  ]);
  return { opener, popup };
}

for (const [platform, fn] of [["aliexpress", "aliexpressExchangeToken"], ["tiktok", "tiktokExchangeToken"]]) {
  test(`${platform}: signed in, connects even when the opener never answers`, async ({ context }) => {
    const calls = await setup(context, platform, { user: true });
    const { popup } = await openFrom(context, "https://login.example.com/", platform);
    await expect(popup.locator("#status-text")).toContainText("Connected!");
    expect(calls).toEqual([{ name: fn, data: { code: "c1", state: "s1", redirectUri: `${ORIGIN}/web/oauth/${platform}` } }]);
  });

  test(`${platform}: the code is used once, not also by the dashboard`, async ({ context }) => {
    const calls = await setup(context, platform, { user: true });
    const { opener, popup } = await openFrom(context, `${ORIGIN}/web/settings`, platform);
    await expect(popup.locator("#status-text")).toContainText("Connected!");
    expect(await opener.evaluate(() => window.got)).toEqual([]);
    expect(calls).toHaveLength(1);
  });

  test(`${platform}: a refused exchange shows the reason`, async ({ context }) => {
    await setup(context, platform, { user: true, fail: "Invalid OAuth state." });
    const { popup } = await openFrom(context, `${ORIGIN}/web/settings`, platform);
    await expect(popup.locator("#status-text")).toHaveText("Connection Failed");
    await expect(popup.locator("#sub-text")).toHaveText("Invalid OAuth state.");
  });

  test(`${platform}: not signed in here, a localhost dashboard still gets the code`, async ({ context }) => {
    const calls = await setup(context, platform);
    const { opener } = await openFrom(context, "http://localhost:5173/web/settings", platform);
    await expect.poll(() => opener.evaluate(() => window.got)).toEqual([
      { type: `${platform.toUpperCase()}_AUTH_CALLBACK`, code: "c1", state: "s1" }]);
    expect(calls).toEqual([]);
  });
}

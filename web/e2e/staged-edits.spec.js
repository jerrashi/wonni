import { test, expect } from "@playwright/test";

// User rule (2026-12-30): nothing on the product page saves before Save.
const PNG = Buffer.from("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==", "base64");
const photo = { name: "new.png", mimeType: "image/png", buffer: PNG };
const variant = (id, member) => ({ id, sku: id, active: true, quantity: 1, price: null, optionValues: { Member: member } });
const product = {
  userId: "u1", title: "Tee", description: "A tee", listingPrice: 20, condition: "good", quantity: 3,
  hasVariants: true, quantityVariesByVariant: false,
  options: [{ id: "o1", name: "Member", values: ["Hanni", "Hyein"] }],
  variants: [variant("v1", "Hanni"), variant("v2", "Hyein")],
  images: ["https://photos.test/a.jpg"],
};

const writes = (page) => page.evaluate(() => (window.__log ?? [])
  .filter((e) => e.type === "updateDoc" || e.name === "productUpdate"));
const saveButton = (page) => page.getByRole("button", { name: "Save", exact: true });
const discardButton = (page) => page.getByRole("button", { name: "Discard", exact: true });
const addPhoto = (page) => page.locator('label:has(input[type="file"]):has-text("photo") input, label[title*="photo" i] input[type="file"]').first().setInputFiles(photo);

async function open(page, { uploadDelay = 0 } = {}) {
  await page.route("https://photos.test/**", (r) => r.fulfill({ contentType: "image/png", body: PNG }));
  await page.addInitScript(([doc, delay]) => {
    window.__docs = { "products/p1": doc };
    window.__uploadDelay = delay;
  }, [product, uploadDelay]);
  await page.goto("/sell/products/p1");
  await expect(page.getByLabel("Hanni", { exact: false }).or(page.getByLabel("Member name")).first()).toBeVisible();
}

test("variation edits wait for Save and go out in one call", async ({ page }) => {
  await open(page);
  await page.getByRole("switch", { name: "Prices" }).click();
  const price = page.getByLabel("Hanni price");
  await price.fill("25");
  await price.blur();
  const name = page.getByLabel("Member name").first();
  await name.fill("Hanni 2");
  await name.blur();
  await expect(page.getByLabel("Hanni 2 price")).toHaveValue("25");
  expect(await writes(page)).toEqual([]);

  await saveButton(page).click();
  await expect(discardButton(page)).toBeHidden();
  const saved = await writes(page);
  expect(saved).toHaveLength(1);
  expect(saved[0].data.fields.priceVariesByVariant).toBe(true);
  expect(saved[0].data.fields.variationPrices).toEqual({ "Hanni 2": 25 });
  expect(saved[0].data.fields.options[0].values).toEqual(["Hanni 2", "Hyein"]);
});

test("Discard puts variations and quantity back and saves nothing", async ({ page }) => {
  await open(page);
  const quantity = page.getByLabel("Quantity", { exact: true });
  await quantity.fill("9");
  await quantity.blur();
  await page.getByRole("switch", { name: "Prices" }).click();
  await expect(page.getByLabel("Hanni price")).toBeVisible();
  await discardButton(page).click();
  await expect(quantity).toHaveValue("3");
  await expect(page.getByLabel("Hanni price")).toBeHidden();
  expect(await writes(page)).toEqual([]);
});

test("an added photo is staged; Save while it uploads includes it", async ({ page }) => {
  await open(page, { uploadDelay: 800 });
  await page.getByRole("switch", { name: "Prices" }).click(); // Save is showing
  await addPhoto(page);
  expect(await writes(page)).toEqual([]);
  await saveButton(page).click();
  await expect(discardButton(page)).toBeHidden();
  const saved = await writes(page);
  expect(saved).toHaveLength(1);
  expect(saved[0].data.fields.images).toHaveLength(2);
});

test("an uploaded photo is dropped by Discard", async ({ page }) => {
  await open(page);
  await addPhoto(page);
  await expect(discardButton(page)).toBeVisible();
  expect(await writes(page)).toEqual([]);
  await discardButton(page).click();
  await expect(discardButton(page)).toBeHidden();
  expect(await writes(page)).toEqual([]);
});

test("leaving while a photo uploads asks first, and Discard saves nothing", async ({ page }) => {
  await open(page, { uploadDelay: 1000 });
  await addPhoto(page);
  await page.getByRole("link", { name: /sales/i }).first().click();
  await expect(page.getByText("Save changes?")).toBeVisible();
  await page.locator(".modal-footer").getByRole("button", { name: "Discard" }).click();
  await expect(page).toHaveURL(/\/sell\/sales/);
  await page.waitForTimeout(1500);
  expect(await writes(page)).toEqual([]);
});

test("auto-lower waits for Save, refuses an unfinished schedule, and Discard drops it", async ({ page }) => {
  await open(page);
  const toggle = page.getByRole("switch", { name: "Auto-lower price" });
  await toggle.click();
  await page.getByLabel("Lower by").fill("2");
  await saveButton(page).click();
  await expect(page.getByText("Not saved")).toBeVisible();
  expect(await writes(page)).toEqual([]);

  await page.getByLabel("Minimum price").fill("12.5");
  await expect(page.getByText(/Next drop .* to \$18\. Reaches \$12\.50 on/)).toBeVisible();
  await saveButton(page).click();
  await expect(discardButton(page)).toBeHidden();
  const saved = await writes(page);
  expect(saved).toHaveLength(1);
  expect(saved[0].data.fields).toEqual({ autoLower: { amount: 2, everyDays: 3, minPrice: 12.5 } });

  await toggle.click();
  await expect(page.getByLabel("Lower by")).toBeHidden();
  await discardButton(page).click();
  await expect(page.getByLabel("Lower by")).toHaveValue("2");
  expect(await writes(page)).toHaveLength(1);
});

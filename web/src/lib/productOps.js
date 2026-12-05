// The product operations (functions/contracts/product_ops.js). The web collects
// input its own way, then calls these — the same calls iOS makes — and shows the
// shared result envelope { productId, platforms, warnings } the same way iOS does
// (`ProductOps.swift`, same wording; change both together).

import { platformShortName } from "./platforms.js";

/** Save edits and push them to every live marketplace. Returns the envelope. */
export async function updateProduct(callFunction, productId, fields) {
  const { data } = await callFunction("productUpdate", { timeout: 300000 })({ productId, fields });
  return data;
}

/** Delete everywhere (server-side cascade). Returns { ok, error? }. */
export async function deleteProduct(callFunction, product) {
  const { data } = await callFunction("deleteProductEverywhere", { timeout: 120000 })({ productId: product.id });
  if (data.deleted) return { ok: true };
  const names = data.failed.map((f) => platformShortName(f.platform)).join(", ");
  return {
    ok: false,
    error: `Couldn't remove "${product?.title ?? product.id}" from ${names}. ${data.failed[0]?.error ?? ""}`.trim(),
  };
}

/**
 * One line for the save status: { text, tone: "plain" | "danger", detail }.
 * detail = the full reasons, for a tooltip.
 */
export function summarizeOutcome(result) {
  const platforms = Object.entries(result?.platforms ?? {});
  const warnings = result?.warnings ?? [];
  const pick = (state) => platforms.filter(([, o]) => o.state === state).map(([p]) => p);
  const names = (ids) => ids.map(platformShortName).join(", ");
  const failed = pick("failed");
  const skipped = pick("skipped");
  const updated = pick("updated");
  const manual = pick("needsClient");
  const detail = platforms
    .filter(([, o]) => o.message)
    .map(([p, o]) => `${platformShortName(p)}: ${o.message}`)
    .concat(warnings)
    .join("\n");

  if (warnings.length) return { text: `Saved · ${warnings[0]}`, tone: "danger", detail };
  if (failed.length || skipped.length) {
    return { text: `Saved · ${names([...failed, ...skipped])} not updated`, tone: "danger", detail };
  }
  const parts = ["Saved"];
  if (updated.length) parts.push(`${names(updated)} updated`);
  if (manual.length) parts.push(`update ${names(manual)} yourself`);
  return { text: parts.join(" · "), tone: "plain", detail };
}

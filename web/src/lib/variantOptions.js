// Option/variant structure helpers shared by the product page and the New Draft
// dialog (moved out of pages/ProductDetail.jsx 2026-12-06). Pure: no Firestore.

export const MAX_VARIATION_DIMENSIONS = 2; // matches Etsy's cap; eBay supports more

// Cartesian product of every option's values, as an array of { optionName: value } combos.
// Options with no values yet are ignored rather than collapsing the whole
// result to zero combos — otherwise the instant you click "+ Add option"
// (which appends an option with values: []), every existing variant would
// look orphaned until you finish typing that option's values.
export function cartesianOptionValues(options) {
  const withValues = options.filter((opt) => opt.values.length > 0);
  if (!withValues.length) return [{}];
  return withValues.reduce(
    (combos, opt) => combos.flatMap((combo) => opt.values.map((value) => ({ ...combo, [opt.name]: value }))),
    [{}]
  );
}

export function generateVariantId() {
  return `v${Date.now()}${Math.random().toString(36).slice(2, 8)}`;
}

export function blankVariant(productId, skuIndex, optionValues) {
  return {
    id: generateVariantId(),
    optionValues,
    sku: `${productId}-${skuIndex}`,
    price: null,
    quantity: 1,
    sourcePrice: null,
    sourceVariantId: null,
    active: true,
    needsReview: false,
  };
}

// Relabels existing variants' optionValues to reflect a pure rename (option
// dimension name and/or individual value text edited in place, via the
// "edit" pencil in ManageVariationsModal) — a typo fix shouldn't touch
// price/SKU data the way deleting-and-re-adding a value would.
export function applyOptionRename(existingVariants, renameInfo) {
  if (!renameInfo?.optionName) return existingVariants;
  const { optionName, newOptionName, valueRenames } = renameInfo;
  if (optionName === newOptionName && !valueRenames.length) return existingVariants;
  const renameMap = new Map(valueRenames);
  return existingVariants.map((v) => {
    if (!(optionName in v.optionValues)) return v;
    const oldValue = v.optionValues[optionName];
    const { [optionName]: _dropped, ...rest } = v.optionValues;
    return { ...v, optionValues: { ...rest, [newOptionName]: renameMap.get(oldValue) ?? oldValue } };
  });
}

// Hard-deletes every variant row for one or more removed values of
// `optionName`. Explicit deletions are irreversible by design — there's no
// "unmatched, needs review" quarantine here, because there's nothing to
// guess at: the user picked exactly which value(s) to remove.
export function removeOptionValues(existingVariants, optionName, removedValues) {
  if (!removedValues.length) return existingVariants;
  const removedSet = new Set(removedValues);
  return existingVariants.filter((v) => !removedSet.has(v.optionValues[optionName]));
}

// Hard-deletes every variant row that carries `optionName` at all — used
// when the whole option dimension is deleted via the trash icon.
export function removeOptionEntirely(existingVariants, optionName) {
  return existingVariants.filter((v) => !(optionName in v.optionValues));
}

// Adds new blank rows for one or more brand-new values of an *already
// existing* option dimension — one new row per combination of the other
// dimensions' current values. Existing rows are untouched, so a pure
// addition can never orphan anything.
export function addOptionValues(existingVariants, otherOptions, optionName, addedValues, productId) {
  const otherCombos = cartesianOptionValues(otherOptions);
  let nextSkuIndex = existingVariants.length + 1;
  const added = [];
  for (const addedValue of addedValues) {
    for (const combo of otherCombos) {
      added.push(blankVariant(productId, nextSkuIndex++, { ...combo, [optionName]: addedValue }));
    }
  }
  return [...existingVariants, ...added];
}

// Adds a brand-new option dimension (the product had none yet, or had one
// and is gaining a second). Existing active rows don't gain a blank sibling
// for every new value — they *become* the first value (keeping their
// id/price/SKU), and only the remaining values generate fresh blank rows.
// e.g. "V Jersey" becomes "V Jersey, M-L", and "V Jersey, XL-XXL" is added
// alongside it, rather than both starting blank and orphaning the old row.
export function addNewOptionDimension(existingVariants, optionName, values, productId) {
  const [firstValue, ...restValues] = values;
  let nextSkuIndex = existingVariants.length + 1;
  const activeExisting = existingVariants.filter((v) => v.active);

  // No prior per-variant rows to carry data over from (e.g. going straight
  // from a single-SKU listing to having variations) — every value is blank.
  if (!activeExisting.length) {
    const blanks = values.map((val) => blankVariant(productId, nextSkuIndex++, { [optionName]: val }));
    return [...existingVariants, ...blanks];
  }

  const result = [];
  for (const v of existingVariants) {
    if (!v.active) { result.push(v); continue; }
    result.push({ ...v, optionValues: { ...v.optionValues, [optionName]: firstValue } });
    for (const val of restValues) {
      result.push(blankVariant(productId, nextSkuIndex++, { ...v.optionValues, [optionName]: val }));
    }
  }
  return result;
}

// The variant rows after one edit in ManageVariationsModal (`changeInfo` is what the
// modal passes to onChange). `confirmRemove(rows)` is asked before rows are deleted;
// false ⇒ returns null and nothing changes.
export function variantsAfterOptionsChange(variants, nextOptions, changeInfo, productId, confirmRemove = () => true) {
  let next = variants;
  if (changeInfo?.isNewOption) {
    return addNewOptionDimension(next, changeInfo.newOptionName, changeInfo.addedValues, productId);
  }
  if (changeInfo?.removeOption) {
    if (!confirmRemove(next.filter((v) => changeInfo.removeOption in v.optionValues))) return null;
    return removeOptionEntirely(next, changeInfo.removeOption);
  }
  if (changeInfo?.optionName) {
    // Relabel first so removed/added values are keyed by the current name and text.
    next = applyOptionRename(next, changeInfo);
    if (changeInfo.removedValues?.length) {
      const removedSet = new Set(changeInfo.removedValues);
      if (!confirmRemove(next.filter((v) => removedSet.has(v.optionValues[changeInfo.newOptionName])))) return null;
      next = removeOptionValues(next, changeInfo.newOptionName, changeInfo.removedValues);
    }
    if (changeInfo.addedValues?.length) {
      const otherOptions = nextOptions.filter((o) => o.name !== changeInfo.newOptionName);
      next = addOptionValues(next, otherOptions, changeInfo.newOptionName, changeInfo.addedValues, productId);
    }
  }
  return next;
}

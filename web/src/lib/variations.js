// Manage variations (mock: Wonni Mocks › Variation photos v12.5). Pure, over the raw
// `products/{id}` doc, so fields this file doesn't know (variant eBay/Etsy/TikTok
// pointers, photo width/height…) survive every write. Every edit returns the fields to
// write. Same model as iOS (wonni/Data/VariationsEditor.swift) and the backend
// (functions/variation_model.js, variation_photos.js):
//   priceVariesByVariant / priceVariesBySubVariation, variationPrices {value: price}
//     price of a variant = own (sub-variations vary) → its variation's → listing price
//   quantityVariesByVariant / quantityVariesBySubVariation
//     sub-variations off = one stock number per variation, carried by every size under it
//   photosVaryByVariation / photosVaryBySubVariation; photo tags = imageAssets[].variantTags
//   mercariPhotoOrder ["sub", "var", <listing photo url>…] + mercariPhotosExcluded [url]
// Grid = every variation has the same sub-variations (posts with both dimensions);
// menu = they differ (Hoodie S/M/L + Keychain), posted flattened on eBay/Etsy/TikTok.

export const FLAGS = {
  price: "priceVariesByVariant",
  subPrice: "priceVariesBySubVariation",
  quantity: "quantityVariesByVariant",
  subQuantity: "quantityVariesBySubVariation",
  photos: "photosVaryByVariation",
  subPhotos: "photosVaryBySubVariation",
};
export const MERCARI_ORDER_FIELD = "mercariPhotoOrder";
export const MERCARI_EXCLUDED_FIELD = "mercariPhotosExcluded";
export const MERCARI_MAX_PHOTOS = 12;

const positive = (x) => {
  const n = Number(x);
  return x != null && x !== "" && Number.isFinite(n) && n > 0 ? n : null;
};
const intOf = (x) => {
  const n = Number(x);
  return Number.isFinite(n) ? Math.trunc(n) : null;
};

const variantsOf = (p) => (Array.isArray(p?.variants) ? p.variants.filter(Boolean) : []);
const assetsOf = (p) => (Array.isArray(p?.imageAssets) ? p.imageAssets.filter((a) => a && typeof a === "object") : []);
const optionsOf = (p) => (Array.isArray(p?.options) ? p.options.filter((o) => o && o.name) : []);
const valuesOf = (v) => v?.optionValues ?? {};

function optionNames(p) {
  const names = optionsOf(p).map((o) => o.name);
  if (names.length) return names;
  const seen = [];
  for (const v of variantsOf(p)) for (const k of Object.keys(valuesOf(v))) if (!seen.includes(k)) seen.push(k);
  return seen.sort();
}

/** {optionName: value} of a photo's tags. */
export function photoTags(asset) {
  const out = {};
  for (const t of Array.isArray(asset?.variantTags) ? asset.variantTags : []) {
    if (t?.optionName && t.value != null) out[t.optionName] = String(t.value);
  }
  return out;
}
const photoId = (asset) => asset?.id || asset?.url || "";
const sameTags = (a, b) => {
  const ka = Object.keys(a), kb = Object.keys(b);
  return ka.length === kb.length && ka.every((k) => a[k] === b[k]);
};
function withTags(asset, tags, order) {
  const keys = [...order.filter((k) => tags[k] != null), ...Object.keys(tags).filter((k) => !order.includes(k)).sort()];
  return { ...asset, variantTags: keys.map((k) => ({ optionName: k, value: tags[k] })) };
}

export function variationsModel(product) {
  const p = product || {};
  const [primary, secondary] = optionNames(p);
  const active = variantsOf(p).filter((v) => v.active !== false);
  const assets = assetsOf(p);
  const photos = assets.map((a) => ({ id: photoId(a), url: a.url, tags: photoTags(a) }));
  const flag = (key) => (typeof p[key] === "boolean" ? p[key] : undefined);

  const variationPrices = {};
  for (const [k, raw] of Object.entries(p.variationPrices || {})) {
    const n = positive(raw);
    if (n) variationPrices[k] = n;
  }

  const listingPhotos = photos.filter((x) => Object.keys(x.tags).length === 0);
  const variationPhotos = (value) => (primary ? photos.filter((x) => sameTags(x.tags, { [primary]: value })) : []);
  const subPhotos = (values) => (secondary
    ? photos.filter((x) => x.tags[secondary] != null && Object.entries(x.tags).every(([k, val]) => values[k] === val))
    : []);

  const hasSubVariations = !!secondary && active.some((v) => valuesOf(v)[secondary] != null);
  const priceVaries = flag(FLAGS.price) ?? (Object.keys(variationPrices).length > 0 || active.some((v) => positive(v.price) != null));
  const subPriceVaries = flag(FLAGS.subPrice) ?? true;
  const quantityVaries = flag(FLAGS.quantity) ?? false;
  const subQuantityVaries = flag(FLAGS.subQuantity) ?? true;
  const photosVary = flag(FLAGS.photos) ?? photos.some((x) => Object.keys(x.tags).length > 0);
  const subPhotosVary = flag(FLAGS.subPhotos) ?? photos.some((x) => secondary && x.tags[secondary] != null);
  const pooled = quantityVaries && !subQuantityVaries;
  const listingPrice = positive(p.listingPrice);

  function shape() {
    if (!primary || !active.length) return "none";
    if (!hasSubVariations) return "single";
    const subs = new Map();
    for (const v of active) {
      const first = valuesOf(v)[primary] ?? "";
      if (!subs.has(first)) subs.set(first, new Set());
      const second = valuesOf(v)[secondary];
      if (second != null) subs.get(first).add(second);
    }
    const keys = [...subs.values()].map((s) => [...s].sort().join("\u0000"));
    return keys.every((k) => k === keys[0]) ? "grid" : "menu";
  }

  function rows() {
    if (!primary) return [];
    const values = [...(optionsOf(p)[0]?.values || [])];
    for (const v of active) {
      const val = valuesOf(v)[primary];
      if (val != null && !values.includes(val)) values.push(val);
    }
    const subOrder = optionsOf(p)[1]?.values || [];
    const rank = (n) => { const i = subOrder.indexOf(n); return i === -1 ? Infinity : i; };
    return values.map((value) => {
      const mine = active.filter((v) => valuesOf(v)[primary] === value);
      if (!mine.length) return null;
      const withSub = secondary ? mine.filter((v) => valuesOf(v)[secondary] != null) : [];
      if (!withSub.length) {
        const only = mine[0];
        return {
          value, variantId: only.id ?? null, price: variationPrices[value] ?? positive(only.price),
          quantity: intOf(only.quantity) ?? 0, photos: variationPhotos(value), subs: [],
        };
      }
      const subs = withSub.filter((v) => v.id).map((v) => ({
        variantId: v.id, name: valuesOf(v)[secondary], values: valuesOf(v),
        ownPrice: positive(v.price), quantity: intOf(v.quantity) ?? 0, photos: subPhotos(valuesOf(v)),
      })).sort((a, b) => rank(a.name) - rank(b.name));
      const quantity = pooled ? (subs[0]?.quantity ?? 0) : subs.reduce((n, s) => n + s.quantity, 0);
      return { value, variantId: null, price: variationPrices[value] ?? null, quantity, photos: variationPhotos(value), subs };
    }).filter(Boolean);
  }

  /** What a variant sells at: own (sub-variations vary) → its variation's → listing. */
  function priceOf(v) {
    if (!priceVaries) return listingPrice;
    const ofVariation = primary ? variationPrices[valuesOf(v)[primary]] ?? null : null;
    if (!subPriceVaries) return ofVariation ?? listingPrice;
    return positive(v?.price) ?? ofVariation ?? listingPrice;
  }

  const mapVariants = (fn) => variantsOf(p).map((v) => fn(v) ?? v);
  const retagged = (change) => assets.map((a) => {
    const tags = photoTags(a);
    if (!Object.keys(tags).length) return a;
    const next = change(tags);
    return next ? withTags(a, next, [primary, secondary].filter(Boolean)) : a;
  });

  // ── edits ──
  function setting(flagKey, on) {
    const patch = { [flagKey]: on };
    if (flagKey === FLAGS.subQuantity && !on && primary) {
      const totals = {};
      for (const v of active) {
        const val = valuesOf(v)[primary];
        if (val != null) totals[val] = (totals[val] || 0) + Math.max(0, intOf(v.quantity) || 0);
      }
      patch.variants = mapVariants((v) => {
        const val = valuesOf(v)[primary];
        return v.active !== false && val != null && totals[val] != null ? { ...v, quantity: totals[val] } : null;
      });
    }
    return patch;
  }

  function settingVariationPrice(value, price) {
    const map = { ...(p.variationPrices || {}) };
    if (positive(price)) map[value] = positive(price); else delete map[value];
    const patch = { variationPrices: map };
    const lone = rows().find((r) => r.value === value)?.variantId;
    if (lone) patch.variants = mapVariants((v) => (v.id === lone && v.price != null ? { ...v, price: null } : null));
    return patch;
  }

  function settingSubPrice(variantId, price) {
    const v = variantsOf(p).find((x) => x.id === variantId);
    if (!v) return {};
    const ofVariation = primary ? variationPrices[valuesOf(v)[primary]] : undefined;
    const follows = !positive(price) || ofVariation === positive(price);
    return { variants: mapVariants((x) => (x.id === variantId ? { ...x, price: follows ? null : positive(price) } : null)) };
  }

  const settingVariationQuantity = (value, qty) => (primary
    ? { variants: mapVariants((v) => (valuesOf(v)[primary] === value ? { ...v, quantity: Math.max(0, intOf(qty) || 0) } : null)) }
    : {});
  const settingSubQuantity = (variantId, qty) =>
    ({ variants: mapVariants((v) => (v.id === variantId ? { ...v, quantity: Math.max(0, intOf(qty) || 0) } : null)) });
  const settingSharedQuantity = (qty) => ({ quantity: Math.max(0, intOf(qty) || 0) });

  /** {patch} or {error}. */
  function renamingVariation(old, raw) {
    const name = String(raw ?? "").trim();
    if (!primary) return { error: "notFound" };
    if (!name) return { error: "emptyName" };
    if (name === old) return { patch: {} };
    if (rows().some((r) => r.value === name)) return { error: "nameTaken", name };
    const options = optionsOf(p).map((o, i) => (i === 0 ? { ...o, values: (o.values || []).map((x) => (x === old ? name : x)) } : o));
    const patch = {
      variants: mapVariants((v) => (valuesOf(v)[primary] === old ? { ...v, optionValues: { ...valuesOf(v), [primary]: name } } : null)),
      options,
      imageAssets: retagged((tags) => (tags[primary] === old ? { ...tags, [primary]: name } : null)),
    };
    if (variationPrices[old] != null) {
      const map = { ...(p.variationPrices || {}) };
      delete map[old];
      map[name] = variationPrices[old];
      patch.variationPrices = map;
    }
    return { patch };
  }

  function renamingSub(variantId, raw) {
    const name = String(raw ?? "").trim();
    if (!primary || !secondary) return { error: "notFound" };
    if (!name) return { error: "emptyName" };
    const v = variantsOf(p).find((x) => x.id === variantId);
    const old = valuesOf(v)[secondary];
    const parent = valuesOf(v)[primary];
    if (old == null || parent == null) return { error: "notFound" };
    if (old === name) return { patch: {} };
    if (active.some((x) => x.id !== variantId && valuesOf(x)[primary] === parent && valuesOf(x)[secondary] === name)) {
      return { error: "nameTaken", name };
    }
    const variants = mapVariants((x) => (x.id === variantId ? { ...x, optionValues: { ...valuesOf(x), [secondary]: name } } : null));
    const options = optionsOf(p).map((o, i) => {
      if (i !== 1) return o;
      let list = [...(o.values || [])];
      if (!list.includes(name)) { const at = list.indexOf(old); at === -1 ? list.push(name) : list.splice(at + 1, 0, name); }
      if (!variants.some((x) => valuesOf(x)[secondary] === old)) list = list.filter((x) => x !== old);
      return { ...o, values: list };
    });
    return {
      patch: {
        variants, options,
        imageAssets: retagged((tags) => (sameTags(tags, { [primary]: parent, [secondary]: old }) ? { [primary]: parent, [secondary]: name } : null)),
      },
    };
  }

  // `typeName` (e.g. "Size") starts the sub-variation option when the product has none
  // yet: the first sub-variation added anywhere creates it. Ignored once it exists.
  function addingSub(value, raw, productId, newId = () => `v${Date.now()}${Math.random().toString(36).slice(2, 8)}`, typeName = null) {
    const name = String(raw ?? "").trim();
    if (!primary) return { error: "notFound" };
    const newType = secondary ? null : String(typeName ?? "").trim();
    if (!secondary && !newType) return { error: "noSubOption" };
    if (newType && newType.toLowerCase() === primary.toLowerCase()) return { error: "nameTaken", name: newType };
    const secondary_ = secondary || newType;
    if (!name) return { error: "emptyName" };
    const row = rows().find((r) => r.value === value);
    if (!row) return { error: "notFound" };
    if (row.subs.some((s) => s.name === name)) return { error: "nameTaken", name };
    let variants;
    if (row.variantId) {
      variants = mapVariants((v) => (v.id === row.variantId ? { ...v, optionValues: { ...valuesOf(v), [secondary_]: name } } : null));
    } else {
      const all = variantsOf(p);
      variants = [...all, {
        id: newId(), active: true, optionValues: { [primary]: value, [secondary_]: name },
        price: null, quantity: pooled ? row.quantity : 1, sku: `${productId}-${all.length}`,
        crossPostStatus: {}, crossPostListingIds: {},
      }];
    }
    const options = newType
      ? [optionsOf(p)[0] ?? { name: primary, values: rows().map((r) => r.value) }, { id: newId(), name: newType, values: [name] }]
      : optionsOf(p).map((o, i) => (i === 1 && !(o.values || []).includes(name) ? { ...o, values: [...(o.values || []), name] } : o));
    return { patch: { variants, options, hasVariants: true } };
  }

  function deletingSub(variantId) {
    if (!primary || !secondary) return { error: "notFound" };
    const row = rows().find((r) => r.subs.some((s) => s.variantId === variantId));
    if (!row) return { error: "notFound" };
    const sub = row.subs.find((s) => s.variantId === variantId);
    const last = row.subs.length === 1;
    const variants = last
      ? mapVariants((v) => {
        if (v.id !== variantId) return null;
        const { [secondary]: _gone, ...rest } = valuesOf(v);
        return { ...v, optionValues: rest };
      })
      : variantsOf(p).filter((v) => v.id !== variantId);
    const options = optionsOf(p).map((o, i) => (i === 1 && !variants.some((v) => valuesOf(v)[secondary] === sub.name)
      ? { ...o, values: (o.values || []).filter((x) => x !== sub.name) } : o));
    return {
      patch: {
        variants, options,
        imageAssets: retagged((tags) => (sameTags(tags, { [primary]: row.value, [secondary]: sub.name }) ? { [primary]: row.value } : null)),
      },
    };
  }

  function deletingVariation(value) {
    if (!primary) return { error: "notFound" };
    const all = rows();
    if (!all.some((r) => r.value === value)) return { error: "notFound" };
    if (all.length < 2) return { error: "lastVariation" };
    const variants = variantsOf(p).filter((v) => valuesOf(v)[primary] !== value);
    const used = new Set(secondary ? variants.map((v) => valuesOf(v)[secondary]).filter((x) => x != null) : []);
    const options = optionsOf(p).map((o, i) => (i === 0 ? { ...o, values: (o.values || []).filter((x) => x !== value) }
      : i === 1 ? { ...o, values: (o.values || []).filter((x) => used.has(x)) } : o));
    const map = { ...(p.variationPrices || {}) };
    delete map[value];
    return {
      patch: { variants, options, variationPrices: map, imageAssets: retagged((tags) => (tags[primary] === value ? {} : null)) },
    };
  }

  function deletingPhotos(ids) {
    const drop = new Set(photos.filter((x) => ids.has(x.id)).map((x) => x.url));
    if (!drop.size) return { patch: {}, urls: [] };
    const patch = { imageAssets: assets.filter((a) => !drop.has(a.url)) };
    for (const key of ["images", "listingImages"]) if (Array.isArray(p[key])) patch[key] = p[key].filter((u) => !drop.has(u));
    if (Array.isArray(p[MERCARI_ORDER_FIELD])) patch[MERCARI_ORDER_FIELD] = p[MERCARI_ORDER_FIELD].filter((u) => !drop.has(u));
    return { patch, urls: [...drop] };
  }

  /** New photos (already uploaded) joined to the listing, tagged for a variation / size. */
  function addingPhotos(urls, tags) {
    const order = [primary, secondary].filter(Boolean);
    const added = urls.map((url) => withTags({ id: url, url, sourceUrl: url, width: null, height: null, kind: "catalog" }, tags, order));
    const images = [...(Array.isArray(p.images) ? p.images : []), ...urls];
    const listing = [...(Array.isArray(p.listingImages) ? p.listingImages : Array.isArray(p.images) ? p.images : []), ...urls];
    return { images, listingImages: listing, imageAssets: [...assets, ...added] };
  }

  // ── Mercari photo order ──
  const mercariListingPhotos = photosVary ? listingPhotos : photos;
  const mercariExcluded = new Set(Array.isArray(p[MERCARI_EXCLUDED_FIELD]) ? p[MERCARI_EXCLUDED_FIELD] : []);

  function mercariOrder() {
    const listing = mercariListingPhotos.map((x) => x.url);
    const stored = Array.isArray(p[MERCARI_ORDER_FIELD]) ? p[MERCARI_ORDER_FIELD] : [];
    const tokens = [];
    for (const t of stored) {
      if (tokens.includes(t)) continue;
      if (t === "sub" || t === "var" || listing.includes(t)) tokens.push(t);
    }
    for (const block of ["var", "sub"]) if (!tokens.includes(block)) tokens.unshift(block);
    for (const url of listing) if (!tokens.includes(url)) tokens.push(url);
    return tokens;
  }

  const settingMercariOrder = (tokens) => ({ [MERCARI_ORDER_FIELD]: tokens });
  function togglingMercariExcluded(url) {
    const set = new Set(mercariExcluded);
    if (set.has(url)) set.delete(url); else set.add(url);
    return { [MERCARI_EXCLUDED_FIELD]: mercariListingPhotos.map((x) => x.url).filter((u) => set.has(u)) };
  }

  function mercariPhotos(values) {
    const seen = new Set();
    const out = [];
    for (const t of mercariOrder()) {
      let list = [];
      if (t === "sub") list = photosVary && subPhotosVary ? subPhotos(values) : [];
      else if (t === "var") {
        const value = primary ? values[primary] : null;
        list = photosVary && value != null
          ? photos.filter((x) => x.tags[primary] === value && (subPhotosVary ? !(secondary && x.tags[secondary] != null) : true))
          : [];
      } else if (!mercariExcluded.has(t)) list = mercariListingPhotos.filter((x) => x.url === t);
      for (const x of list) if (!seen.has(x.url)) { seen.add(x.url); out.push(x); }
    }
    return out.slice(0, MERCARI_MAX_PHOTOS);
  }

  return {
    primary, secondary, photos, listingPhotos, variationPrices, listingPrice,
    priceVaries, subPriceVaries, quantityVaries, subQuantityVaries, photosVary, subPhotosVary, pooled,
    sharedQuantity: intOf(p.quantity) ?? 1, hasSubVariations,
    shape: shape(), rows, priceOf, variationPhotos, subPhotos,
    tagsFor: (value, sub) => (sub != null && secondary ? { [primary]: value, [secondary]: sub } : { [primary]: value }),
    setting, settingVariationPrice, settingSubPrice, settingVariationQuantity, settingSubQuantity, settingSharedQuantity,
    renamingVariation, renamingSub, addingSub, deletingSub, deletingVariation, deletingPhotos, addingPhotos,
    mercariListingPhotos, mercariExcluded, mercariOrder, settingMercariOrder, togglingMercariExcluded, mercariPhotos,
  };
}

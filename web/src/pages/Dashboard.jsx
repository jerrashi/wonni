import { useState, useEffect, useRef, useMemo } from "react";
import { collection, doc, query, where, onSnapshot, updateDoc, setDoc, serverTimestamp } from "firebase/firestore";
import { useNavigate } from "react-router-dom";
import { db, callFunction } from "../firebase";
import { auth } from "../firebase";
import Layout from "../components/Layout";
import CreateDraftModal from "../components/CreateDraftModal";
import PostModal from "../components/PostModal";
import BulkPostModal from "../components/BulkPostModal";
import BulkTagModal from "../components/BulkTagModal";
import BulkEditModal from "../components/BulkEditModal";
import WeverseShopImportModal from "../components/WeverseShopImportModal";
import TextToListingsModal from "../components/TextToListingsModal";
import OverflowMenu from "../components/OverflowMenu";
import { getPlatformListingUrl } from "../lib/platformLinks";
import { productCost, suggestedListingPrice } from "../lib/pricing";
import { confirmDeleteProduct, isLiveOnMercari } from "../lib/deleteProduct";
import { deleteProduct } from "../lib/productOps";
import { madeOn, isWaitingForAI, visibleProducts } from "../lib/draftOrigin";
import { orderProducts, moveId } from "../lib/productOrder";
import { splitSoldOut } from "../lib/soldOut";
import SoldOutSection from "../components/SoldOutSection";
import { platformName, platformShortName } from "../lib/platforms";
import { nextDropText } from "../lib/autoLower";
import Modal from "../components/ui/Modal";

// Phone / PC tag, shown only while phone drafts are mixed in (see lib/draftOrigin.js).
function OriginTag({ product }) {
  const phone = madeOn(product) === "phone";
  return <span className={`origin-tag ${phone ? "phone" : "pc"}`}>{phone ? "📱 Phone" : "🖥 PC"}</span>;
}

// When a product was added, in ms. `importedAt` is a Timestamp on most docs, an ISO
// string on a few July imports, and missing on older phone drafts and listings, which
// fall back to createdAt, then updatedAt (last edit, the closest thing they have).
function addedAtMillis(p) {
  for (const v of [p.importedAt, p.createdAt, p.updatedAt]) {
    if (v == null) continue;
    const ms = typeof v.toMillis === "function" ? v.toMillis() : new Date(v).getTime();
    if (Number.isFinite(ms)) return ms;
  }
  return 0;
}

const VIEW_KEY = "wonni.productsView"; // "tiles" (default, square cards) | "rows"
function readView() {
  try { return localStorage.getItem(VIEW_KEY) === "rows" ? "rows" : "tiles"; } catch { return "tiles"; }
}

// ── List Modal ────────────────────────────────────────────────────────────────

function ListModal({ product, onClose, onListed }) {
  const [title, setTitle] = useState(product.title.slice(0, 255));
  // Prefill from the canonical list price only — never from cost fields.
  const [price, setPrice] = useState(
    Number(product.listingPrice) > 0 ? Number(product.listingPrice).toFixed(2) : ""
  );
  const [categories, setCategories] = useState([]);
  const [loadingCats, setLoadingCats] = useState(true);
  const [catSearch, setCatSearch] = useState("");
  const [selectedCat, setSelectedCat] = useState(null);
  const [listing, setListing] = useState(false);
  const [error, setError] = useState("");
  const listRef = useRef(null);
  const priceInputRef = useRef(null);
  const priceValid = parseFloat(price) > 0;

  useEffect(() => {
    callFunction("getTiktokCategories")({})
      .then((r) => setCategories(r.data.categories ?? []))
      .catch(() => setError("Could not load TikTok categories. Is TikTok Shop connected?"))
      .finally(() => setLoadingCats(false));
  }, []);

  const filtered = catSearch
    ? categories.filter((c) => c.name.toLowerCase().includes(catSearch.toLowerCase()))
    : categories;

  async function handleSubmit() {
    if (!selectedCat) { setError("Select a category to continue."); return; }
    if (!(parseFloat(price) > 0)) {
      setError("Required field: Price is empty");
      priceInputRef.current?.focus();
      return;
    }
    setListing(true);
    setError("");
    try {
      // `listingPrice` is the one cross-platform price — persist it, then the
      // backend reads it (no per-call price argument any more).
      await updateDoc(doc(db, "products", product.id), {
        listingPrice: parseFloat(price),
        updatedAt: serverTimestamp(),
      });
      await callFunction("tiktokCreateListing")({
        productId: product.id,
        title: title.slice(0, 255),
        categoryId: selectedCat.id,
      });
      onListed?.();
      onClose();
    } catch (e) {
      setError(e.message ?? "Listing failed.");
    } finally {
      setListing(false);
    }
  }

  return (
    <Modal bare onClose={onClose}>
        <div className="modal-header">
          <h2>List on TikTok Shop</h2>
          <button className="btn btn-ghost" style={{ padding: "4px 8px" }} onClick={onClose}>✕</button>
        </div>

        <div className="modal-body">
          <div className="modal-field">
            <label>Title</label>
            <input className="input" value={title} onChange={(e) => setTitle(e.target.value)} maxLength={255} />
            <span className="text-caption2">{title.length}/255</span>
          </div>

          <div className="modal-field">
            <label>Listing price (USD) <span className="text-danger">*</span></label>
            {!priceValid && suggestedListingPrice(product) != null && (
              <div style={{ marginBottom: 4, fontSize: 11, color: "var(--accent)", display: "flex", gap: 6, alignItems: "center" }}>
                <span title="2× source price ÷ 0.9">✨ suggested: ${suggestedListingPrice(product)}</span>
                <button className="btn btn-ghost" style={{ fontSize: 11, padding: "1px 6px" }} onClick={() => setPrice(String(suggestedListingPrice(product)))}>Use</button>
              </div>
            )}
            <input
              ref={priceInputRef}
              className="input"
              type="number"
              step="0.01"
              min="0"
              required
              value={price}
              onChange={(e) => setPrice(e.target.value)}
              style={!priceValid && error ? { borderColor: "var(--danger)" } : undefined}
            />
            {productCost(product) != null && (
              <span className="text-caption2">
                Cost: ${productCost(product).toFixed(2)} · Margin: ${(parseFloat(price || 0) * 0.925 - productCost(product)).toFixed(2)}
              </span>
            )}
          </div>

          <div className="modal-field">
            <label>Category</label>
            <input
              className="input"
              placeholder={loadingCats ? "Loading categories…" : "Search categories…"}
              value={catSearch}
              disabled={loadingCats}
              onChange={(e) => { setCatSearch(e.target.value); setSelectedCat(null); }}
            />
            {!loadingCats && catSearch && (
              <div className="category-dropdown" ref={listRef}>
                {filtered.length === 0 ? (
                  <div className="category-item text-muted">No matches</div>
                ) : (
                  filtered.slice(0, 60).map((c) => (
                    <div
                      key={c.id}
                      className={`category-item ${selectedCat?.id === c.id ? "selected" : ""}`}
                      onClick={() => { setSelectedCat(c); setCatSearch(c.name); }}
                    >
                      {c.name}
                    </div>
                  ))
                )}
              </div>
            )}
            {selectedCat && (
              <span className="text-caption2 text-success">
                ✓ {selectedCat.name} (ID: {selectedCat.id})
              </span>
            )}
          </div>

          {error && <div className="text-footnote text-danger">{error}</div>}
        </div>

        <div className="modal-footer">
          {!priceValid && (
            <span style={{ fontSize: 12, color: "var(--danger)", marginRight: "auto" }}>Required field: Price is empty</span>
          )}
          <button className="btn btn-ghost" onClick={onClose}>Cancel</button>
          <button
            className="btn btn-primary"
            style={priceValid ? undefined : { opacity: 0.5 }}
            onClick={handleSubmit}
            disabled={listing || !selectedCat}
          >
            {listing ? "Listing…" : "List Product"}
          </button>
        </div>
      </Modal>
  );
}

// ── "+ Text" dialog ───────────────────────────────────────────────────────────

// Paste links or describe items (was an always-open card on Products; 2026-12-06 the
// user asked for just "+ Photo" / "+ Text" buttons). Closes itself once everything
// imported; stays open to show failures.
function TextImportModal({ onClose, onImported }) {
  const [text, setText] = useState("");
  const [loading, setLoading] = useState(false);
  const [status, setStatus] = useState("");
  const [error, setError] = useState("");
  const [shopModalUrl, setShopModalUrl] = useState(null);
  const [textModal, setTextModal] = useState(null);

  // One box for everything (2026-10-15): Weverse / AliExpress product links keep
  // their importers (variants, duplicate checks); a Weverse shop or artist
  // section link opens its preview; anything else — plain text, Amazon / eBay /
  // other links, or a mix — goes to textToListings (TextToListingsModal).
  const lines = text.split(/\n+/).map((s) => s.trim()).filter(Boolean);
  const urls = text.match(/https?:\/\/[^\s<>"'`\])}]+/gi) || [];
  const isUrlLine = (line) => /^https?:\/\/\S+$/i.test(line);
  const isWeverseSale = (u) => u.includes("shop.weverse.io") && /\/sales\/\d+/.test(u);
  const isAliexpress = (u) => /aliexpress\.(com|us|ru)\//i.test(u) && (/\/item\/\d+/.test(u) || /[?&]id=\d+/.test(u));
  const isShopSectionUrl = lines.length === 1 && isUrlLine(lines[0]) && lines[0].includes("shop.weverse.io") && !/\/sales\/\d+/.test(lines[0]);
  const onlyImporterLinks = lines.length > 0 && lines.every((l) => isUrlLine(l) && (isWeverseSale(l) || isAliexpress(l)));

  const hint = isShopSectionUrl
    ? "That's a shop/artist section — preview its items before importing"
    : onlyImporterLinks
      ? `${lines.length} ${lines.length === 1 ? "product link" : "product links"} · imports with variants`
      : lines.length
        ? `${lines.length} line${lines.length === 1 ? "" : "s"}${urls.length ? ` · ${urls.length} link${urls.length === 1 ? "" : "s"}` : ""}`
        : "Links or a description. One item per line.";

  async function handleImport() {
    if (!lines.length) return;
    if (isShopSectionUrl) { setShopModalUrl(lines[0]); return; }
    if (!onlyImporterLinks) { setTextModal(text); return; }

    setLoading(true);
    setError("");
    setStatus("Importing…");
    try {
      if (lines.length === 1) {
        const url = lines[0];
        const fn = url.includes("shop.weverse.io") ? "weverseImportProduct" : "aliexpressImportProduct";
        const result = await callFunction(fn)({ productUrl: url });
        onImported?.(result.data.productId);
        onClose();
      } else if (lines.every(isWeverseSale)) {
        // 10 per call: the server refuses more than 25 (2026-11-28).
        const res = { importedCount: 0, existingCount: 0, errors: [], productIds: [] };
        for (let i = 0; i < lines.length; i += 10) {
          const batch = lines.slice(i, i + 10);
          setStatus(`Importing ${Math.min(lines.length, i + batch.length)} of ${lines.length}…`);
          try {
            const d = (await callFunction("weverseBulkImportProducts")({ items: batch.map((url) => ({ productUrl: url })) }))?.data ?? {};
            res.importedCount += d.importedCount ?? 0;
            res.existingCount += d.existingCount ?? 0;
            res.errors.push(...(d.errors ?? []));
            res.productIds.push(...(d.productIds ?? []));
          } catch (e) {
            res.errors.push(...batch.map((url) => ({ title: url, error: e.message ?? "Import failed" })));
          }
        }
        setText("");
        const errors = res.errors;
        setStatus(`Bulk import complete! ${res.importedCount} imported, ${res.existingCount} already existing.`);
        if (errors.length) {
          const preview = errors.slice(0, 3).map((e) => `${e.title ?? "Item"}: ${e.error}`).join("; ");
          setError(`${errors.length} item${errors.length === 1 ? "" : "s"} failed — ${preview}${errors.length > 3 ? "…" : ""}`);
        }
        onImported?.(res?.productIds?.[0]);
        if (!errors.length) onClose();
      } else {
        // Several AliExpress links (or a mix): one importer call each, in order.
        let imported = 0;
        const failures = [];
        for (const url of lines) {
          try {
            const fn = url.includes("shop.weverse.io") ? "weverseImportProduct" : "aliexpressImportProduct";
            await callFunction(fn)({ productUrl: url });
            imported++;
          } catch (e) {
            failures.push(`${url}: ${e.message ?? "failed"}`);
          }
        }
        setText("");
        setStatus(`${imported} imported.`);
        onImported?.();
        if (failures.length) setError(failures.slice(0, 3).join("; "));
        else onClose();
      }
    } catch (e) {
      setError(e.message ?? "Import failed");
      setStatus("");
    } finally {
      setLoading(false);
    }
  }

  // The follow-up dialogs replace this one rather than stacking on it.
  if (shopModalUrl) {
    return (
      <WeverseShopImportModal
        shopUrl={shopModalUrl}
        onClose={onClose}
        onImported={(productIds) => productIds.forEach((id) => onImported?.(id))}
      />
    );
  }
  if (textModal != null) {
    return (
      <TextToListingsModal
        text={textModal}
        onClose={onClose}
        onCreated={(ids) => ids.forEach((id) => onImported?.(id))}
      />
    );
  }

  return (
    <Modal
      title="Add from text"
      onClose={loading ? undefined : onClose}
      width={560}
      footer={
        <>
          <button className="btn btn-ghost" onClick={onClose} disabled={loading}>Cancel</button>
          <button className="btn btn-primary" onClick={handleImport} disabled={loading || !text.trim()}>
            {loading ? "Importing…" : isShopSectionUrl ? "Preview Items" : "Import"}
          </button>
        </>
      }
    >
      <textarea
        className="input"
        autoFocus
        rows={6}
        style={{ width: "100%" }}
        placeholder={"iphone 18 pro case https://www.amazon.com/dp/B0CHX1W1XY\namazing spider man issues 211-215, bagged and boarded\nhttps://shop.weverse.io/en/shop/USD/artists/.../sales/..."}
        value={text}
        onChange={(e) => setText(e.target.value)}
        onKeyDown={(e) => { if (e.key === "Enter" && (e.metaKey || e.ctrlKey)) handleImport(); }}
      />
      <div className="text-footnote text-muted" style={{ marginTop: 6 }}>{hint}</div>
      {status && <div className="text-footnote text-success" style={{ marginTop: 8 }}>{status}</div>}
      {error && <div className="text-footnote text-danger" style={{ marginTop: 8 }}>{error}</div>}
    </Modal>
  );
}


// ── Posted Platforms Display ──────────────────────────────────────────────────

function PostedPlatforms({ product }) {
  const platforms = [];

  if (product.crossPostStatus?.wonni === "active") {
    platforms.push({ id: "wonni", status: "active" });
  }
  if (product.crossPostStatus?.tiktok === "active") {
    platforms.push({ id: "tiktok", status: "active" });
  }
  if (product.crossPostStatus?.ebay === "active" || product.crossPostStatus?.ebay === "posted") {
    platforms.push({ id: "ebay", status: "active" });
  }
  if (product.crossPostStatus?.etsy === "active" || product.crossPostStatus?.etsy === "posted") {
    platforms.push({ id: "etsy", status: "active" });
  }

  // Mercari: variant-aware logic
  const variants = Array.isArray(product.variants) ? product.variants : [];
  const inStockVariants = product.hasVariants
    ? variants.filter((v) => v.active && (v.quantity ?? 0) > 0)
    : [];

  if (product.hasVariants && inStockVariants.length > 0) {
    const postedCount = inStockVariants.filter((v) => v.mercariUrl).length;
    if (postedCount === inStockVariants.length) {
      platforms.push({ id: "mercari", status: "active" });
    } else if (postedCount > 0) {
      platforms.push({ id: "mercari", status: "incomplete" });
    }
  } else if (product.crossPostStatus?.mercari === "active") {
    platforms.push({ id: "mercari", status: "active" });
  }

  if (platforms.length === 0) return null;

  // Capsule per platform with a status dot (green live, orange incomplete);
  // clicking opens the live listing.
  return (
    <div className="platform-badges">
      {platforms.map((p) => {
        const listingUrl = getPlatformListingUrl(p.id, product);
        const incomplete = p.status === "incomplete";
        return (
          <button
            type="button"
            key={p.id}
            className="platform-badge"
            title={platformName(p.id) + (incomplete ? " (incomplete)" : "") + (listingUrl ? " · open live listing" : "")}
            disabled={!listingUrl}
            onClick={(e) => {
              e.stopPropagation();
              if (!listingUrl) return;
              if (listingUrl.startsWith("http")) window.open(listingUrl, "_blank", "noopener,noreferrer");
              else window.location.href = listingUrl;
            }}
          >
            <span className="platform-dot" style={{ background: incomplete ? "var(--warning)" : "var(--success)" }} />
            {platformShortName(p.id)}
          </button>
        );
      })}
    </div>
  );
}

// ── Product card ──────────────────────────────────────────────────────────────

// Horizontal draft tile — the same layout as an iOS Drafts row: title, price on the
// line under it, then the photo strip. Used only when the user picks "Rows".
function ProductRow({ product, selected = false, onSelect = null, selectMode = false, showOrigin = false }) {
  const navigate = useNavigate();
  const waiting = isWaitingForAI(product);
  const open = () => (selectMode ? onSelect(!selected) : navigate(`/sell/products/${product.id}`));
  return (
    <button className={`draft-tile ${selected ? "selected" : ""}`} onClick={open} aria-pressed={selectMode ? selected : undefined}>
      <div className="draft-tile-top">
        {selectMode && <span className={`select-circle inline ${selected ? "on" : ""}`} aria-hidden="true" />}
        <span className="draft-tile-title">{waiting ? "Untitled" : product.title}</span>
        {waiting && <span className="origin-tag wait">Waiting for AI</span>}
        {showOrigin && <OriginTag product={product} />}
      </div>
      <div className="draft-tile-price">
        {typeof product.listingPrice === "number" && !waiting ? `$${product.listingPrice.toFixed(2)}${nextDropText(product)}` : "No price"}
      </div>
      <div className="draft-tile-strip">
        {(product.images ?? []).slice(0, 8).map((url) => <img key={url} src={url} alt="" loading="lazy" />)}
        {!(product.images ?? []).length && <div className="draft-tile-empty">No photos</div>}
      </div>
    </button>
  );
}

function ProductCard({ product, selected = false, onSelect = null, selectMode = false, showOrigin = false }) {
  const navigate = useNavigate();
  const [showPostModal, setShowPostModal] = useState(false);
  const [deleting, setDeleting] = useState(false);
  const [markingOutOfStock, setMarkingOutOfStock] = useState(false);

  const primaryImage = product.images?.[0] ?? "";
  const isSourceSoldOut = product.hasVariants
    && Array.isArray(product.variants)
    && product.variants.length > 0
    && product.variants.every((v) => v.active === false);

  const isLive =
    product.crossPostStatus?.wonni === "active" ||
    product.crossPostStatus?.tiktok === "active" ||
    product.crossPostStatus?.ebay === "active" ||
    product.crossPostStatus?.ebay === "posted" ||
    product.crossPostStatus?.etsy === "active" ||
    product.crossPostStatus?.etsy === "posted" ||
    product.crossPostStatus?.mercari === "active";

  // Same cascade as ProductDetail and bulk delete: live eBay/Etsy/TikTok listings come
  // off first, and the product stays if one fails. (This menu used to delete only the
  // Wonni doc, which left the eBay listing for sale with nothing pointing at it.)
  async function handleDelete() {
    if (!confirmDeleteProduct(product)) return;
    setDeleting(true);
    try {
      const result = await deleteProduct(callFunction, product);
      if (!result.ok) {
        setDeleting(false);
        window.alert(result.error);
      }
    } catch (e) {
      setDeleting(false);
      window.alert(e.message ?? "Delete failed.");
    }
  }

  // Same callable ProductDetail's "Mark as out of stock" menu item uses.
  async function handleMarkOutOfStock() {
    if (!window.confirm("Mark this listing as out of stock? Quantity will be set to 0 everywhere it's posted, but listings stay live.")) return;
    setMarkingOutOfStock(true);
    try {
      await callFunction("markSoldOutAndCascade")({ productId: product.id });
    } catch (e) {
      window.alert(e.message ?? "Failed to mark out of stock.");
    } finally {
      setMarkingOutOfStock(false);
    }
  }

  return (
    <>
      <div className={`product-card ${selected ? "product-card-selected" : ""}`} style={{ position: "relative" }}>
        {/* Upper-right actions submenu */}
        <div className="product-card-menu" onClick={(e) => e.stopPropagation()}>
          <OverflowMenu
            items={[
              ...(product?.saleStatus !== "sold" ? [{
                label: markingOutOfStock ? "⏳ Marking…" : "📭 Mark as out of stock",
                onClick: handleMarkOutOfStock,
                disabled: markingOutOfStock,
              }] : []),
              {
                label: deleting ? "Deleting…" : "Delete Product",
                danger: true,
                disabled: deleting,
                onClick: handleDelete,
              },
            ]}
          />
        </div>

        {/* Image with badges */}
        <button
          className="product-card-image"
          style={{ position: "relative" }}
          onClick={() => (selectMode ? onSelect(!selected) : navigate(`/sell/products/${product.id}`))}
        >
          {primaryImage ? (
            <img src={primaryImage} alt={product.title} />
          ) : (
            <div className="product-card-placeholder">No image</div>
          )}

          {/* Status badge - upper left: Sold Out wins over Draft; live shows nothing
              (the platform badges below already say where it is). */}
          {isSourceSoldOut ? (
            <span className="product-card-badge text-danger">Sold Out</span>
          ) : isWaitingForAI(product) ? (
            <span className="product-card-badge text-warning">Waiting for AI</span>
          ) : !isLive ? (
            <span className="product-card-badge text-warning">Draft</span>
          ) : null}
          {showOrigin && <span className="product-card-origin"><OriginTag product={product} /></span>}

          {/* Select circle - only in select mode (iOS checkmark.circle) */}
          {selectMode && (
            <span className={`select-circle ${selected ? "on" : ""}`} aria-hidden="true">
              {selected && (
                <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="3.5"><path d="M5 12l5 5 9-10" /></svg>
              )}
            </span>
          )}
        </button>

        <div className="product-card-body">
          <button
            className="product-card-title-button"
            aria-pressed={selectMode ? selected : undefined}
            onClick={() => (selectMode ? onSelect(!selected) : navigate(`/sell/products/${product.id}`))}
          >
            <div className="product-card-title">{isWaitingForAI(product) ? "Untitled" : product.title}</div>
          </button>

          <div className="product-card-price-row">
            <span className="product-card-price">
              {typeof product.listingPrice === "number" ? `$${product.listingPrice.toFixed(2)}${nextDropText(product)}` : "No price"}
            </span>
            {(product.quantity ?? 1) > 1 && <span className="product-card-qty">Qty {product.quantity}</span>}
          </div>

          <div className="product-card-footer">
            <PostedPlatforms product={product} />
            <button className="btn btn-ghost btn-sm" onClick={() => setShowPostModal(true)}>
              Post
            </button>
          </div>
        </div>
      </div>

      {showPostModal && (
        <PostModal
          product={product}
          onClose={() => setShowPostModal(false)}
        />
      )}
    </>
  );
}

// ── Dashboard page ────────────────────────────────────────────────────────────

export default function Dashboard() {
  const [products, setProducts] = useState([]);
  const [error, setError] = useState("");
  const [loading, setLoading] = useState(true);
  const [showCreateModal, setShowCreateModal] = useState(false);
  const [showTextModal, setShowTextModal] = useState(false);
  const [phoneOnly, setPhoneOnly] = useState(false); // the Phone button
  const [showPhoneDrafts, setShowPhoneDrafts] = useState(false); // account setting
  const [view, setView] = useState(readView);
  const [sortMode, setSortMode] = useState("newest"); // account setting, see lib/productOrder.js
  const [customOrder, setCustomOrder] = useState([]);
  const [dragId, setDragId] = useState(null);
  const [dropId, setDropId] = useState(null);
  const [filter, setFilter] = useState("all"); // "all", "draft", "live"
  const [selectedTag, setSelectedTag] = useState(null); // null (All) or specific tag string
  const [selectedIds, setSelectedIds] = useState(new Set());
  const [showBulkPostModal, setShowBulkPostModal] = useState(false);
  const [showBulkTagModal, setShowBulkTagModal] = useState(false);
  const [showBulkEditModal, setShowBulkEditModal] = useState(false);
  const [selectMode, setSelectMode] = useState(false);
  const [bulkDeleting, setBulkDeleting] = useState(false);
  const [bulkMarkingOOS, setBulkMarkingOOS] = useState(false);

  useEffect(() => {
    const uid = auth.currentUser?.uid;
    if (!uid) {
      setLoading(false);
      return;
    }
    setLoading(true);
    setError("");
    // No orderBy: Firestore drops every doc that lacks the field (341 of 438 had no
    // importedAt on 2026-11-25, phone drafts included), and sorts string dates ahead of
    // timestamps. Sort here instead, newest added first.
    const q = query(collection(db, "products"), where("userId", "==", uid));
    return onSnapshot(
      q,
      (snap) => {
        const rows = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
        rows.sort((a, b) => addedAtMillis(b) - addedAtMillis(a));
        setProducts(rows);
        setLoading(false);
      },
      (err) => {
        setError(
          err?.code === "failed-precondition"
            ? "Firestore needs the products index before this dashboard can load. Deploy firestore.indexes.json, then refresh."
            : err?.message ?? "Could not load products."
        );
        setLoading(false);
      }
    );
  }, []);

  // Settings › Drafts › "Show phone drafts" (account-wide, same doc as the other selling settings).
  useEffect(() => {
    const uid = auth.currentUser?.uid;
    if (!uid) return;
    return onSnapshot(
      doc(db, "users", uid, "sellingSettings", "default"),
      (snap) => {
        const data = snap.data() ?? {};
        setShowPhoneDrafts(data.showPhoneDraftsOnWeb === true);
        setSortMode(data.productSortMode === "custom" ? "custom" : "newest");
        setCustomOrder(Array.isArray(data.productOrder) ? data.productOrder : []);
      },
      () => setShowPhoneDrafts(false),
    );
  }, []);

  function saveOrder(patch) {
    const uid = auth.currentUser?.uid;
    if (!uid) return;
    setDoc(doc(db, "users", uid, "sellingSettings", "default"), patch, { merge: true })
      .catch((e) => setError(`Couldn't save the order: ${e.message ?? e}`));
  }

  function chooseSort(next) {
    if (next === "custom" && !customOrder.length) return; // nothing dragged yet
    setSortMode(next);
    saveOrder({ productSortMode: next });
  }

  // Drop `fromId` onto `toId`: the whole list (not just what a filter shows) is reordered
  // and saved, so the order is the same with every filter.
  function dropOnto(fromId, toId) {
    if (!fromId || fromId === toId) return;
    const next = moveId(orderedProducts.map((p) => p.id), fromId, toId);
    setCustomOrder(next);
    setSortMode("custom");
    saveOrder({ productSortMode: "custom", productOrder: next });
  }

  function chooseView(next) {
    setView(next);
    try { localStorage.setItem(VIEW_KEY, next); } catch { /* per-browser convenience only */ }
  }

  const phoneDraftCount = visibleProducts(products, { phoneOnly: true }).length;
  // Everything this page lists, filters and selects from.
  const orderedProducts = orderProducts(products, sortMode, customOrder);
  const regularProducts = visibleProducts(orderedProducts, { showPhoneDrafts, phoneOnly });
  const showOrigin = showPhoneDrafts && !phoneOnly;

  // Collect all unique tags across user's products
  const allTags = useMemo(() => {
    const tagSet = new Set();
    products.forEach((p) => {
      if (Array.isArray(p.tags)) {
        p.tags.forEach((t) => {
          if (typeof t === "string" && t.trim()) tagSet.add(t.trim());
        });
      }
    });
    return Array.from(tagSet).sort((a, b) => a.localeCompare(b));
  }, [products]);

  const isLive = (p) =>
    p.crossPostStatus?.wonni === "active" ||
    p.crossPostStatus?.tiktok === "active" ||
    p.crossPostStatus?.ebay === "active" ||
    p.crossPostStatus?.ebay === "posted" ||
    p.crossPostStatus?.etsy === "active" ||
    p.crossPostStatus?.etsy === "posted" ||
    p.crossPostStatus?.mercari === "active";

  let filteredProducts =
    filter === "live"
      ? regularProducts.filter(isLive)
      : filter === "draft"
      ? regularProducts.filter((p) => !isLive(p))
      : regularProducts;

  if (selectedTag) {
    filteredProducts = filteredProducts.filter(
      (p) => Array.isArray(p.tags) && p.tags.includes(selectedTag)
    );
  }

  // Sold-out products leave the list for the collapsed "N Sold Out" section (same as the app),
  // and the "Sold out" filter shows that section open in place of the grid.
  const inStockProducts = splitSoldOut(regularProducts)[0];
  const [listedProducts, soldOutProducts] = splitSoldOut(filteredProducts);
  filteredProducts = filter === "soldout" ? [] : listedProducts;

  const allSelected = filteredProducts.length > 0 && filteredProducts.every((p) => selectedIds.has(p.id));
  const someSelected = filteredProducts.some((p) => selectedIds.has(p.id));

  const toggleSelectAll = () => {
    const newSelected = new Set(selectedIds);
    if (allSelected) {
      filteredProducts.forEach((p) => newSelected.delete(p.id));
    } else {
      filteredProducts.forEach((p) => newSelected.add(p.id));
    }
    setSelectedIds(newSelected);
  };

  const toggleSelect = (productId) => {
    const newSelected = new Set(selectedIds);
    if (newSelected.has(productId)) {
      newSelected.delete(productId);
    } else {
      newSelected.add(productId);
    }
    setSelectedIds(newSelected);
  };

  // Same cascade-delete rule as ProductDetail's single delete (see
  // deleteProduct.js): each product's live eBay/Etsy/TikTok listings go
  // first, then the Firestore doc. One confirm for the whole batch rather
  // than one per product.
  async function handleBulkDelete() {
    const selected = regularProducts.filter((p) => selectedIds.has(p.id));
    if (!selected.length) return;

    const anyLiveOnMercari = selected.some(isLiveOnMercari);
    const countNote = selected.length === 1 ? `"${selected[0].title}"` : `${selected.length} products`;
    if (!window.confirm(`Delete ${countNote}? This will also remove any live eBay/Etsy/TikTok listings for them. This can't be undone.`)) return;
    if (anyLiveOnMercari && !window.confirm("Some selected products are live on Mercari, which has no automatic delete yet — you'll need to remove those listings manually on Mercari. Continue deleting from Wonni?")) return;

    setBulkDeleting(true);
    setError("");
    const failures = [];
    for (const product of selected) {
      const result = await deleteProduct(callFunction, product);
      if (!result.ok) failures.push(result.error);
    }
    setBulkDeleting(false);
    setSelectedIds(new Set());
    if (failures.length) setError(failures.join(" "));
  }

  // Same callable ProductDetail's "Mark as out of stock" menu item uses
  // (markSoldOutAndCascade) — zeroes quantity respecting quantityVariesByVariant
  // and cascade-pushes to every live platform, without withdrawing any listing.
  async function handleBulkMarkOutOfStock() {
    const selected = regularProducts.filter((p) => selectedIds.has(p.id));
    if (!selected.length) return;

    const countNote = selected.length === 1 ? `"${selected[0].title}"` : `${selected.length} products`;
    if (!window.confirm(`Mark ${countNote} as out of stock? Quantity will be set to 0 everywhere posted, but listings stay live.`)) return;

    setBulkMarkingOOS(true);
    setError("");
    const failures = [];
    for (const product of selected) {
      try {
        await callFunction("markSoldOutAndCascade")({ productId: product.id });
      } catch (e) {
        failures.push(`Couldn't mark "${product.title}" out of stock: ${e.message}`);
      }
    }
    setBulkMarkingOOS(false);
    setSelectedIds(new Set());
    if (failures.length) setError(failures.join(" "));
  }

  return (
    <Layout>
      {/* iOS top bar: (Select | Done · Select All) · actions trailing. Once
          something is selected the trailing side becomes the selection actions. */}
      {/* Toolbar, title, filters and tags stay pinned while the products scroll. */}
      <div className="page-sticky">
      <div className="page-toolbar">
        <button
          className="btn btn-plain"
          onClick={() => { setSelectMode(!selectMode); setSelectedIds(new Set()); }}
        >
          {selectMode ? "Done" : "Select"}
        </button>
        {selectMode && (
          <button className="btn btn-plain" onClick={toggleSelectAll}>
            {allSelected ? "Deselect All" : "Select All"}
          </button>
        )}
        <span className="spacer" />
        {selectMode && someSelected ? (
          <>
            <span className="page-subtitle">{selectedIds.size} selected</span>
            <button className="btn btn-ghost" onClick={() => setShowBulkEditModal(true)}>Edit</button>
            <button className="btn btn-ghost" onClick={() => setShowBulkTagModal(true)}>Tag</button>
            <button className="btn btn-ghost" onClick={handleBulkMarkOutOfStock} disabled={bulkMarkingOOS}>
              {bulkMarkingOOS ? "Marking…" : "Mark Out of Stock"}
            </button>
            <button className="btn btn-ghost-danger" onClick={handleBulkDelete} disabled={bulkDeleting}>
              {bulkDeleting ? "Deleting…" : "Delete"}
            </button>
            <button className="btn btn-primary" onClick={() => setShowBulkPostModal(true)}>
              Post to Platforms
            </button>
          </>
        ) : !selectMode ? (
          <>
            <button className="btn btn-primary" onClick={() => setShowCreateModal(true)}>+ Photo</button>
            <button className="btn btn-primary" onClick={() => setShowTextModal(true)}>+ Text</button>
          </>
        ) : null}
      </div>

      <div className="page-header">
        <div>
          <h1>{phoneOnly ? "Phone drafts" : "Products"}</h1>
          <span className="page-subtitle">
            {regularProducts.length} total · {regularProducts.filter(isLive).length} live
          </span>
        </div>
      </div>
      {/* Segmented status filter + one scrolling row of tag chips. */}
      {!loading && regularProducts.length > 0 && (
      <div className="filter-bar">
        <div className="segmented" role="group" aria-label="Filter products">
          {[
            ["all", "All", inStockProducts.length],
            ["draft", "Drafts", inStockProducts.filter((p) => !isLive(p)).length],
            ["live", "Live", inStockProducts.filter(isLive).length],
            ["soldout", "Sold out", regularProducts.length - inStockProducts.length],
          ].map(([f, label, count]) => (
            <button
              key={f}
              className={filter === f ? "active" : ""}
              aria-pressed={filter === f}
              onClick={() => { setFilter(f); setSelectedIds(new Set()); }}
            >
              {label} {count}
            </button>
          ))}
        </div>

        <div className="view-controls">
          {(phoneOnly || phoneDraftCount > 0) && (
            <button
              className={`btn btn-ghost btn-sm ${phoneOnly ? "active" : ""}`}
              aria-pressed={phoneOnly}
              onClick={() => { setPhoneOnly(!phoneOnly); setSelectedIds(new Set()); }}
            >
              {phoneOnly ? "‹ All products" : `📱 Phone drafts ${phoneDraftCount}`}
            </button>
          )}
          <div className="segmented" role="group" aria-label="Sort">
            {[["newest", "Newest"], ["custom", "Custom"]].map(([m, label]) => (
              <button
                key={m}
                className={sortMode === m ? "active" : ""}
                aria-pressed={sortMode === m}
                disabled={m === "custom" && !customOrder.length}
                title={m === "custom" && !customOrder.length ? "Drag a product to start a custom order" : undefined}
                onClick={() => chooseSort(m)}
              >
                {label}
              </button>
            ))}
          </div>
          <div className="segmented" role="group" aria-label="View">
            {[["tiles", "Tiles"], ["rows", "Rows"]].map(([v, label]) => (
              <button key={v} className={view === v ? "active" : ""} aria-pressed={view === v} onClick={() => chooseView(v)}>
                {label}
              </button>
            ))}
          </div>
        </div>

        {allTags.length > 0 && (
          <div className="chip-row" role="group" aria-label="Filter by tag">
            <button
              className={`chip-filter ${selectedTag === null ? "active" : ""}`}
              aria-pressed={selectedTag === null}
              onClick={() => { setSelectedTag(null); setSelectedIds(new Set()); }}
            >
              All tags
            </button>
            {allTags.map((tag) => (
              <button
                key={tag}
                className={`chip-filter ${selectedTag === tag ? "active" : ""}`}
                aria-pressed={selectedTag === tag}
                onClick={() => { setSelectedTag(selectedTag === tag ? null : tag); setSelectedIds(new Set()); }}
              >
                {tag}
              </button>
            ))}
          </div>
        )}
      </div>
      )}
      </div>

      {showTextModal && (
        <TextImportModal onClose={() => setShowTextModal(false)} onImported={() => setFilter("all")} />
      )}

      {error && <div className="card" style={{ marginBottom: 20, color: "var(--danger)" }}>{error}</div>}

      {loading ? (
        <div className="empty-state">
          <div style={{ fontSize: 32 }}>⏳</div>
          <p>Loading your products…</p>
        </div>
      ) : phoneOnly && regularProducts.length === 0 ? (
        <div className="empty-state">
          <p>No phone drafts.</p>
          <button className="btn btn-ghost" style={{ marginTop: 12 }} onClick={() => setPhoneOnly(false)}>‹ Back to products</button>
        </div>
      ) : regularProducts.length === 0 ? (
        <div className="empty-state">
          <div style={{ fontSize: 32 }}>📦</div>
          <p>No products yet.</p>
          <div className="hstack" style={{ marginTop: 12, gap: 8, justifyContent: "center" }}>
            <button className="btn btn-primary" onClick={() => setShowCreateModal(true)}>+ Photo</button>
            <button className="btn btn-primary" onClick={() => setShowTextModal(true)}>+ Text</button>
          </div>
        </div>
      ) : (
        <>
          <div className={view === "rows" ? "draft-tile-list" : "product-grid"}>
            {filteredProducts.map((p) => {
              const Tile = view === "rows" ? ProductRow : ProductCard;
              // Drag to reorder (not in select mode). The wrapper is the drag source and
              // drop target; clicks still reach the tile inside.
              return (
                <div
                  key={p.id}
                  className={`reorder-item${dragId === p.id ? " dragging" : ""}${dropId === p.id && dragId !== p.id ? " drop-target" : ""}`}
                  draggable={!selectMode}
                  onDragStart={(e) => { e.dataTransfer.effectAllowed = "move"; e.dataTransfer.setData("text/plain", p.id); setDragId(p.id); }}
                  onDragEnd={() => { setDragId(null); setDropId(null); }}
                  onDragOver={(e) => { if (dragId) { e.preventDefault(); if (dropId !== p.id) setDropId(p.id); } }}
                  onDrop={(e) => { e.preventDefault(); dropOnto(dragId, p.id); setDragId(null); setDropId(null); }}
                >
                  <Tile
                    product={p}
                    showOrigin={showOrigin}
                    selectMode={selectMode}
                    selected={selectMode && selectedIds.has(p.id)}
                    onSelect={selectMode ? () => toggleSelect(p.id) : null}
                  />
                  {!selectMode && <span className="reorder-handle" aria-hidden="true">⠿</span>}
                </div>
              );
            })}
          </div>
          {filter === "soldout" && soldOutProducts.length === 0 && (
            <div className="empty-state"><p>Nothing is sold out.</p></div>
          )}
          {!selectMode && <SoldOutSection key={filter} products={soldOutProducts} defaultOpen={filter === "soldout"} />}
        </>
      )}

      {showCreateModal && (
        <CreateDraftModal
          onClose={() => setShowCreateModal(false)}
          onCreated={() => setShowCreateModal(false)}
        />
      )}

      {showBulkPostModal && selectedIds.size > 0 && (
        <BulkPostModal
          productIds={Array.from(selectedIds)}
          products={regularProducts.filter((p) => selectedIds.has(p.id))}
          onClose={() => {
            setShowBulkPostModal(false);
            setSelectedIds(new Set());
          }}
        />
      )}

      {showBulkEditModal && selectedIds.size > 0 && (
        <BulkEditModal
          products={regularProducts.filter((p) => selectedIds.has(p.id))}
          onClose={() => {
            setShowBulkEditModal(false);
            setSelectedIds(new Set());
          }}
        />
      )}

      {showBulkTagModal && selectedIds.size > 0 && (
        <BulkTagModal
          products={regularProducts.filter((p) => selectedIds.has(p.id))}
          allUserTags={allTags}
          onClose={() => {
            setShowBulkTagModal(false);
          }}
          onUpdated={() => {
            setShowBulkTagModal(false);
            setSelectedIds(new Set());
          }}
        />
      )}
    </Layout>
  );
}

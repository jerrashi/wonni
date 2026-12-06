import { useState } from "react";
import { Link } from "react-router-dom";
import Modal from "./ui/Modal";
import { callFunction } from "../firebase";
import { startingRestockQuantity } from "../lib/soldOut";

// "N Sold Out" at the bottom of Products, collapsed by default — the web copy of the
// app's Profile sold-out section (photo, title, price, Restock).
export default function SoldOutSection({ products, defaultOpen = false }) {
  const [open, setOpen] = useState(defaultOpen);
  const [restocking, setRestocking] = useState(null); // product | null
  if (!products.length) return null;
  return (
    <div className="stack" style={{ marginTop: 24, gap: 8 }}>
      <button className="btn btn-plain hstack" style={{ justifyContent: "space-between", width: "100%" }} onClick={() => setOpen(!open)} aria-expanded={open}>
        <span className="text-muted" style={{ fontWeight: 600 }}>{products.length} Sold Out</span>
        <span className="text-muted" aria-hidden="true">{open ? "▴" : "▾"}</span>
      </button>
      {open && products.map((p) => (
        <div key={p.id} className="hstack" style={{ gap: 12 }}>
          <Link to={`/sell/products/${p.id}`} className="hstack" style={{ gap: 12, flex: 1, minWidth: 0, color: "inherit", textDecoration: "none" }}>
            {p.images?.[0]
              ? <img src={p.images[0]} alt="" width={44} height={44} style={{ objectFit: "cover", borderRadius: 6, flexShrink: 0 }} />
              : <div style={{ width: 44, height: 44, borderRadius: 6, background: "var(--fill)", flexShrink: 0 }} />}
            <div style={{ minWidth: 0 }}>
              <div style={{ whiteSpace: "nowrap", overflow: "hidden", textOverflow: "ellipsis" }}>{p.title || "Untitled"}</div>
              {p.listingPrice != null && <div className="text-caption text-muted">${Number(p.listingPrice).toFixed(2)}</div>}
            </div>
          </Link>
          <button className="btn btn-ghost" onClick={() => setRestocking(p)}>Restock</button>
        </div>
      ))}
      {restocking && <RestockModal product={restocking} onClose={() => setRestocking(null)} />}
    </div>
  );
}

function RestockModal({ product, onClose }) {
  const [quantity, setQuantity] = useState(startingRestockQuantity(product));
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState("");
  async function restock() {
    setSaving(true);
    setError("");
    try {
      // The shared stock call: sets every active variant (or the one shared number)
      // and re-lists on every connected marketplace.
      await callFunction("adjustQuantityAndCascade")({ productId: product.id, mode: "set", amount: quantity });
      onClose();
    } catch (e) {
      setError(e.message || "Couldn't restock.");
      setSaving(false);
    }
  }
  return (
    <Modal
      title="Restock"
      onClose={saving ? undefined : onClose}
      width={420}
      footer={<>
        <button className="btn btn-ghost" onClick={onClose} disabled={saving}>Cancel</button>
        <button className="btn btn-primary" onClick={restock} disabled={saving || quantity < 1}>{saving ? "Restocking…" : "Restock"}</button>
      </>}
    >
      <div className="stack" style={{ gap: 12 }}>
        <div style={{ fontWeight: 600 }}>{product.title || "Untitled"}</div>
        <label className="form-row">
          <span className="field-label">Quantity</span>
          <input type="number" min={1} max={999} value={quantity} onChange={(e) => setQuantity(Math.max(1, Math.min(999, Number(e.target.value) || 1)))} style={{ width: 90 }} />
        </label>
        <div className="text-caption text-muted">Puts it back in stock and updates every connected marketplace.</div>
        {error && <div className="text-caption text-danger">{error}</div>}
      </div>
    </Modal>
  );
}

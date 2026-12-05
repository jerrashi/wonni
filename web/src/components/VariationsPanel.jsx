// Manage variations panel (mock: Wonni Mocks › Variation photos v12.5) — same screen as
// iOS ManageVariationsView. Rules: lib/variations.js. Every change is saved at once
// through `applyPatch(build)`: the page flushes its own pending autosave, re-reads the
// doc, calls build(model of that doc) and writes the returned fields.
import { useEffect, useMemo, useRef, useState } from "react";
import { variationsModel, FLAGS } from "../lib/variations.js";
import Modal from "./ui/Modal";

const MERCARI_ALERT_KEY = "wonni.subVariationMercariAlertHidden";

const errorText = (e) => ({
  emptyName: "Name can't be empty.",
  nameTaken: "That name is already used.",
  notFound: "This changed somewhere else. Reload and try again.",
  noSubOption: "Give the sub-variation a type, e.g. Size.",
  lastVariation: "A product needs at least one variation.",
}[e] || "Couldn't save.");

function readAlertHidden() {
  try { return localStorage.getItem(MERCARI_ALERT_KEY) === "1"; } catch { return false; }
}

export default function VariationsPanel({ product, applyPatch, uploadPhotos, postsToMercari, onEditOptions }) {
  const model = useMemo(() => variationsModel(product), [product]);
  const [error, setError] = useState("");
  const [selecting, setSelecting] = useState(null);
  const [selected, setSelected] = useState(() => new Set());
  const [mercariAlert, setMercariAlert] = useState(false);
  const [confirmDelete, setConfirmDelete] = useState(null);
  const prevShape = useRef(model.shape);

  // An edit that turned a menu back into a grid with sub-variation photos on: those
  // photos just became Mercari only.
  useEffect(() => {
    if (prevShape.current === "menu" && model.shape === "grid" && model.photosVary && model.subPhotosVary && !readAlertHidden()) {
      setMercariAlert(true);
    }
    prevShape.current = model.shape;
  }, [model.shape, model.photosVary, model.subPhotosVary]);

  async function write(build) {
    try {
      let failure = null;
      await applyPatch((m) => {
        const out = build(m);
        if (out && out.error) { failure = out.error; return null; }
        return out && "patch" in out ? out.patch : out;
      });
      setError(failure ? errorText(failure) : "");
    } catch (e) {
      setError(e?.message || "Couldn't save. Check your connection and try again.");
    }
  }

  async function toggle(flag, on) {
    await write((m) => m.setting(flag, on));
    if (flag === FLAGS.subPhotos && on && model.shape === "grid" && !readAlertHidden()) setMercariAlert(true);
    if (flag === FLAGS.photos && !on) { setSelecting(null); setSelected(new Set()); }
  }

  async function addPhotos(files, tags) {
    if (!files.length) return;
    try {
      const urls = await uploadPhotos(files);
      await write((m) => m.addingPhotos(urls, tags));
    } catch (e) {
      setError(e?.message || "Couldn't upload photos.");
    }
  }

  async function deleteSelected() {
    const ids = new Set(selected);
    setSelected(new Set());
    await write((m) => m.deletingPhotos(ids).patch);
  }

  const rows = model.rows();
  const { primary, secondary } = model;
  const anyParentOn = model.priceVaries || model.quantityVaries || model.photosVary;

  return (
    <div className="vp">
      <div className="vp-group-label">Variations have different</div>
      <div className="vp-group">
        <Switch label="Prices" on={model.priceVaries} onChange={(v) => toggle(FLAGS.price, v)} />
        <Switch label="Quantities" on={model.quantityVaries} onChange={(v) => toggle(FLAGS.quantity, v)} />
        {!model.quantityVaries && (
          <div className="vp-row vp-indent">
            <span>Quantity</span>
            <NumberInput value={model.sharedQuantity} integer label="Quantity"
              onCommit={(n) => write((m) => m.settingSharedQuantity(n ?? 0))} />
          </div>
        )}
        <Switch label="Photos" on={model.photosVary} onChange={(v) => toggle(FLAGS.photos, v)} />
      </div>

      {model.hasSubVariations && anyParentOn && (
        <>
          <div className="vp-group-label">Sub-variations have different</div>
          <div className="vp-group">
            {model.priceVaries && <Switch label="Prices" on={model.subPriceVaries} onChange={(v) => toggle(FLAGS.subPrice, v)} />}
            {model.quantityVaries && <Switch label="Quantities" on={model.subQuantityVaries} onChange={(v) => toggle(FLAGS.subQuantity, v)} />}
            {model.photosVary && (
              <Switch label="Photos" caption={model.shape === "grid" ? "Mercari only" : null}
                on={model.subPhotosVary} onChange={(v) => toggle(FLAGS.subPhotos, v)} />
            )}
          </div>
        </>
      )}

      <div className="vp-group-label vp-split">
        <span>{primary ? `${primary}s` : "Variations"}</span>
        {onEditOptions && <button type="button" className="btn btn-plain" onClick={onEditOptions}>Edit options</button>}
      </div>
      <div className="vp-group">
        {rows.map((row) => {
          const isSelecting = selecting === row.value;
          return (
            <div className="vp-card" key={row.value}>
              <div className="vp-head">
                <TextInput value={row.value} bold label={`${primary} name`}
                  onCommit={(name) => write((m) => m.renamingVariation(row.value, name))} />
                {model.priceVaries && (
                  <NumberInput value={row.price} placeholder={model.listingPrice} label={`${row.value} price`}
                    onCommit={(n) => write((m) => m.settingVariationPrice(row.value, n))} />
                )}
                {model.quantityVaries && (row.subs.length === 0 || model.pooled ? (
                  <>
                    <span className="vp-cap">Qty</span>
                    <NumberInput value={row.quantity} integer label={`${row.value} quantity`}
                      onCommit={(n) => write((m) => m.settingVariationQuantity(row.value, n ?? 0))} />
                  </>
                ) : <span className="vp-cap">{row.quantity} in stock</span>)}
                {model.photosVary && (isSelecting
                  ? <button type="button" className="btn btn-plain vp-done" onClick={() => { setSelecting(null); setSelected(new Set()); }}>Done</button>
                  : (
                    <button type="button" className="vp-pencil" aria-label={`Edit ${row.value} photos`}
                      onClick={() => { setSelecting(row.value); setSelected(new Set()); }}>✎</button>
                  ))}
              </div>
              {model.photosVary && (
                <PhotoRow photos={row.photos} selecting={isSelecting} selected={selected} setSelected={setSelected}
                  addLabel={`Add photos to ${row.value}`} onAdd={(files) => addPhotos(files, model.tagsFor(row.value))} />
              )}
              {row.subs.length > 0 && (
                <div className="vp-subs">
                  {row.subs.map((sub) => (
                    <div className="vp-sub" key={sub.variantId}>
                      <div className="vp-head">
                        <TextInput value={sub.name} label={`${secondary} name`}
                          onCommit={(name) => write((m) => m.renamingSub(sub.variantId, name))} />
                        {model.priceVaries && model.subPriceVaries && (
                          <NumberInput value={sub.ownPrice} placeholder={row.price ?? model.listingPrice}
                            label={`${row.value} ${sub.name} price`}
                            onCommit={(n) => write((m) => m.settingSubPrice(sub.variantId, n))} />
                        )}
                        {model.quantityVaries && model.subQuantityVaries && (
                          <>
                            <span className="vp-cap">Qty</span>
                            <NumberInput value={sub.quantity} integer label={`${row.value} ${sub.name} quantity`}
                              onCommit={(n) => write((m) => m.settingSubQuantity(sub.variantId, n ?? 0))} />
                          </>
                        )}
                        <button type="button" className="vp-x" aria-label={`Delete ${sub.name}`} title={`Delete ${sub.name}`}
                          onClick={() => write((m) => m.deletingSub(sub.variantId))}>−</button>
                      </div>
                      {model.photosVary && model.subPhotosVary && (
                        <PhotoRow photos={sub.photos} selecting={isSelecting} selected={selected} setSelected={setSelected}
                          addLabel={`Add photos to ${row.value} ${sub.name}`}
                          onAdd={(files) => addPhotos(files, model.tagsFor(row.value, sub.name))} />
                      )}
                    </div>
                  ))}
                </div>
              )}
              {isSelecting ? (
                <div className="vp-editbar">
                  <button type="button" className="btn btn-plain vp-danger" onClick={() => setConfirmDelete(row.value)}>Delete {row.value}</button>
                  <button type="button" className="btn btn-plain vp-danger" disabled={!selected.size} onClick={deleteSelected}>
                    {selected.size ? `Delete ${selected.size} photo${selected.size === 1 ? "" : "s"}` : "Delete"}
                  </button>
                </div>
              ) : (
                <AddSub label={secondary ? `+ Add ${secondary.toLowerCase()}` : "+ Add sub-variation"} askType={!secondary}
                  onAdd={(name, type) => write((m) => m.addingSub(row.value, name, product.id, undefined, type))} />
              )}
            </div>
          );
        })}
      </div>

      {postsToMercari && <MercariOrder model={model} write={write} />}

      {error && <div className="vp-error" role="alert">{error}</div>}

      {mercariAlert && (
        <Modal bare role="alertdialog" labelledBy="vp-alert-title" width={320} style={{ textAlign: "center" }}>
            <div className="modal-body">
              <strong id="vp-alert-title">Mercari only</strong>
              <p style={{ margin: "6px 0 0", fontSize: 13 }}>
                eBay &amp; Etsy do not allow different photos for sub-variations. Any changes will only apply to Mercari listing(s).
              </p>
            </div>
            <div className="modal-footer" style={{ justifyContent: "center" }}>
              <button type="button" className="btn btn-ghost" onClick={() => {
                try { localStorage.setItem(MERCARI_ALERT_KEY, "1"); } catch { /* private mode */ }
                setMercariAlert(false);
              }}>Don&apos;t show again</button>
              <button type="button" className="btn btn-primary" onClick={() => setMercariAlert(false)}>OK</button>
            </div>
          </Modal>
      )}

      {confirmDelete && (
        <Modal bare role="alertdialog" width={340}>
            <div className="modal-body">
              <strong>Delete {confirmDelete}?</strong>
              <p style={{ margin: "6px 0 0", fontSize: 13 }}>Its sizes, prices and quantities are deleted. Its photos stay on the listing.</p>
            </div>
            <div className="modal-footer">
              <button type="button" className="btn btn-ghost" onClick={() => setConfirmDelete(null)}>Cancel</button>
              <button type="button" className="btn btn-ghost-danger" onClick={async () => {
                const value = confirmDelete;
                setConfirmDelete(null);
                setSelecting(null);
                await write((m) => m.deletingVariation(value));
              }}>Delete</button>
            </div>
          </Modal>
      )}
    </div>
  );
}

function Switch({ label, caption, on, onChange }) {
  return (
    <label className="vp-row">
      <span className="vp-label">
        {label}
        {caption && <small className="vp-warn">{caption}</small>}
      </span>
      <input type="checkbox" role="switch" className="vp-switch" checked={on} aria-label={label}
        onChange={(e) => onChange(e.target.checked)} />
    </label>
  );
}

function TextInput({ value, bold, label, onCommit }) {
  const [draft, setDraft] = useState(value);
  useEffect(() => setDraft(value), [value]);
  const commit = () => {
    const next = draft.trim();
    if (!next) { setDraft(value); return; }
    if (next !== value) onCommit(next);
  };
  return (
    <input className={`vp-name${bold ? " vp-bold" : ""}`} value={draft} aria-label={label}
      onChange={(e) => setDraft(e.target.value)} onBlur={commit}
      onKeyDown={(e) => { if (e.key === "Enter") e.currentTarget.blur(); }} />
  );
}

/** Price (dollars) or whole number; blank = null. The placeholder is the value it follows. */
function NumberInput({ value, integer, placeholder, label, onCommit }) {
  const fmt = (n) => (n == null ? "" : integer ? String(Math.trunc(n)) : String(n));
  const [draft, setDraft] = useState(fmt(value));
  useEffect(() => setDraft(fmt(value)), [value]); // eslint-disable-line react-hooks/exhaustive-deps
  const commit = () => {
    const trimmed = draft.trim();
    const next = trimmed === "" ? null : Number(trimmed);
    if (trimmed !== "" && !Number.isFinite(next)) { setDraft(fmt(value)); return; }
    if (next !== (value ?? null)) onCommit(next);
  };
  return (
    <span className={`vp-num${integer ? " vp-int" : ""}`}>
      {!integer && <span aria-hidden="true">$</span>}
      <input inputMode={integer ? "numeric" : "decimal"} value={draft} aria-label={label}
        placeholder={placeholder == null ? "" : String(placeholder)}
        onChange={(e) => setDraft(e.target.value)} onBlur={commit}
        onKeyDown={(e) => { if (e.key === "Enter") e.currentTarget.blur(); }} />
    </span>
  );
}

// "+ Add size" on a variation card. With no sub-variation type yet (`askType`) it also
// asks for the type, e.g. Size; that first one starts the option for every card.
function AddSub({ label, askType, onAdd }) {
  const [open, setOpen] = useState(false);
  const [type, setType] = useState("");
  const [name, setName] = useState("");
  if (!open) {
    return (
      <button type="button" className="btn btn-plain vp-add-sub"
        onClick={() => { setType(""); setName(""); setOpen(true); }}>{label}</button>
    );
  }
  const ready = name.trim() && (!askType || type.trim());
  const submit = () => { if (ready) onAdd(name.trim(), askType ? type.trim() : undefined); setOpen(false); };
  const esc = (e) => { if (e.key === "Escape") setOpen(false); };
  return (
    <form className="vp-add-form" onSubmit={(e) => { e.preventDefault(); submit(); }}>
      {askType && (
        <input className="input" autoFocus value={type} placeholder="Type, e.g. Size" aria-label="Sub-variation type"
          onChange={(e) => setType(e.target.value)} onKeyDown={esc} />
      )}
      <input className="input" autoFocus={!askType} value={name} placeholder={askType ? "Name, e.g. S" : "Name"}
        aria-label="New sub-variation name" onChange={(e) => setName(e.target.value)} onKeyDown={esc} />
      <button type="submit" className="btn btn-primary" disabled={!ready}>Add</button>
      <button type="button" className="btn btn-ghost" onClick={() => setOpen(false)}>Cancel</button>
    </form>
  );
}

/** Own photos in a sideways strip that fades at a clipped edge, with a fixed "+". */
function PhotoRow({ photos, selecting, selected, setSelected, addLabel, onAdd }) {
  const stripRef = useRef(null);
  const fileRef = useRef(null);
  const [fade, setFade] = useState({ left: false, right: false });
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    const el = stripRef.current;
    if (!el) return undefined;
    const update = () => setFade({
      left: el.scrollLeft > 1,
      right: el.scrollLeft + el.clientWidth < el.scrollWidth - 1,
    });
    update();
    el.addEventListener("scroll", update, { passive: true });
    const ro = new ResizeObserver(update);
    ro.observe(el);
    return () => { el.removeEventListener("scroll", update); ro.disconnect(); };
  }, [photos.length]);

  const toggle = (id) => setSelected((prev) => {
    const next = new Set(prev);
    if (next.has(id)) next.delete(id); else next.add(id);
    return next;
  });

  return (
    <div className="vp-photos">
      <div ref={stripRef} className={`vp-strip${fade.left ? " fl" : ""}${fade.right ? " fr" : ""}`}>
        {photos.length === 0 && <span className="vp-empty">No photos yet</span>}
        {photos.map((photo) => (selecting ? (
          <button key={photo.id} type="button" className={`vp-ph${selected.has(photo.id) ? " on" : ""}`}
            aria-pressed={selected.has(photo.id)} aria-label="Select photo" onClick={() => toggle(photo.id)}>
            <img src={photo.url} alt="" loading="lazy" />
            <span className="vp-tick" aria-hidden="true">{selected.has(photo.id) ? "✓" : ""}</span>
          </button>
        ) : (
          <span key={photo.id} className="vp-ph"><img src={photo.url} alt="" loading="lazy" /></span>
        )))}
      </div>
      {!selecting && (
        <>
          <button type="button" className="vp-plus" aria-label={addLabel} disabled={busy}
            onClick={() => fileRef.current?.click()}>{busy ? "…" : "+"}</button>
          <input ref={fileRef} type="file" accept="image/*" multiple hidden onChange={async (e) => {
            const files = [...(e.target.files || [])];
            e.target.value = "";
            setBusy(true);
            try { await onAdd(files); } finally { setBusy(false); }
          }} />
        </>
      )}
    </div>
  );
}

/** One photo order for every Mercari listing: blocks for the size's / variation's own
 *  photos, listing photos dragged or left out. */
function MercariOrder({ model, write }) {
  const order = model.mercariOrder();
  const [dragging, setDragging] = useState(null);
  const visible = order.filter((t) => (t === "sub" ? model.photosVary && model.subPhotosVary && model.hasSubVariations
    : t === "var" ? model.photosVary : true));
  const urlOf = new Map(model.mercariListingPhotos.map((x) => [x.url, x]));

  const move = (token, before) => {
    if (!token || token === before) return;
    const next = order.filter((t) => t !== token);
    const at = next.indexOf(before);
    next.splice(at === -1 ? next.length : at, 0, token);
    write((m) => m.settingMercariOrder(next));
  };

  const rows = model.rows();
  const pick = rows.find((r) => r.subs.some((s) => s.photos.length)) || rows.find((r) => r.subs.length) || rows[0];
  const sample = pick
    ? (pick.subs[0]
      ? { name: `${pick.value} - ${pick.subs[0].name}`, photos: model.mercariPhotos(pick.subs[0].values) }
      : { name: pick.value, photos: model.mercariPhotos({ [model.primary]: pick.value }) })
    : null;

  return (
    <>
      <div className="vp-group-label">Mercari photos</div>
      <div className="vp-group">
        <div className="vp-mercari">
          <div className="vp-strip">
            {visible.map((t) => {
              const common = {
                key: t,
                draggable: true,
                onDragStart: (e) => { setDragging(t); e.dataTransfer.effectAllowed = "move"; },
                onDragOver: (e) => e.preventDefault(),
                onDrop: (e) => { e.preventDefault(); move(dragging, t); setDragging(null); },
              };
              if (t === "sub" || t === "var") {
                const name = t === "sub" ? model.secondary || "Size" : model.primary || "Variation";
                return <span {...common} className="vp-block" title="Drag to reorder"><b>{name}</b><small>photos</small></span>;
              }
              const out = model.mercariExcluded.has(t);
              return (
                <button {...common} type="button" className={`vp-ph${out ? " off" : ""}`}
                  aria-label={out ? "Listing photo, left out" : "Listing photo, included"}
                  onClick={() => write((m) => m.togglingMercariExcluded(t))}>
                  <img src={urlOf.get(t)?.url || t} alt="" loading="lazy" />
                </button>
              );
            })}
          </div>
          {sample && (
            <div className="vp-sample">
              <span className="vp-cap">{sample.name} gets:</span>
              <span className="vp-thumbs">{sample.photos.map((x) => <img key={x.url} src={x.url} alt="" />)}</span>
            </div>
          )}
        </div>
      </div>
      <p className="vp-foot">Every Mercari listing uses this order. Drag to reorder; click a listing photo to leave it out.</p>
    </>
  );
}

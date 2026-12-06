import { useState } from "react";
import Modal from "./ui/Modal";
import { generateVariantId, MAX_VARIATION_DIMENSIONS } from "../lib/variantOptions";

// ─── ManageVariationsModal ──────────────────────────────────────────────────
// Etsy-style structure editor: add/edit/delete option dimensions and their
// ordered values. Doesn't touch price/qty/SKU — that's the table below.
export default function ManageVariationsModal({ options, onChange, onClose, error, initialView }) {
  const isSingleStyle = options.length === 0 || (options.length === 1 && options[0].values.length <= 1);
  const startView = initialView || (isSingleStyle ? "edit" : "list");
  const [view, setView] = useState(startView);

  const [draftId, setDraftId] = useState(() => {
    if (startView === "edit") {
      if (options.length === 1 && options[0].values.length <= 1) {
        return options[0].id;
      }
      return generateVariantId();
    }
    return null;
  });
  const [draftName, setDraftName] = useState(() => {
    if (startView === "edit" && options.length === 1 && options[0].values.length <= 1) {
      return options[0].name || "";
    }
    return "";
  });
  const [originalName, setOriginalName] = useState(() => {
    if (startView === "edit" && options.length === 1 && options[0].values.length <= 1) {
      return options[0].name || null;
    }
    return null;
  });
  // Snapshot of the option's values when editing began, in order — diffed
  // against draftValues at save time to find which ones were removed
  // outright (as opposed to renamed in place).
  const [originalValues, setOriginalValues] = useState(() => {
    if (startView === "edit" && options.length === 1 && options[0].values.length <= 1) {
      return options[0].values || [];
    }
    return [];
  });
  // Each entry is { id, text, original }. `original` is the value's text when
  // editing began (null for freshly-added values) — used at save time to tell
  // "renamed this value" apart from "removed one, added another", so existing
  // variant rows can be relabeled in place instead of orphaned.
  const [draftValues, setDraftValues] = useState(() => {
    if (startView === "edit" && options.length === 1 && options[0].values.length <= 1) {
      return (options[0].values || []).map((v) => ({ id: generateVariantId(), text: v, original: v }));
    }
    return [];
  });
  const [newValueText, setNewValueText] = useState("");
  // Every structural change here writes straight to Firestore via onChange
  // (unlike the price/SKU/qty table, which batches behind its own Save
  // button) — this tracks that in-flight write so buttons can't double-fire.
  const [saving, setSaving] = useState(false);

  function openEdit(option) {
    setDraftId(option.id);
    setDraftName(option.name);
    setOriginalName(option.name);
    setOriginalValues(option.values);
    setDraftValues(option.values.map((v) => ({ id: generateVariantId(), text: v, original: v })));
    setNewValueText("");
    setView("edit");
  }

  function openAdd() {
    setDraftId(generateVariantId());
    setDraftName("");
    setOriginalName(null);
    setOriginalValues([]);
    setDraftValues([]);
    setNewValueText("");
    setView("edit");
  }

  function addDraftValue() {
    const v = newValueText.trim();
    if (!v || draftValues.some((d) => d.text === v)) return;
    setDraftValues((prev) => [...prev, { id: generateVariantId(), text: v, original: null }]);
    setNewValueText("");
  }

  function removeDraftValue(id) {
    setDraftValues((prev) => prev.filter((d) => d.id !== id));
  }

  function editDraftValue(id, text) {
    setDraftValues((prev) => prev.map((d) => (d.id === id ? { ...d, text } : d)));
  }

  async function saveDraft() {
    const name = draftName.trim();
    const values = draftValues.map((d) => d.text.trim());
    if (!name || !values.length || values.some((v) => !v)) return;
    // Typing one value's text to match another's would silently collapse two
    // combos into one and orphan a variant — block it instead of guessing.
    if (new Set(values).size !== values.length) return;
    const exists = options.some((o) => o.id === draftId);
    const nextOptions = exists
      ? options.map((o) => (o.id === draftId ? { ...o, name, values } : o))
      : [...options, { id: draftId, name, values }];
    // Renames: same slot, different text. Additions: freshly-typed values
    // with no `original`. Removals: original values no longer represented by
    // any current draft value (deleted via its Remove button).
    const valueRenames = draftValues
      .filter((d) => d.original !== null && d.original !== d.text.trim())
      .map((d) => [d.original, d.text.trim()]);
    const addedValues = draftValues.filter((d) => d.original === null).map((d) => d.text.trim());
    const removedValues = originalValues.filter((ov) => !draftValues.some((d) => d.original === ov));
    const changeInfo = exists
      ? { optionName: originalName, newOptionName: name, valueRenames, addedValues, removedValues }
      // Brand-new option: every value is "added", in entry order — the first
      // is what carries over onto existing rows (see addNewOptionDimension).
      : { isNewOption: true, newOptionName: name, addedValues: values };
    // Only leave the edit view if the parent actually applied *and persisted*
    // the change — if the user declined a delete confirm, or the Firestore
    // write failed, flipping to the list view here would show stale/unchanged
    // data and look like the edit was silently reverted, even though the
    // draft itself is still intact.
    setSaving(true);
    const applied = await onChange(nextOptions, changeInfo);
    setSaving(false);
    if (applied) {
      if (isSingleStyle) {
        onClose();
      } else {
        setView("list");
      }
    }
  }

  async function deleteOption(id) {
    const opt = options.find((o) => o.id === id);
    setSaving(true);
    await onChange(options.filter((o) => o.id !== id), { removeOption: opt?.name });
    setSaving(false);
  }

  return (
    <Modal bare onClose={onClose}>
        <div className="modal-header">
          <h2>{view === "edit" ? (options.some((o) => o.id === draftId) ? "Edit variation" : "Add variation") : "Manage variations"}</h2>
          <button className="btn btn-ghost" style={{ padding: "4px 8px" }} onClick={onClose} disabled={saving}>✕</button>
        </div>

        <div className="modal-body">
          {view === "list" ? (
            <>
              {/* A single option with at most one value is no real choice —
                  nothing to distinguish, nothing worth presenting as an
                  editable "variation". Treat it the same as no options at
                  all: just offer to add a real one. Self-resolves the
                  moment a second dimension gets added (options.length
                  stops being 1), or if that lone option ever gains a
                  second value through some other path. */}
              {options.length === 0 || (options.length === 1 && options[0].values.length <= 1) ? (
                <p className="detail-copy text-caption">
                  No variations yet — this is a single-SKU listing.
                </p>
              ) : (
                options.map((opt) => (
                  <div key={opt.id} className="variation-summary-card">
                    <div>
                      <div style={{ fontWeight: 600 }}>{opt.name || "(unnamed)"}</div>
                      <div className="text-caption">
                        {opt.values.length} option{opt.values.length === 1 ? "" : "s"}
                      </div>
                      <div style={{ display: "flex", flexWrap: "wrap", gap: 6, marginTop: 6 }}>
                        {opt.values.map((v) => (
                          <span key={v} className="chip chip-draft">{v}</span>
                        ))}
                      </div>
                    </div>
                    <div style={{ display: "flex", gap: 6, flexShrink: 0 }}>
                      <button className="btn btn-ghost" title="Edit" onClick={() => openEdit(opt)} disabled={saving}>✏</button>
                      <button className="btn btn-danger" title="Delete" onClick={() => deleteOption(opt.id)} disabled={saving}>🗑</button>
                    </div>
                  </div>
                ))
              )}
              {options.length < MAX_VARIATION_DIMENSIONS && (
                <button className="btn btn-ghost" onClick={openAdd} disabled={saving}>
                  {options.length === 1 && options[0].values.length > 1 ? "+ Add a sub-variation" : "+ Add a variation"}
                </button>
              )}
            </>
          ) : (
            <>
              <div className="modal-field">
                <label>Name</label>
                <input
                  className="input"
                  placeholder="e.g. Style"
                  value={draftName}
                  onChange={(e) => setDraftName(e.target.value)}
                  disabled={saving}
                />
              </div>
              <div className="modal-field">
                <label>Options ({draftValues.length})</label>
                <div style={{ display: "flex", flexDirection: "column", gap: 4 }}>
                  {draftValues.map((d) => (
                    <div
                      key={d.id}
                      style={{
                        display: "flex", alignItems: "center", gap: 8, padding: "4px 8px",
                        border: "1px solid var(--border)", borderRadius: 6,
                      }}
                    >
                      <input
                        className="input"
                        style={{ flex: 1, border: "none", padding: "2px 4px" }}
                        value={d.text}
                        onChange={(e) => editDraftValue(d.id, e.target.value)}
                        disabled={saving}
                      />
                      <button
                        className="btn btn-ghost"
                        style={{ padding: "2px 8px" }}
                        onClick={() => removeDraftValue(d.id)}
                        disabled={saving}
                      >
                        Remove
                      </button>
                    </div>
                  ))}
                </div>
                <div style={{ display: "flex", gap: 8, marginTop: 8 }}>
                  <input
                    className="input"
                    placeholder="Enter an option…"
                    value={newValueText}
                    onChange={(e) => setNewValueText(e.target.value)}
                    onKeyDown={(e) => { if (e.key === "Enter") { e.preventDefault(); addDraftValue(); } }}
                    disabled={saving}
                  />
                  <button className="btn btn-ghost" onClick={addDraftValue} disabled={saving}>Add</button>
                </div>
              </div>
            </>
          )}
          {error && (
            <p className="detail-copy" style={{ fontSize: 12, color: "var(--danger)", marginTop: 8 }}>
              {error}
            </p>
          )}
        </div>

        <div className="modal-footer">
          {view === "edit" ? (
            <>
              <button className="btn btn-ghost" onClick={() => (isSingleStyle ? onClose() : setView("list"))} disabled={saving}>Cancel</button>
              <button
                className="btn btn-primary"
                disabled={saving || !draftName.trim() || !draftValues.length}
                onClick={saveDraft}
              >
                {saving ? "Saving…" : "Done"}
              </button>
            </>
          ) : (
            <button className="btn btn-primary" onClick={onClose} disabled={saving}>
              {saving ? "Saving…" : "Done"}
            </button>
          )}
        </div>
      </Modal>
  );
}

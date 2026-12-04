import { useEffect, useState } from "react";
import { parseMercariId, mercariItemUrl } from "../lib/mercari";

// The product's Mercari listing link: paste a URL, the app's share text or an item id.
// Saved on blur / Enter (`onSave(id)`, null = unlink); shows the clean URL afterwards.
export default function MercariLinkField({ linkedId, onSave }) {
  const shown = linkedId ? mercariItemUrl(linkedId) : "";
  const [text, setText] = useState(shown);
  const [error, setError] = useState("");
  const [saving, setSaving] = useState(false);

  // Follow the saved link (another tab, the phone) unless the user is mid-edit.
  useEffect(() => { if (!saving) setText(shown); }, [shown]); // eslint-disable-line react-hooks/exhaustive-deps

  async function commit(value) {
    const trimmed = value.trim();
    const id = trimmed ? parseMercariId(trimmed) : null;
    if (trimmed && !id) {
      setError(/merc\.li/i.test(trimmed)
        ? "Short links can't be read here. Open it and paste the full mercari.com link."
        : "No Mercari item ID found (it looks like m12345678901).");
      return;
    }
    setError("");
    if ((id ?? null) === (linkedId ?? null)) { setText(shown); return; }
    setSaving(true);
    try {
      await onSave(id);
      setText(id ? mercariItemUrl(id) : "");
    } catch (e) {
      setError(e.message || "Couldn't save the link.");
    } finally {
      setSaving(false);
    }
  }

  return (
    <div className="modal-field" style={{ marginTop: 12, marginBottom: 8, maxWidth: 360 }}>
      <label className="field-label" htmlFor="mercari-link">Mercari listing</label>
      <input
        id="mercari-link"
        className="input"
        type="text"
        placeholder="Paste a Mercari link or item ID"
        value={text}
        disabled={saving}
        onChange={(e) => { setText(e.target.value); setError(""); }}
        onPaste={(e) => {
          // Save a paste straight away, so pasting is all it takes.
          const pasted = e.clipboardData.getData("text");
          if (!parseMercariId(pasted)) return;
          e.preventDefault();
          setText(pasted);
          commit(pasted);
        }}
        onBlur={(e) => commit(e.target.value)}
        onKeyDown={(e) => { if (e.key === "Enter") e.currentTarget.blur(); }}
      />
      <span className={error ? "text-caption2 text-danger" : "text-caption2 text-muted"}>
        {error || "Leave empty to unlink."}
      </span>
    </div>
  );
}

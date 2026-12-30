import { useState } from "react";
import { INTERVALS, autoLowerProblems, autoLowerSummary } from "../lib/autoLower";

const parse = (text) => (text.trim() === "" || Number.isNaN(Number(text)) ? null : Number(text));

/** Keeps what is typed ("2.") while it still means the staged number. */
function AmountInput({ label, value, onChange }) {
  const [text, setText] = useState(value ?? "");
  const shown = parse(String(text)) === (value ?? null) ? text : value ?? "";
  return (
    <input className="input auto-lower-amount" inputMode="decimal" aria-label={label} value={shown}
      onChange={(e) => {
        if (!/^\d*\.?\d*$/.test(e.target.value)) return;
        setText(e.target.value);
        onChange(parse(e.target.value));
      }} />
  );
}

/** Auto-lower price: `product` is the product with this page's unsaved edits, `saved` without. */
export default function AutoLowerFields({ product, saved, onChange }) {
  const setting = product.autoLower ?? null;
  const summary = autoLowerSummary(product, { saved });
  const set = (patch) => onChange({ ...setting, ...patch });
  return (
    <div className="auto-lower">
      <label className="hstack">
        <input type="checkbox" role="switch" className="vp-switch" checked={!!setting}
          onChange={(e) => onChange(e.target.checked ? saved?.autoLower ?? { amount: null, everyDays: 3, minPrice: null } : null)} />
        Auto-lower price
      </label>
      {setting && (
        <>
          <div className="auto-lower-row">
            Lower by $ <AmountInput label="Lower by" value={setting.amount} onChange={(amount) => set({ amount })} />
            every
            <select className="input auto-lower-days" aria-label="Every" value={setting.everyDays}
              onChange={(e) => set({ everyDays: Number(e.target.value) })}>
              {INTERVALS.map((d) => <option key={d} value={d}>{d} days</option>)}
            </select>
            down to $ <AmountInput label="Minimum price" value={setting.minPrice} onChange={(minPrice) => set({ minPrice })} />
          </div>
          <p className={`text-footnote ${summary.warn ? "text-warning" : "text-muted"}`} role="status">{summary.text}</p>
          {autoLowerProblems(saved).map((t) => <p key={t} className="text-footnote text-warning">{t}</p>)}
        </>
      )}
    </div>
  );
}

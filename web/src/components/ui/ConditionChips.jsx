import { CONDITIONS, normalizeCondition } from "../../lib/conditions";

/** The one condition control, same as the iPhone's ConditionChips: New · Like new ·
 *  Good · Fair · For parts on one scrolling row. Clicking the selected chip clears it
 *  (onChange(null)) when `clearable` — bulk edit uses that for "Unchanged". */
export default function ConditionChips({ value, onChange, clearable = false }) {
  const selected = normalizeCondition(value);
  return (
    <div className="chip-row" role="radiogroup" aria-label="Condition" style={{ maskImage: "none", flex: "0 1 auto" }}>
      {CONDITIONS.map(([v, label]) => {
        const on = selected === v;
        return (
          <button
            key={v}
            type="button"
            role="radio"
            aria-checked={on}
            className={`chip-filter${on ? " active" : ""}`}
            onClick={() => onChange(on && clearable ? null : v)}
          >
            {label}
          </button>
        );
      })}
    </div>
  );
}

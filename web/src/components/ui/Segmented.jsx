// The one segmented control (iOS-style), styled by `.segmented` in index.css.
//
//   <Segmented label="eBay when sold out" value={v} onChange={setV}
//              options={[{ value: "zero", label: "Set quantity to 0" }, …]} />
export default function Segmented({ label, value, onChange, options, disabled = false, className = "", style }) {
  return (
    <div className={`segmented ${className}`.trim()} role="radiogroup" aria-label={label} style={style}>
      {options.map((o) => (
        <button
          key={o.value}
          type="button"
          role="radio"
          aria-checked={value === o.value}
          className={value === o.value ? "active" : undefined}
          disabled={disabled}
          onClick={() => value !== o.value && onChange(o.value)}
        >
          {o.label}
        </button>
      ))}
    </div>
  );
}

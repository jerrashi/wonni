import { useEffect, useRef } from "react";

// The one dialog shell: overlay, sheet, header, scrolling body, footer. Every modal on the
// dashboard renders through this, so the look lives in index.css `.modal*` and nowhere else.
//
//   <Modal title="Edit sale" onClose={close} width={540}
//          footer={<><button className="btn btn-ghost">Cancel</button>…</>}>
//     …body…
//   </Modal>
//
// onClose: called on overlay click, Escape and the ✕ (when `closeButton`). Pass undefined
// while something is running to make the dialog stay put.
// headerLeading / headerActions: buttons before the title (Back, Cancel) / on the trailing
// side (Done, ✕). Same layout as an iOS sheet's navigation bar.
// bare: render children straight into the sheet (no header/body/footer wrappers), for
// dialogs that lay out their own sections.
const openStack = [];

export default function Modal({
  title,
  onClose,
  width,
  footer,
  headerLeading,
  headerActions,
  closeButton = false,
  bare = false,
  className = "",
  bodyClassName = "",
  bodyStyle,
  style,
  role = "dialog",
  labelledBy,
  zIndex,
  children,
}) {
  // Escape closes only the topmost open dialog (a notice can sit over Post). The stack
  // entry is pushed once on mount; onClose is read through a ref because callers pass a
  // new arrow every render.
  const closeRef = useRef(onClose);
  closeRef.current = onClose;
  useEffect(() => {
    const token = {};
    openStack.push(token);
    const onKey = (e) => {
      if (e.key === "Escape" && openStack[openStack.length - 1] === token) closeRef.current?.();
    };
    window.addEventListener("keydown", onKey);
    return () => {
      window.removeEventListener("keydown", onKey);
      openStack.splice(openStack.indexOf(token), 1);
    };
  }, []);

  return (
    <div className="modal-overlay" onClick={onClose} style={zIndex ? { zIndex } : undefined}>
      <div
        className={`modal ${className}`.trim()}
        role={role}
        aria-modal="true"
        aria-labelledby={labelledBy}
        style={{ ...(width ? { maxWidth: width } : null), ...style }}
        onClick={(e) => e.stopPropagation()}
      >
        {bare ? children : (
          <>
            {(title != null || headerLeading || headerActions || closeButton) && (
              <div className="modal-header">
                {headerLeading && <div className="modal-header-leading">{headerLeading}</div>}
                {title != null && <h2>{title}</h2>}
                {(headerActions || (closeButton && onClose)) && (
                  <div className="modal-header-actions">
                    {headerActions}
                    {closeButton && onClose && (
                      <button type="button" className="btn btn-plain" aria-label="Close" onClick={onClose}>✕</button>
                    )}
                  </div>
                )}
              </div>
            )}
            <div className={`modal-body ${bodyClassName}`.trim()} style={bodyStyle}>{children}</div>
            {footer && <div className="modal-footer">{footer}</div>}
          </>
        )}
      </div>
    </div>
  );
}

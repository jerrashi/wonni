import Modal from "./ui/Modal";

export function EbayEditingNoticeModal({ isOpen, onClose }) {
  if (!isOpen) return null;

  const handleDismiss = () => {
    localStorage.setItem("hasSeenEbayEditingNotice", "true");
    onClose();
  };

  // Sits over the Post dialog, hence the higher layer. Dismiss only with Got It.
  return (
    <Modal
      title="ℹ️ Managing Your eBay Listing"
      zIndex={10000}
      footer={<button className="btn btn-primary" onClick={handleDismiss}>Got It</button>}
    >
        <p className="text-footnote" style={{ lineHeight: 1.6 }}>
          Your item was successfully posted to eBay via API! Here is how editing works for API-connected listings:
        </p>

        <div style={{ background: "var(--surface)", padding: 14, borderRadius: 8, fontSize: 13, display: "flex", flexDirection: "column", gap: 10 }}>
          <div>
            <strong style={{ color: "var(--accent)" }}>1. Edit in Wonni (Recommended):</strong>
            <div className="text-muted" style={{ marginTop: 2 }}>
              Update title, price, description, or stock right here in Wonni. Edits push to eBay automatically.
            </div>
          </div>

          <div>
            <strong>2. Editing on eBay:</strong>
            <div className="text-muted" style={{ marginTop: 2 }}>
              eBay locks the standard consumer edit page (<em>"Created by external tool"</em>). To edit on eBay, use <a href="https://www.ebay.com/sh/lst/active" target="_blank" rel="noreferrer" style={{ color: "var(--accent)", textDecoration: "underline" }}>eBay Seller Hub</a>.
            </div>
          </div>

          <div>
            <strong>3. Syncing Changes:</strong>
            <div className="text-muted" style={{ marginTop: 2 }}>
              If you change prices or stock in Seller Hub, click <strong>"🔄 Sync from eBay"</strong> on the Product Detail page to pull the edits into Wonni.
            </div>
          </div>
        </div>
    </Modal>
  );
}

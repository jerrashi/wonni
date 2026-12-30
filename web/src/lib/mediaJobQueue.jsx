import { createContext, useCallback, useContext, useRef, useState } from "react";
import { auth, callFunction, uploadImageBlob } from "../firebase";
import { corsImageUrl } from "./media";

// App-wide queue for photo-split and photo-upload jobs. It never writes the product:
// finished photos go to the open product page (`setReceiver`), which stages them with
// its other unsaved edits until Save / Discard. Leaving the page asks first while a job
// runs (ProductDetail's navigation guard).

const MAX_CONCURRENT = 2;

const MediaJobQueueContext = createContext(null);

async function processSplitJob(job) {
  const { productId, imageUrl, splitMethod, lines, boxes } = job;
  const uid = auth.currentUser?.uid;
  let results = [];
  let clientSucceeded = false;

  if (uid) {
    try {
      // Always load a fresh crossOrigin image for pixel access. Reusing an
      // <img> from the editor is unsafe: its canvas may have fallen back to
      // a non-CORS image (tainted), which makes canvas.toBlob() throw.
      const loadCorsImage = (src) =>
        new Promise((res, rej) => {
          const el = new Image();
          el.crossOrigin = "anonymous";
          el.onload = () => res(el);
          el.onerror = rej;
          el.src = corsImageUrl(src);
        });

      let img;
      try {
        img = await loadCorsImage(imageUrl);
      } catch {
        // Some hosts reject CORS preflight — bust the cache to get a fresh
        // response that may carry permissive headers.
        img = await loadCorsImage(
          imageUrl + (imageUrl.includes("?") ? "&" : "?") + "_cb=" + Date.now()
        );
      }

      const W = img.naturalWidth;
      const H = img.naturalHeight;

      if (splitMethod === "horizontal") {
        const boundaries = [0, ...(lines ?? []), 100].map((p) => Math.round((p / 100) * H));
        for (let i = 0; i < boundaries.length - 1; i++) {
          const y0 = boundaries[i];
          const y1 = boundaries[i + 1];
          const sliceH = y1 - y0;
          if (sliceH < 5) continue;

          const offscreen = document.createElement("canvas");
          offscreen.width = W;
          offscreen.height = sliceH;
          offscreen.getContext("2d").drawImage(img, 0, y0, W, sliceH, 0, 0, W, sliceH);

          const blob = await new Promise((res, rej) => {
            offscreen.toBlob((b) => (b ? res(b) : rej(new Error("Canvas blob error"))), "image/jpeg", 0.92);
          });
          const url = await uploadImageBlob(uid, productId, blob, `-split-${i}`);
          results.push({ url, width: W, height: sliceH, kind: "split" });
        }
      } else {
        // 2D bounding boxes (Custom, Grid, AI)
        const boxList = Array.isArray(boxes) ? boxes : [];
        for (let i = 0; i < boxList.length; i++) {
          const [ymin, xmin, ymax, xmax] = boxList[i].box;
          const cropX = Math.round((xmin / 1000) * W);
          const cropY = Math.round((ymin / 1000) * H);
          const cropW = Math.max(1, Math.round(((xmax - xmin) / 1000) * W));
          const cropH = Math.max(1, Math.round(((ymax - ymin) / 1000) * H));

          const offscreen = document.createElement("canvas");
          offscreen.width = cropW;
          offscreen.height = cropH;
          const ctx = offscreen.getContext("2d");
          ctx.drawImage(img, cropX, cropY, cropW, cropH, 0, 0, cropW, cropH);

          const blob = await new Promise((res, rej) => {
            offscreen.toBlob((b) => (b ? res(b) : rej(new Error("Canvas blob error"))), "image/jpeg", 0.92);
          });
          const url = await uploadImageBlob(uid, productId, blob, `-crop-${i}`);
          results.push({ url, width: cropW, height: cropH, kind: "split" });
        }
      }
      clientSucceeded = true;
    } catch (err) {
      console.warn("Client background split failed:", err);
    }
  }

  if (!clientSucceeded || !results.length) {
    const res = await callFunction("splitProductImage")({
      productId,
      imageUrl,
      slicePoints: lines ?? [50],
    });
    results = res?.data?.slices ?? [];
  }

  if (!results.length) {
    throw new Error("Could not split that image — please try again.");
  }

  return results.map((r, i) => ({
    id: `${r.url}-split-${i}`,
    url: r.url,
    sourceUrl: imageUrl,
    width: r.width ?? null,
    height: r.height ?? null,
    kind: "split",
  }));
}

async function processUploadJob(job) {
  const { productId, files } = job;
  const uid = auth.currentUser?.uid;
  if (!uid) throw new Error("You're signed out — please sign back in and try again.");

  const uploaded = [];
  for (let i = 0; i < files.length; i++) {
    const url = await uploadImageBlob(uid, productId, files[i], `-added-${Date.now()}-${i}`);
    uploaded.push({ id: `${url}-added-${i}`, url, sourceUrl: url, kind: "added" });
  }
  return uploaded;
}

export function MediaJobQueueProvider({ children }) {
  const queueRef = useRef([]);
  const activeCountRef = useRef(0);
  const [jobs, setJobs] = useState([]);
  const receiversRef = useRef(new Map()); // productId → (job, newImages) => void

  // Where a product's finished photos go; returns the unregister function.
  const setReceiver = useCallback((productId, receive) => {
    receiversRef.current.set(productId, receive);
    return () => {
      if (receiversRef.current.get(productId) === receive) receiversRef.current.delete(productId);
    };
  }, []);

  const isRunning = (j) => j.status === "queued" || j.status === "processing";

  // Resolves once none of the product's jobs is queued or running.
  async function whenIdle(productId) {
    while (queueRef.current.some((j) => j.productId === productId && isRunning(j))) {
      await new Promise((resolve) => setTimeout(resolve, 200));
    }
  }

  // Discard: the product's running jobs are dropped; their photos go nowhere.
  function cancelRunning(productId) {
    queueRef.current = queueRef.current.filter((j) => !(j.productId === productId && isRunning(j)));
    sync();
  }

  function sync() {
    setJobs([...queueRef.current]);
  }

  function patchJob(id, patch) {
    queueRef.current = queueRef.current.map((j) => (j.id === id ? { ...j, ...patch } : j));
    sync();
  }

  function scheduleAutoDismiss(id) {
    setTimeout(() => {
      queueRef.current = queueRef.current.filter((j) => j.id !== id);
      sync();
    }, 4000);
  }

  async function runNext() {
    if (activeCountRef.current >= MAX_CONCURRENT) return;
    const next = queueRef.current.find((j) => j.status === "queued");
    if (!next) return;

    activeCountRef.current += 1;
    patchJob(next.id, { status: "processing" });
    try {
      const newImages = next.type === "split" ? await processSplitJob(next) : await processUploadJob(next);
      // Cancelled while it ran.
      if (!queueRef.current.some((j) => j.id === next.id)) return;
      const receive = receiversRef.current.get(next.productId);
      if (!receive) throw new Error("Open this listing, then retry.");
      receive(next, newImages);
      patchJob(next.id, { status: "done" });
      scheduleAutoDismiss(next.id);
    } catch (err) {
      patchJob(next.id, { status: "error", error: err?.message ?? "Something went wrong." });
    } finally {
      activeCountRef.current -= 1;
      runNext();
    }
  }

  function enqueue(job) {
    if (job.type === "split") {
      const alreadyActive = queueRef.current.some(
        (j) => j.type === "split" && j.productId === job.productId && j.imageUrl === job.imageUrl
          && (j.status === "queued" || j.status === "processing")
      );
      if (alreadyActive) return null;
    }
    const id = `${job.type}-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`;
    queueRef.current = [...queueRef.current, { ...job, id, status: "queued", error: null, createdAt: Date.now() }];
    sync();
    runNext();
    return id;
  }

  function retry(id) {
    queueRef.current = queueRef.current.map((j) => (j.id === id ? { ...j, status: "queued", error: null } : j));
    sync();
    runNext();
  }

  function dismiss(id) {
    queueRef.current = queueRef.current.filter((j) => j.id !== id);
    sync();
  }

  return (
    <MediaJobQueueContext.Provider value={{ jobs, enqueue, retry, dismiss, setReceiver, whenIdle, cancelRunning }}>
      {children}
    </MediaJobQueueContext.Provider>
  );
}

export function useMediaJobQueue() {
  const ctx = useContext(MediaJobQueueContext);
  if (!ctx) throw new Error("useMediaJobQueue must be used within a MediaJobQueueProvider");
  return ctx;
}

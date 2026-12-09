// One ResizeObserver for every observed element, so a grid of cards costs a
// single observer rather than one per card.

type SizeListener = (size: { width: number; height: number }) => void;

let observer: ResizeObserver | null = null;
const listeners = new WeakMap<Element, SizeListener>();

function sharedObserver(): ResizeObserver | null {
  if (observer || typeof ResizeObserver === "undefined") {
    return observer;
  }
  observer = new ResizeObserver((entries) => {
    for (const entry of entries) {
      const box = entry.borderBoxSize?.[0];
      const width = box ? box.inlineSize : entry.contentRect.width;
      const height = box ? box.blockSize : entry.contentRect.height;
      listeners.get(entry.target)?.({ width, height });
    }
  });
  return observer;
}

/** Calls [listener] with [element]'s border-box size now and on every change. */
export function observeSize(element: Element, listener: SizeListener): () => void {
  const shared = sharedObserver();
  listeners.set(element, listener);
  shared?.observe(element);
  return () => {
    listeners.delete(element);
    shared?.unobserve(element);
  };
}

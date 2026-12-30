import { cleanup, render } from "@testing-library/react";
import type { ReactNode } from "react";
import { afterEach, expect, it, vi } from "vitest";

import { RollingText } from "./roll-switcher";

// jsdom cannot run a width animation, so the test reads where it is headed.
vi.mock("motion/react", async (importOriginal) => ({
  ...(await importOriginal<typeof import("motion/react")>()),
  AnimatePresence: ({ children }: { children: ReactNode }) => children,
  motion: {
    div: ({ animate, children }: { animate?: { width?: number }; children: ReactNode }) => <div data-width={animate?.width}>{children}</div>,
  },
}));

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

it("sizes its slot to the text, not to a dialog still zooming in", () => {
  // A dialog opens at 95%: the box on screen is smaller than the text's.
  vi.spyOn(HTMLElement.prototype, "getBoundingClientRect").mockReturnValue({ width: 95 } as DOMRect);
  vi.spyOn(HTMLElement.prototype, "offsetWidth", "get").mockReturnValue(100);
  vi.stubGlobal(
    "ResizeObserver",
    class {
      observe() {}
      disconnect() {}
    },
  );
  const { container } = render(<RollingText label="Checklist" sizing="incoming" />);
  expect(container.querySelector("[data-width]")?.getAttribute("data-width")).toBe("100");
});

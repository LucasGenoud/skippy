import { cleanup, fireEvent, render, screen } from "@testing-library/react";
import { AnimatePresence, motion } from "motion/react";
import type { ReactNode } from "react";
import { afterEach, describe, expect, it } from "vitest";

import { AllDoneBurst } from "@/components/common/all-done-burst";
import { setLocaleForTests } from "@/lib/i18n";
import { en } from "@/lib/i18n/generated/en";
import { fr } from "@/lib/i18n/generated/fr";

import { PopCheckbox } from "./checklist-row";

afterEach(() => {
  cleanup();
  setLocaleForTests("en", en);
});

// A list opened with its rows already there, as the editor's checklist is.
function OpenedList({ children }: { children: ReactNode }) {
  return (
    <AnimatePresence initial={false}>
      <motion.div key="row">{children}</motion.div>
    </AnimatePresence>
  );
}

describe("tick celebrations under a list that skips its entrance", () => {
  it("throws the checkbox dots from the box rather than placing them at their end", () => {
    const { container } = render(
      <OpenedList>
        <PopCheckbox checked={false} label="Milk" onToggle={() => {}} />
      </OpenedList>,
    );
    fireEvent.click(screen.getByRole("checkbox", { name: "Milk" }));
    const dot = container.querySelector<HTMLElement>("span.pointer-events-none.absolute.inset-0 > span");
    expect(dot).not.toBeNull();
    expect(dot?.style.opacity).toBe("1");
  });

  it("starts the all-done label small and hidden rather than on its last frame", () => {
    const { container } = render(
      <OpenedList>
        <AllDoneBurst />
      </OpenedList>,
    );
    const label = container.querySelector<HTMLElement>("[role=status]");
    expect(label?.style.opacity).toBe("0");
    expect(label?.style.transform).toContain("scale(0.7)");
  });

  it("names the all-done label in the interface's language", () => {
    setLocaleForTests("fr", fr);
    const { container } = render(<AllDoneBurst />);
    // The check icon is a font glyph, so the label is matched within the text.
    const label = container.querySelector("[role=status]")?.textContent ?? "";
    expect(label).toContain("Tout est fait");
    expect(label).not.toContain("All done");
  });
});

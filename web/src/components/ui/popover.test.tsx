import { useEffect, useState } from "react";
import { flushSync } from "react-dom";
import { cleanup, fireEvent, render, screen, waitFor } from "@testing-library/react";
import { afterEach, beforeAll, expect, it } from "vitest";
import { Dialog, DialogContent, DialogTitle } from "./dialog";
import { Popover, PopoverContent, PopoverTrigger } from "./popover";

beforeAll(() => {
  globalThis.ResizeObserver ??= class {
    observe(): void {}
    unobserve(): void {}
    disconnect(): void {}
  };
});

afterEach(() => {
  Object.assign(globalThis, { IS_REACT_ACT_ENVIRONMENT: true });
  cleanup();
});

/** The renders a modal's own effects ask for as it opens, one after another. */
const EFFECT_RENDERS = 3;

/** Radix starts listening for outside presses a task after the popover opens. */
const settle = (): Promise<void> => new Promise((resolve) => setTimeout(resolve, 5));

/**
 * A card that opens a modal, in the app's event order: React's root is the
 * document, so the modal is up before Radix's own document listeners hear the
 * same click.
 */
function Page() {
  const [dialog, setDialog] = useState(false);
  const [, setPass] = useState(-1);
  useEffect(() => {
    const onClick = (event: MouseEvent): void => {
      if ((event.target as Element).id !== "card") {
        return;
      }
      flushSync(() => setDialog(true));
      for (let i = 0; i < EFFECT_RENDERS; i++) {
        flushSync(() => setPass(i));
      }
    };
    document.addEventListener("click", onClick);
    return () => document.removeEventListener("click", onClick);
  }, []);
  return (
    <>
      <Popover>
        <PopoverTrigger>Menu</PopoverTrigger>
        <PopoverContent>Choices</PopoverContent>
      </Popover>
      <button id="card">Card</button>
      <Dialog open={dialog} onOpenChange={setDialog}>
        <DialogContent>
          <DialogTitle>Editor</DialogTitle>
        </DialogContent>
      </Dialog>
    </>
  );
}

it("closes when a click outside it opens a modal", async () => {
  render(<Page />);
  fireEvent.click(screen.getByText("Menu"));
  expect(screen.getByText("Choices")).toBeTruthy();
  await settle();

  // Testing Library would hold every render until the click is over.
  Object.assign(globalThis, { IS_REACT_ACT_ENVIRONMENT: false });
  const card = screen.getByText("Card");
  card.dispatchEvent(new PointerEvent("pointerdown", { bubbles: true, button: 0 }));
  card.dispatchEvent(new MouseEvent("click", { bubbles: true }));
  expect(screen.getByText("Editor")).toBeTruthy();
  await waitFor(() => expect(screen.queryByText("Choices")).toBeNull());
});

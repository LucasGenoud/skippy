import { act, cleanup, fireEvent, render, screen } from "@testing-library/react";
import { afterEach, beforeEach, expect, it, vi } from "vitest";
import { Tooltip, TooltipContent, TooltipTrigger } from "./tooltip";

beforeEach(() => {
  vi.stubGlobal(
    "ResizeObserver",
    class {
      observe() {}
      unobserve() {}
      disconnect() {}
    },
  );
});

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

function mount(): HTMLElement {
  render(
    <Tooltip>
      <TooltipTrigger>Filters</TooltipTrigger>
      <TooltipContent>Search filters</TooltipContent>
    </Tooltip>,
  );
  return screen.getByRole("button", { name: "Filters" });
}

it("shows for someone tabbing to the control", () => {
  const button = mount();
  fireEvent.keyDown(document.body, { key: "Tab" });
  act(() => button.focus());
  expect(screen.getByRole("tooltip")).toBeTruthy();
});

it("stays away when a dialog or a closing menu puts focus there", () => {
  const button = mount();
  // The key that closed the menu; focus then returns to its trigger.
  fireEvent.keyDown(document.body, { key: "Tab" });
  fireEvent.keyDown(document.body, { key: "Escape" });
  act(() => button.focus());
  expect(screen.queryByRole("tooltip")).toBeNull();
});

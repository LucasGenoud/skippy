import { cleanup, fireEvent, render, screen, waitFor } from "@testing-library/react";
import { afterEach, describe, expect, it, vi } from "vitest";

import { MarkdownToolbar } from "./markdown-toolbar";

describe("MarkdownToolbar", () => {
  afterEach(cleanup);

  it("picks a colour from the strip, then closes it", async () => {
    const onTint = vi.fn();
    render(<MarkdownToolbar span="fill" onAction={vi.fn()} onTint={onTint} />);

    fireEvent.click(screen.getByRole("button", { name: "Background color" }));
    fireEvent.click(screen.getByRole("button", { name: "Yellow" }));

    expect(onTint).toHaveBeenCalledExactlyOnceWith("background", "yellow");
    await waitFor(() => expect(screen.queryByRole("button", { name: "Yellow" })).toBeNull());
  });

  it("takes a colour off", () => {
    const onTint = vi.fn();
    render(<MarkdownToolbar span="hug" onAction={vi.fn()} onTint={onTint} />);

    fireEvent.click(screen.getByRole("button", { name: "Text color" }));
    fireEvent.click(screen.getByRole("button", { name: "No color" }));

    expect(onTint).toHaveBeenCalledExactlyOnceWith("text", null);
  });
});

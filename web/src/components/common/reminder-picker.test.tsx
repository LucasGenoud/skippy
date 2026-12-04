import { cleanup, fireEvent, render, screen } from "@testing-library/react";
import { afterEach, describe, expect, it, vi } from "vitest";

import { ReminderPicker } from "./reminder-picker";

afterEach(cleanup);

const HOME = { id: "home", name: "Home", latitude: 46.9, longitude: 7.4, radiusMeters: 150 };
const WORK = { id: "work", name: "Work", latitude: 46.95, longitude: 7.45, radiusMeters: 300 };

describe("ReminderPicker places", () => {
  it("offers no place without saved places", () => {
    render(<ReminderPicker value={null} onChange={vi.fn()} onPlace={vi.fn()} />);
    expect(screen.queryByRole("radio", { name: "At a place" })).toBeNull();
  });

  it("saves a place reminder with its trigger and repeat", async () => {
    const onPlace = vi.fn();
    render(<ReminderPicker value={null} onChange={vi.fn()} places={[HOME, WORK]} onPlace={onPlace} />);
    fireEvent.click(screen.getByRole("radio", { name: "At a place" }));
    // The panes cross-fade; the place pane arrives once the time pane has gone.
    fireEvent.click(await screen.findByRole("radio", { name: "When I leave" }));
    fireEvent.click(screen.getByRole("radio", { name: "Every time" }));
    fireEvent.click(screen.getByText("Work"));
    expect(screen.getByText("Stays on the note and reminds you on every visit.")).toBeTruthy();
    fireEvent.click(screen.getByRole("button", { name: "Save location reminder" }));
    expect(onPlace).toHaveBeenCalledWith({ locationId: "work", trigger: "leave", repeats: true });
  });

  it("opens on the note's place reminder and says what it is", () => {
    const onChange = vi.fn();
    render(
      <ReminderPicker
        value={null}
        onChange={onChange}
        places={[HOME]}
        place={{ noteId: "n", locationId: "home", trigger: "arrive", repeats: false }}
        onPlace={vi.fn()}
      />,
    );
    expect(screen.getByText("Currently when you arrive at Home")).toBeTruthy();
    expect(screen.getByRole("button", { name: "Save location reminder" })).toBeTruthy();
    fireEvent.click(screen.getByRole("button", { name: "Remove reminder" }));
    expect(onChange).toHaveBeenCalledWith(null);
  });
});

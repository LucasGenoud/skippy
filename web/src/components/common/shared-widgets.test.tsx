import { cleanup, fireEvent, render, screen } from "@testing-library/react";
import { afterEach, describe, expect, it, vi } from "vitest";

import { IconGrid } from "./glyph-picker";
import { dayKey, MonthCalendar } from "./month-calendar";
import { PageHeader } from "./page-header";
import { RollingText } from "./roll-switcher";
import { UserAvatar } from "./user-avatar";
import { ViewSwap } from "./view-swap";

afterEach(cleanup);

describe("RollingText", () => {
  it("shows the new label once it changes", () => {
    const { rerender } = render(<RollingText label="March 2026" value={new Date(2026, 2, 1)} />);
    rerender(<RollingText label="April 2026" value={new Date(2026, 3, 1)} />);
    expect(screen.getByText("April 2026")).toBeTruthy();
  });
});

describe("PageHeader", () => {
  it("draws the title and the rolling subtitle", () => {
    render(<PageHeader title="Reminders" subtitle="3 upcoming" />);
    expect(screen.getByRole("heading", { name: "Reminders" })).toBeTruthy();
    expect(screen.getByText("3 upcoming")).toBeTruthy();
  });
});

describe("UserAvatar", () => {
  it("shows the initial, and the picture over it when there is one", () => {
    const { rerender, container } = render(<UserAvatar name="ada" />);
    expect(screen.getByText("A")).toBeTruthy();
    expect(container.querySelector("img")).toBeNull();
    rerender(<UserAvatar name="ada" src="/api/users/1/avatar?v=2" />);
    expect(container.querySelector("img")?.getAttribute("alt")).toBe("ada");
  });
});

describe("ViewSwap", () => {
  it("renders the current view", () => {
    render(
      <ViewSwap viewKey="grid">
        <p>Grid</p>
      </ViewSwap>,
    );
    expect(screen.getByText("Grid")).toBeTruthy();
  });
});

describe("MonthCalendar", () => {
  const now = new Date(2026, 10, 11, 14, 30);

  it("draws six weeks, marks days with dots, and picks a day", () => {
    const onDaySelected = vi.fn();
    render(
      <MonthCalendar
        now={now}
        selectedDay={null}
        onDaySelected={onDaySelected}
        counts={() => new Map([[dayKey(new Date(2026, 10, 20)), 5]])}
        describe={(n) => `${n} reminders`}
        formatDay={(d) => `Nov ${d.getDate()}`}
        weekStart={1}
      />,
    );
    expect(screen.getByText("November 2026")).toBeTruthy();
    const marked = screen.getAllByRole("button", { name: "Nov 20, 5 reminders" })[0];
    expect(marked?.querySelectorAll(".rounded-full.size-\\[5px\\]")).toHaveLength(3);
    // Monday-first: the grid opens on Monday October 26.
    expect(screen.getAllByRole("button", { name: /^Nov \d+, \d+ reminders$/ })).toHaveLength(42);
    fireEvent.click(marked as HTMLElement);
    expect(onDaySelected).toHaveBeenCalledWith(new Date(2026, 10, 20));
  });
});

describe("IconGrid", () => {
  it("offers sixteen cells: default, the common picks, and All icons", () => {
    const onChange = vi.fn();
    render(<IconGrid value="star" onChange={onChange} />);
    expect(screen.getAllByRole("radio")).toHaveLength(15);
    expect(screen.getByRole("button", { name: "All icons" })).toBeTruthy();
    fireEvent.click(screen.getByRole("radio", { name: "Default" }));
    expect(onChange).toHaveBeenCalledWith(null);
  });

  it("keeps an icon picked from the full set in sight", () => {
    render(<IconGrid value="volcano" onChange={() => undefined} />);
    expect(screen.getByRole("radio", { name: "Volcano" }).getAttribute("aria-checked")).toBe("true");
  });
});

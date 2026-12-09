import { type BoardExitKind } from "./board-drag";

export const stageSortId = (id: string): string => `stage:${id}`;
export const exitId = (exit: BoardExitKind): string => `exit:${exit}`;
export const chipId = (key: string): string => `chip:${key}`;

type DragKind = "card" | "stage" | "column" | "exit" | "chip";

export function kindOf(id: string | number | undefined, data?: { type?: unknown }): DragKind | null {
  const type = data?.type;
  if (type === "card" || type === "stage" || type === "column" || type === "exit" || type === "chip") {
    return type;
  }
  if (typeof id !== "string") {
    return null;
  }
  if (id.startsWith("column:")) {
    return "column";
  }
  if (id.startsWith("exit:")) {
    return "exit";
  }
  if (id.startsWith("chip:")) {
    return "chip";
  }
  return null;
}

export const suffix = (id: string): string => id.slice(id.indexOf(":") + 1);

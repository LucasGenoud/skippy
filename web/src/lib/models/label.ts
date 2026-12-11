import { asObject, num, optStr, str, type JsonObject } from "@/lib/util/json";

export interface Label {
  readonly id: string;
  readonly workspaceId: string;
  readonly name: string;
  /** `#RRGGBB`, or null for the theme default. */
  readonly color: string | null;
  /** Key into the curated icon set, or null. */
  readonly icon: string | null;
  readonly position: number;
  /**
   * The one collection the label is offered in, or null for every collection
   * of its workspace (absent reads as null). A note filed elsewhere never
   * carries it.
   */
  readonly collectionId?: string | null;
}

export function parseLabel(json: unknown): Label {
  const map = asObject(json) ?? {};
  return {
    id: str(map.id),
    workspaceId: str(map.workspace_id),
    name: str(map.name),
    color: optStr(map.color),
    icon: optStr(map.icon),
    position: num(map.position),
    collectionId: optStr(map.collection_id),
  };
}

/** Whether a note filed in [collectionId] may carry [label]. */
export function labelFits(label: Label, collectionId: string | null | undefined): boolean {
  return label.collectionId == null || label.collectionId === collectionId;
}

/**
 * A label's new scope on update: one collection, or the whole workspace when
 * `collectionId` is null. Passing no scope leaves the label's as it is.
 */
export interface LabelScope {
  readonly collectionId: string | null;
}

export function labelToJson(label: Label): JsonObject {
  const json: JsonObject = { id: label.id, workspace_id: label.workspaceId, name: label.name };
  if (label.color !== null) {
    json.color = label.color;
  }
  if (label.icon !== null) {
    json.icon = label.icon;
  }
  json.position = label.position;
  if (label.collectionId != null) {
    json.collection_id = label.collectionId;
  }
  return json;
}

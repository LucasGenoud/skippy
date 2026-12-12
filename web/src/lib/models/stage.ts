import { asObject, num, optStr, str, type JsonObject } from "@/lib/util/json";

/** A board column. Independent of labels by design. */
export interface Stage {
  readonly id: string;
  readonly workspaceId: string;
  readonly collectionId: string | null;
  readonly name: string;
  readonly color: string | null;
  readonly position: number;
}

export function parseStage(json: unknown): Stage {
  const map = asObject(json) ?? {};
  return {
    id: str(map.id),
    workspaceId: str(map.workspace_id),
    collectionId: optStr(map.collection_id),
    name: str(map.name),
    color: optStr(map.color),
    position: num(map.position),
  };
}

export function stageToJson(stage: Stage): JsonObject {
  const json: JsonObject = {
    id: stage.id,
    workspace_id: stage.workspaceId,
    collection_id: stage.collectionId,
    name: stage.name,
  };
  if (stage.color !== null) {
    json.color = stage.color;
  }
  json.position = stage.position;
  return json;
}

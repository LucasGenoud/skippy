import { asObject, num, optStr, str, type JsonObject } from "@/lib/util/json";

export interface Attachment {
  readonly id: string;
  readonly mime: string;
  readonly filename: string;
  readonly size: number;
  /** Signed, time-limited path from the server; null for a local one. */
  readonly url: string | null;
  /** Text the server read out of the picture; empty for everything else. */
  readonly ocrText: string;
}

export const isImageAttachment = (a: Attachment): boolean => a.mime.startsWith("image/");
export const isAudioAttachment = (a: Attachment): boolean => a.mime.startsWith("audio/");

export function parseAttachment(json: unknown): Attachment {
  const map = asObject(json) ?? {};
  return {
    id: str(map.id),
    mime: str(map.mime),
    filename: str(map.filename),
    size: Math.trunc(num(map.size)),
    url: optStr(map.url),
    ocrText: str(map.ocr_text),
  };
}

export function attachmentToJson(a: Attachment): JsonObject {
  const json: JsonObject = { id: a.id, mime: a.mime, filename: a.filename, size: a.size };
  if (a.url !== null) {
    json.url = a.url;
  }
  if (a.ocrText) {
    json.ocr_text = a.ocrText;
  }
  return json;
}

import { asObject, str, type JsonObject } from "@/lib/util/json";

export interface UserRef {
  readonly id: string;
  readonly name: string;
  /** Version of the person's profile picture; null (or absent) when they have none. */
  readonly avatar?: number | null;
}

function avatarVersion(value: unknown): number | null {
  return typeof value === "number" && Number.isFinite(value) ? Math.trunc(value) : null;
}

export function parseUserRef(json: unknown): UserRef {
  const map = asObject(json) ?? {};
  // Old caches carried `username`.
  return { id: str(map.id), name: str(map.name, str(map.username)), avatar: avatarVersion(map.avatar) };
}

export function userRefToJson(user: UserRef): JsonObject {
  const json: JsonObject = { id: user.id, name: user.name };
  if (user.avatar != null) {
    json.avatar = user.avatar;
  }
  return json;
}

export interface AuthUser {
  readonly id: string;
  readonly name: string;
  readonly email: string;
  /**
   * False for an account made by single sign-on: it has no password to
   * confirm an email change or a deletion with.
   */
  readonly hasPassword: boolean;
  /** Version of the profile picture; null (or absent) when there is none. */
  readonly avatar?: number | null;
}

export function parseAuthUser(json: unknown): AuthUser {
  const map = asObject(json) ?? {};
  return {
    id: str(map.id),
    name: str(map.name, str(map.username)),
    email: str(map.email),
    // Absent from servers older than single sign-on, and from older caches;
    // every account had a password then.
    hasPassword: map.has_password !== false,
    avatar: avatarVersion(map.avatar),
  };
}

export function authUserToJson(user: AuthUser): JsonObject {
  const json: JsonObject = { id: user.id, name: user.name, email: user.email, has_password: user.hasPassword };
  if (user.avatar != null) {
    json.avatar = user.avatar;
  }
  return json;
}

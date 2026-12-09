/**
 * Client build identifier with the commit count and abbreviated hash, as in
 * Flutter's `util/app_version.dart`. Next.js stamps it into the static export.
 */
export const CLIENT_VERSION = process.env.NEXT_PUBLIC_SKIPPY_CLIENT_VERSION ?? "0.1.0-dev+local";

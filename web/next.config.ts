import { execFileSync } from "node:child_process";
import type { NextConfig } from "next";
import pkg from "./package.json" with { type: "json" };

// Production is a static export the Rust server serves from `WEB_NEXT`, falling
// back to index.html for every unknown path. `next dev` proxies /api to a
// local backend instead, so the dev server needs no CORS.
const isDev = process.env.NODE_ENV === "development";
const devBackend = process.env.SKIPPY_BACKEND ?? "http://localhost:8790";
const basePath = process.env.NEXT_BASE_PATH ?? "";

function clientVersion(): string {
  if (process.env.NEXT_PUBLIC_SKIPPY_CLIENT_VERSION) {
    return process.env.NEXT_PUBLIC_SKIPPY_CLIENT_VERSION;
  }
  try {
    const git = (...args: string[]) => execFileSync("git", args, { encoding: "utf8", stdio: ["ignore", "pipe", "ignore"] }).trim();
    return `${pkg.version}-dev+${git("rev-list", "--count", "HEAD")}.${git("rev-parse", "--short=12", "HEAD")}`;
  } catch {
    return `${pkg.version}-dev+local`;
  }
}

const nextConfig: NextConfig = {
  output: isDev ? undefined : "export",
  trailingSlash: false,
  reactCompiler: true,
  images: { unoptimized: true },
  basePath,
  env: { NEXT_PUBLIC_SKIPPY_CLIENT_VERSION: clientVersion(), NEXT_PUBLIC_BASE_PATH: basePath },
  ...(isDev
    ? {
        async rewrites() {
          return [{ source: "/api/:path*", destination: `${devBackend}/api/:path*` }];
        },
      }
    : {}),
};

export default nextConfig;

// Writes out/sw.js after `next build`: the worker in service-worker/, told
// which files to save and stamped with a hash of them.
import { createHash } from "node:crypto";
import { readdirSync, readFileSync, writeFileSync } from "node:fs";
import path from "node:path";
import { pathToFileURL } from "node:url";

const ROOT = path.resolve(import.meta.dirname, "..");
const OUT = path.join(ROOT, "out");
const TEMPLATE = path.join(ROOT, "service-worker", "worker.js");
const VERSION_LENGTH = 16;

const SHELL_FILES = [
  // Polyfills are for browsers too old to run a service worker.
  /^_next\/static\/(?!chunks\/polyfills-).+\.(js|css|woff2?|ttf|svg|png)$/,
  /^fonts\/(Inter|MaterialIcons)\/.+\.(ttf|woff)$/,
  /^icons\/.+\.png$/,
  /^(logo\.svg|manifest\.webmanifest)$/,
];

/** Whether the app needs [file] to open and move between screens offline. */
export function isShellFile(file) {
  return SHELL_FILES.some((pattern) => pattern.test(file));
}

function build() {
  const assets = readdirSync(OUT, { recursive: true, withFileTypes: true })
    .filter((entry) => entry.isFile())
    .map((entry) => path.relative(OUT, path.join(entry.parentPath, entry.name)).split(path.sep).join("/"))
    .filter(isShellFile)
    .sort();

  const template = readFileSync(TEMPLATE, "utf8");
  const hash = createHash("sha256").update(template);
  for (const file of ["index.html", ...assets]) {
    hash.update(file).update(readFileSync(path.join(OUT, file)));
  }
  const version = hash.digest("hex").slice(0, VERSION_LENGTH);

  const script = template.replace("__VERSION__", version).replace("__ASSETS__", () => JSON.stringify(assets));
  writeFileSync(path.join(OUT, "sw.js"), script);
  console.log(`sw.js: ${assets.length} files saved for offline use, version ${version}`);
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  build();
}

// Writes the web client's message catalogues from the Flutter app's ARB files,
// the one source of truth for the interface's words.
//
//   app/lib/l10n/app_en.arb  ->  web/src/lib/i18n/generated/messages.ts (types)
//                                web/src/lib/i18n/generated/en.ts
//   app/lib/l10n/app_fr.arb  ->  web/src/lib/i18n/generated/fr.ts
//
// Every key becomes a member with the Dart name: a plain message is a string,
// one with placeholders a function taking them in declaration order, exactly
// like `AppLocalizations`. ICU `plural` and `select` (as gen-l10n reads them,
// apostrophes literal) compile to calls into `../plural.ts`.
//
// Run with `npm run l10n` after editing an ARB file.

import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const arbDir = join(here, "..", "..", "app", "lib", "l10n");
const outDir = join(here, "..", "src", "lib", "i18n", "generated");

const TEMPLATE = "en";
const LOCALES = ["en", "fr"];
const NUMERIC_TYPES = new Set(["int", "num", "double"]);

function readArb(locale) {
  return JSON.parse(readFileSync(join(arbDir, `app_${locale}.arb`), "utf8"));
}

// -- ICU parsing ------------------------------------------------------------

// Node shapes: { text }, { arg }, { plural: arg, cases }, { select: arg, cases }.
function parseMessage(source, key) {
  let i = 0;

  function fail(why) {
    throw new Error(`${key}: ${why} at ${i} in ${JSON.stringify(source)}`);
  }

  function parseNodes(insideCase) {
    const nodes = [];
    let text = "";
    while (i < source.length) {
      const c = source[i];
      if (c === "}") {
        if (!insideCase) {
          fail("unbalanced }");
        }
        break;
      }
      if (c === "{") {
        if (text) {
          nodes.push({ text });
          text = "";
        }
        nodes.push(parseArgument());
        continue;
      }
      text += c;
      i++;
    }
    if (text) {
      nodes.push({ text });
    }
    return nodes;
  }

  function readName() {
    const match = /^\s*([A-Za-z_][A-Za-z0-9_]*)\s*/.exec(source.slice(i));
    if (!match) {
      fail("expected a name");
    }
    i += match[0].length;
    return match[1];
  }

  function parseArgument() {
    i++; // {
    const name = readName();
    if (source[i] === "}") {
      i++;
      return { arg: name };
    }
    if (source[i] !== ",") {
      fail("expected , or }");
    }
    i++;
    const kind = readName();
    if (kind !== "plural" && kind !== "select") {
      fail(`unsupported argument type ${kind}`);
    }
    if (source[i] !== ",") {
      fail("expected , after the argument type");
    }
    i++;
    const cases = {};
    for (;;) {
      const match = /^\s*(=\d+|[A-Za-z_][A-Za-z0-9_]*)\s*/.exec(source.slice(i));
      if (!match) {
        break;
      }
      i += match[0].length;
      if (source[i] !== "{") {
        fail("expected { to open a case");
      }
      i++;
      cases[match[1]] = parseNodes(true);
      if (source[i] !== "}") {
        fail("expected } to close a case");
      }
      i++;
    }
    while (source[i] === " ") {
      i++;
    }
    if (source[i] !== "}") {
      fail("expected } to close the argument");
    }
    i++;
    return kind === "plural" ? { plural: name, cases } : { select: name, cases };
  }

  const nodes = parseNodes(false);
  if (i !== source.length) {
    fail("trailing input");
  }
  return nodes;
}

function argumentsOf(nodes, found = []) {
  for (const node of nodes) {
    const name = node.arg ?? node.plural ?? node.select;
    if (name && !found.includes(name)) {
      found.push(name);
    }
    if (node.cases) {
      for (const sub of Object.values(node.cases)) {
        argumentsOf(sub, found);
      }
    }
  }
  return found;
}

function pluralArguments(nodes, found = new Set()) {
  for (const node of nodes) {
    if (node.plural) {
      found.add(node.plural);
    }
    if (node.cases) {
      for (const sub of Object.values(node.cases)) {
        pluralArguments(sub, found);
      }
    }
  }
  return found;
}

// -- code generation --------------------------------------------------------

function emitNodes(nodes, locale) {
  if (nodes.length === 0) {
    return '""';
  }
  const parts = nodes.map((node) => {
    if ("text" in node) {
      return JSON.stringify(node.text);
    }
    if ("arg" in node) {
      return `String(${node.arg})`;
    }
    const cases = Object.entries(node.cases)
      .map(([name, sub]) => `${JSON.stringify(name)}: ${emitNodes(sub, locale)}`)
      .join(", ");
    if ("plural" in node) {
      return `plural(${JSON.stringify(locale)}, ${node.plural}, { ${cases} })`;
    }
    return `select(${node.select}, { ${cases} })`;
  });
  if (parts.length === 1 && parts[0].startsWith('"')) {
    return parts[0];
  }
  return parts.length === 1 ? parts[0] : parts.join(" + ");
}

/** Placeholder names and TS types, in the order Dart's methods take them. */
function signatureOf(key, template) {
  const nodes = parseMessage(template[key], key);
  const declared = template[`@${key}`]?.placeholders ?? {};
  const names = Object.keys(declared);
  for (const name of argumentsOf(nodes)) {
    if (!names.includes(name)) {
      names.push(name);
    }
  }
  const plurals = pluralArguments(nodes);
  return names.map((name) => {
    const type = declared[name]?.type;
    const numeric = NUMERIC_TYPES.has(type) || plurals.has(name);
    return { name, type: numeric ? "number" : "string" };
  });
}

function docComment(text, indent) {
  const clean = text.replaceAll("*/", "* /").replaceAll("\n", " ");
  return `${indent}/** ${clean} */\n`;
}

const HEADER = "// Generated by scripts/sync-l10n.mjs from app/lib/l10n. Do not edit.\n";

function writeTypes(keys, signatures, template) {
  let out = HEADER + "\n/** Every interface string, with the names `AppLocalizations` uses. */\nexport interface Messages {\n";
  for (const key of keys) {
    const description = template[`@${key}`]?.description;
    out += docComment(description ? `${template[key]} (${description})` : template[key], "  ");
    const params = signatures[key];
    if (params.length === 0) {
      out += `  readonly ${key}: string;\n`;
    } else {
      out += `  readonly ${key}: (${params.map((p) => `${p.name}: ${p.type}`).join(", ")}) => string;\n`;
    }
  }
  out += "}\n";
  writeFileSync(join(outDir, "messages.ts"), out);
}

function writeLocale(locale, keys, signatures, arb, template) {
  let usesPlural = false;
  let usesSelect = false;
  let body = "";
  for (const key of keys) {
    let source = arb[key];
    if (typeof source !== "string") {
      console.warn(`sync-l10n: ${locale} lacks ${key}; using ${TEMPLATE}`);
      source = template[key];
    }
    const nodes = parseMessage(source, `${locale}.${key}`);
    const code = emitNodes(nodes, locale);
    usesPlural ||= code.includes("plural(");
    usesSelect ||= code.includes("select(");
    const params = signatures[key];
    if (params.length === 0) {
      body += `  ${key}: ${code},\n`;
    } else {
      // Every declared placeholder is a parameter, used or not.
      const names = params.map((p) => (argumentsOf(nodes).includes(p.name) ? p.name : `_${p.name}`));
      body += `  ${key}: (${names.join(", ")}) => ${code},\n`;
    }
  }
  const helpers = [usesPlural && "plural", usesSelect && "select"].filter(Boolean);
  let out = HEADER + "\n";
  if (helpers.length > 0) {
    out += `import { ${helpers.join(", ")} } from "../plural";\n`;
  }
  out += `import type { Messages } from "./messages";\n\n`;
  out += `export const ${locale}: Messages = {\n${body}};\n`;
  writeFileSync(join(outDir, `${locale}.ts`), out);
}

const template = readArb(TEMPLATE);
const keys = Object.keys(template).filter((key) => !key.startsWith("@"));
const signatures = Object.fromEntries(keys.map((key) => [key, signatureOf(key, template)]));
mkdirSync(outDir, { recursive: true });
writeTypes(keys, signatures, template);
for (const locale of LOCALES) {
  writeLocale(locale, keys, signatures, locale === TEMPLATE ? template : readArb(locale), template);
}
console.log(`sync-l10n: ${keys.length} messages, ${LOCALES.join(", ")}`);

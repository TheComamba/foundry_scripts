// Determines the direct dependencies that update.sh --majors should update beyond their
// semver ranges.
//
// Usage:
//   npm outdated --json | node list_major_updates.mjs <project root> [<pinned package> ...]
//     Prints one line per dependency to update, sorted by name:
//       <dependency field> <specifier style> <package name> <version>
//     e.g. "devDependencies caret eslint 10.15.0". The specifier style is one of
//     exact, caret or tilde, matching how the dependency is currently saved in package.json.
//
// The version is the "latest" reported by npm outdated, which honours min-release-age from
// .npmrc (unlike "npm view"). Only versions newer than the installed one are reported, so a
// dependency that is already ahead of the cooldown is never downgraded.
// Pinned packages (shipped with Foundry) and dependencies with other specifiers (complex
// ranges, tags, git/file/alias specifiers, ...) are skipped; skips are reported on stderr.

import fs from "node:fs";
import path from "node:path";

const DEPENDENCY_FIELDS = [
  "dependencies",
  "devDependencies",
  "optionalDependencies",
];
const VERSION = String.raw`\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?(?:\+[0-9A-Za-z.-]+)?`;
const STYLES = [
  ["exact", new RegExp(`^=?${VERSION}$`)],
  ["caret", new RegExp(`^\\^${VERSION}$`)],
  ["tilde", new RegExp(`^~${VERSION}$`)],
];

function fail(message) {
  console.error(`list_major_updates: ${message}`);
  process.exit(1);
}

// Compares two semver versions; returns a negative number, 0 or a positive number.
// Build metadata is ignored, prerelease identifiers are compared as per semver.
function compareVersions(a, b) {
  const parse = (v) => {
    const match = v.match(/^(\d+)\.(\d+)\.(\d+)(?:-([0-9A-Za-z.-]+))?/);
    return (
      match && {
        core: match.slice(1, 4).map(Number),
        pre: match[4]?.split(".") ?? [],
      }
    );
  };
  const [x, y] = [parse(a), parse(b)];
  if (!x || !y) {
    return NaN;
  }
  for (let i = 0; i < 3; i++) {
    if (x.core[i] !== y.core[i]) {
      return x.core[i] - y.core[i];
    }
  }
  if (!x.pre.length || !y.pre.length) {
    return y.pre.length - x.pre.length;
  }
  for (let i = 0; i < Math.min(x.pre.length, y.pre.length); i++) {
    const [p, q] = [x.pre[i], y.pre[i]];
    if (p === q) {
      continue;
    }
    const [pn, qn] = [/^\d+$/.test(p), /^\d+$/.test(q)];
    if (pn && qn) {
      return Number(p) - Number(q);
    }
    return pn ? -1 : qn ? 1 : p < q ? -1 : 1;
  }
  return x.pre.length - y.pre.length;
}

const [projectRootArg, ...pinned] = process.argv.slice(2);
if (!projectRootArg) {
  fail(
    "Usage: npm outdated --json | node list_major_updates.mjs <project root> [<pinned package> ...]",
  );
}
const pinnedNames = new Set(pinned);

let project;
try {
  project = JSON.parse(
    fs.readFileSync(
      path.join(path.resolve(projectRootArg), "package.json"),
      "utf8",
    ),
  );
} catch (error) {
  fail(`Could not read package.json: ${error.message}`);
}

const input = fs.readFileSync(0, "utf8").trim();
let outdated;
try {
  outdated = input ? JSON.parse(input) : {};
} catch (error) {
  fail(`Could not parse the output of npm outdated --json: ${error.message}`);
}

const updates = [];
for (const [name, info] of Object.entries(outdated)) {
  // npm outdated reports an array if a package is installed in several places (workspaces).
  const entry = Array.isArray(info) ? info[0] : info;
  const field = DEPENDENCY_FIELDS.find((f) => project[f]?.[name] !== undefined);
  if (!field || pinnedNames.has(name)) {
    continue;
  }
  const spec = project[field][name];
  const style = STYLES.find(([, pattern]) => pattern.test(spec))?.[0];
  const latest = entry?.latest;
  // Without an installation, fall back to the version the specifier stands for.
  const current = entry?.current ?? spec.replace(/^[=^~]/, "");
  if (!style) {
    console.error(
      `list_major_updates: Skipping ${name} (specifier '${spec}' is not an exact version or a simple ^/~ range).`,
    );
    continue;
  }
  if (!latest || !(compareVersions(latest, current) > 0)) {
    continue;
  }
  updates.push({ field, style, name, latest });
}

updates.sort((a, b) => (a.name < b.name ? -1 : a.name > b.name ? 1 : 0));
for (const { field, style, name, latest } of updates) {
  console.log(`${field} ${style} ${name} ${latest}`);
}

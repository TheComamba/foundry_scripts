// Reads version information from a local Foundry VTT installation, so that a module
// project can be pinned to the versions Foundry ships with.
//
// Usage:
//   node foundry_pins.mjs packages <project root>
//     Prints one line per dependency of the project that Foundry also ships, sorted by name:
//       <dependency field> <package name> <version>      e.g. "dependencies jquery 3.7.1"
//   node foundry_pins.mjs node <project root>
//     Prints the exact Node.js version to use (the minimum of Foundry's engines.node range).
//
// Configuration:
//   FOUNDRY_LOCAL_INSTALLATION_PATH  (required) Path to a local Foundry installation, e.g.
//       ~/foundryvtt_v14. Either the Electron build root (containing resources/app) or the
//       directory containing Foundry's package.json directly.
//       Read from the environment first, then from <project root>/.env.
//
// Configuration errors (including a missing FOUNDRY_LOCAL_INSTALLATION_PATH) exit with code 1.

import fs from "node:fs";
import os from "node:os";
import path from "node:path";

const DEPENDENCY_FIELDS = ["dependencies", "devDependencies", "optionalDependencies"];

function fail(message) {
    console.error(`foundry_pins: ${message}`);
    process.exit(1);
}

function readJson(file) {
    try {
        return JSON.parse(fs.readFileSync(file, "utf8"));
    } catch {
        return undefined;
    }
}

// Minimal .env parsing (KEY=VALUE, optional "export ", optional quotes, # comments).
// The last assignment wins, as with dotenv.
function readEnvValue(content, key) {
    let value;
    for (const line of content.split(/\r?\n/)) {
        const match = line.match(/^\s*(?:export\s+)?([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*?)\s*$/);
        if (!match || match[1] !== key) {
            continue;
        }
        const raw = match[2];
        const quoted = raw.match(/^(["'])(.*)\1$/);
        value = quoted ? quoted[2] : raw.replace(/\s+#.*$/, "");
    }
    return value || undefined;
}

function getFoundryPath(projectRoot) {
    if (process.env.FOUNDRY_LOCAL_INSTALLATION_PATH) {
        return process.env.FOUNDRY_LOCAL_INSTALLATION_PATH;
    }
    const envFile = path.join(projectRoot, ".env");
    if (fs.existsSync(envFile)) {
        return readEnvValue(fs.readFileSync(envFile, "utf8"), "FOUNDRY_LOCAL_INSTALLATION_PATH");
    }
    return undefined;
}

function expandHome(p) {
    return p === "~" || p.startsWith("~/") ? path.join(os.homedir(), p.slice(1)) : p;
}

function findFoundryApp(foundryPath) {
    for (const candidate of [path.join(foundryPath, "resources", "app"), foundryPath]) {
        const manifest = readJson(path.join(candidate, "package.json"));
        if (manifest?.name === "foundryvtt") {
            return { appDir: candidate, manifest };
        }
    }
    fail(`No Foundry installation found at '${foundryPath}' (looked for resources/app/package.json and package.json).`);
}

function shippedVersion(appDir, lock, name) {
    // The installed package is the ground truth for what Foundry ships.
    const installed = readJson(path.join(appDir, "node_modules", name, "package.json"));
    if (installed?.version) {
        return installed.version;
    }
    return lock?.packages?.[`node_modules/${name}`]?.version;
}

function printPackagePins(projectRoot, appDir, manifest) {
    const project = readJson(path.join(projectRoot, "package.json"));
    if (!project) {
        fail(`Could not read ${path.join(projectRoot, "package.json")}.`);
    }
    const lock = readJson(path.join(appDir, "package-lock.json"));
    const foundryDeps = new Set(Object.keys(manifest.dependencies ?? {}));

    const pins = [];
    for (const field of DEPENDENCY_FIELDS) {
        for (const name of Object.keys(project[field] ?? {})) {
            if (!foundryDeps.has(name)) {
                continue;
            }
            const version = shippedVersion(appDir, lock, name);
            if (!version || !/^\d+\.\d+\.\d+/.test(version)) {
                fail(`Could not determine the version of '${name}' shipped with Foundry.`);
            }
            pins.push({ field, name, version });
        }
    }

    pins.sort((a, b) => (a.name < b.name ? -1 : a.name > b.name ? 1 : 0));
    for (const { field, name, version } of pins) {
        console.log(`${field} ${name} ${version}`);
    }
}

function printNodeVersion(manifest) {
    const range = manifest.engines?.node ?? "";
    const minimum = range.match(/>=\s*v?(\d+\.\d+\.\d+)/);
    if (!minimum) {
        fail(`Could not determine an exact Node.js version from Foundry's engines.node '${range}'.`);
    }
    console.log(minimum[1]);
}

const [mode, projectRootArg] = process.argv.slice(2);
if (mode !== "packages" && mode !== "node") {
    fail("Usage: node foundry_pins.mjs <packages|node> [project root]");
}
const projectRoot = path.resolve(projectRootArg ?? process.cwd());

const rawFoundryPath = getFoundryPath(projectRoot);
if (!rawFoundryPath) {
    fail("FOUNDRY_LOCAL_INSTALLATION_PATH is not set (neither in the environment nor in .env). " +
        "Set it to your local Foundry installation, e.g. add FOUNDRY_LOCAL_INSTALLATION_PATH=~/foundryvtt_v14 to .env.");
}
const { appDir, manifest } = findFoundryApp(path.resolve(projectRoot, expandHome(rawFoundryPath)));
console.error(`foundry_pins: Using Foundry ${manifest.version} at ${appDir}`);

if (mode === "packages") {
    printPackagePins(projectRoot, appDir, manifest);
} else {
    printNodeVersion(manifest);
}

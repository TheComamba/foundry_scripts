#!/bin/bash
# Sourced by setup.sh and update.sh (nvm must already be loaded, cwd must be the repo root).
#
# Pins the Node.js version of the project to the one Foundry requires, by writing it to
# .nvmrc in the repo root (commit that file). The local Foundry installation is configured via
# FOUNDRY_LOCAL_INSTALLATION_PATH (environment or .env in the repo root); it is required.
# Then installs/activates that version and makes sure its npm supports the release-age
# cooldown (min-release-age in .npmrc).

FOUNDRY_SCRIPTS_DIR="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"

# First npm version that knows min-release-age. Older versions silently ignore the unknown
# key in .npmrc, which would switch the cooldown off without any warning.
MIN_NPM_VERSION="11.10.0"

# Any node will do to read Foundry's metadata.
if ! command -v node &> /dev/null; then
    nvm install --lts
fi

# Fails (and thereby aborts the calling script) if the Foundry installation is not configured.
FOUNDRY_NODE_VERSION="$(node "$FOUNDRY_SCRIPTS_DIR/foundry_pins.mjs" node "$PWD")"
echo "$FOUNDRY_NODE_VERSION" > .nvmrc

echo "Using Node.js $FOUNDRY_NODE_VERSION (required by Foundry, pinned in .nvmrc)"
# Reads .nvmrc; installs the version if missing and activates it.
nvm install

NPM_VERSION="$(npm --version)"
if ! node -e '
    const parse = (v) => v.split("-")[0].split(".").map(Number);
    const [a, b] = [parse(process.argv[1]), parse(process.argv[2])];
    for (let i = 0; i < 3; i++) {
        if (a[i] !== b[i]) process.exit(a[i] > b[i] ? 0 : 1);
    }
' "$NPM_VERSION" "$MIN_NPM_VERSION"; then
    echo "ERROR: npm $NPM_VERSION does not support min-release-age (needs npm >= $MIN_NPM_VERSION)." >&2
    echo "Without it the dependency cooldown in .npmrc is silently ignored." >&2
    echo "Upgrade npm for this Node.js version, e.g.: npm install -g npm@^$MIN_NPM_VERSION" >&2
    return 1
fi
echo "Using npm $NPM_VERSION (supports min-release-age)"

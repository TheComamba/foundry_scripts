#!/bin/bash
# Sourced by setup.sh and update.sh (nvm must already be loaded, cwd must be the repo root).
#
# Pins the Node.js version of the project to the one Foundry requires, by writing it to
# .nvmrc in the repo root (commit that file). The local Foundry installation is configured via
# FOUNDRY_LOCAL_INSTALLATION_PATH (environment or .env in the repo root); it is required.
# Then installs/activates that version and makes sure pnpm is available for it.

FOUNDRY_SCRIPTS_DIR="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"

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

if ! command -v pnpm &> /dev/null; then
    echo "pnpm is not installed for this Node.js version. Installing..."
    npm install -g pnpm@latest-11
fi

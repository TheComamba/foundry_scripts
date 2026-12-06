#!/bin/bash

set -e

# Change to git root directory
cd "$(git rev-parse --show-toplevel)"

# Create symbolic link for .npmrc
ln -sf foundry_scripts/.npmrc .npmrc

# Remove leftovers from pnpm (the symlinked pnpm-workspace.yaml no longer exists)
if [ -L pnpm-workspace.yaml ]; then
    rm pnpm-workspace.yaml
fi
# npm cannot install over pnpm's node_modules layout
. foundry_scripts/remove_pnpm_node_modules.sh

if ! command -v curl &> /dev/null; then
    echo "curl is not installed. Installing..."
    sudo apt-get update
    sudo apt-get install -y curl
fi

# Load an installed nvm first: "command -v nvm" alone fails in a non-interactive shell even when
# nvm is installed, so only install it if loading fails.
if ! . foundry_scripts/load_nvm.sh; then
    echo "Installing nvm into $NVM_DIR..."
    # The installer refuses an NVM_DIR (exported by load_nvm.sh) that does not exist yet.
    mkdir -p "$NVM_DIR"
    # Pinned to an exact release; bump by hand (https://github.com/nvm-sh/nvm/releases).
    curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.41.0/install.sh | bash
    # shellcheck source=/dev/null
    . "$NVM_DIR/nvm.sh"
fi

# Install and activate the Node.js version Foundry requires, and check its npm
. foundry_scripts/use_foundry_node.sh

echo "Ensuring dependencies..."
if [ -f package-lock.json ]; then
    npm ci
else
    npm install
fi

# Code quality tooling (used by format.sh and lint.sh)
ln -sf foundry_scripts/.prettierrc.json .prettierrc.json
if [ ! -e eslint.config.mjs ]; then
    cat > eslint.config.mjs << 'EOF'
import foundryConfig from "./foundry_scripts/eslint.config.mjs";

export default [...foundryConfig];
EOF
fi

has_dependency() {
    node -e '
        const pkg = require("./package.json");
        const fields = ["dependencies", "devDependencies", "optionalDependencies"];
        process.exit(fields.some((f) => pkg[f]?.[process.argv[1]]) ? 0 : 1);
    ' "$1"
}
# Prettier recommends an exact version, as formatting may change between releases.
if ! has_dependency prettier; then
    npm install --save-dev --save-exact prettier
fi
MISSING_LINT_PACKAGES=()
for PACKAGE in eslint @eslint/js globals; do
    has_dependency "$PACKAGE" || MISSING_LINT_PACKAGES+=("$PACKAGE")
done
if [ ${#MISSING_LINT_PACKAGES[@]} -gt 0 ]; then
    npm install --save-dev "${MISSING_LINT_PACKAGES[@]}"
fi

echo Setup finished. You probably need to call
echo . ~/.bashrc
echo to refresh your current terminal.

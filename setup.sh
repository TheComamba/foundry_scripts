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

if ! command -v curl &> /dev/null; then
    echo "curl is not installed. Installing..."
    sudo apt-get update
    sudo apt-get install -y curl
fi

if ! command -v nvm &> /dev/null; then
    echo "nvm is not installed. Installing..."
    curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.38.0/install.sh | bash
    export NVM_DIR="$HOME/.nvm"
    [ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
fi

# Install and activate the Node.js version Foundry requires, and check its npm
. foundry_scripts/use_foundry_node.sh

echo "Ensuring dependencies..."
if [ -f package-lock.json ]; then
    npm ci
else
    npm install
fi

echo Setup finished. You probably need to call
echo . ~/.bashrc
echo to refresh your current terminal.

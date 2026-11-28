#!/bin/bash
# Sourced by format.sh and lint.sh (cwd must be the repo root).
#
# Makes sure the Node.js version pinned in .nvmrc (written by setup.sh/update.sh) is the one on
# PATH, so that tools from node_modules/.bin run on it instead of whatever version the calling
# shell happens to have active. Does not install anything; fails if the version is missing.

if [ ! -f .nvmrc ]; then
    echo "No .nvmrc found. Run foundry_scripts/setup.sh first." >&2
    return 1
fi

PINNED_NODE_VERSION="$(tr -d '[:space:]' < .nvmrc)"
PINNED_NODE_VERSION="v${PINNED_NODE_VERSION#v}"

if [ "$(node --version 2> /dev/null)" != "$PINNED_NODE_VERSION" ]; then
    if ! command -v nvm &> /dev/null; then
        export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
        # shellcheck source=/dev/null
        [ -s "$NVM_DIR/nvm.sh" ] && . "$NVM_DIR/nvm.sh"
    fi
    if ! command -v nvm &> /dev/null; then
        echo "Node.js $PINNED_NODE_VERSION (pinned in .nvmrc) is not active and nvm is not available." >&2
        echo "Run foundry_scripts/setup.sh." >&2
        return 1
    fi
    if ! nvm use --silent "$PINNED_NODE_VERSION" > /dev/null; then
        echo "Node.js $PINNED_NODE_VERSION (pinned in .nvmrc) is not installed. Run foundry_scripts/setup.sh." >&2
        return 1
    fi
fi

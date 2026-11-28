#!/bin/bash
# Lints the project's JavaScript with ESLint (configured by eslint.config.mjs, created by setup.sh).
#
# Usage: lint.sh [--fix]
#   --fix  Apply automatic fixes where possible.

set -e

# Change to git root directory
cd "$(git rev-parse --show-toplevel)"

FOUNDRY_SCRIPTS_DIR="$(dirname "$(readlink -f "$0")")"

# Run ESLint on the pinned Node.js version (it needs a newer one than many shells default to)
. "$FOUNDRY_SCRIPTS_DIR/activate_project_node.sh"

if [ ! -x node_modules/.bin/eslint ]; then
    echo "ESLint is not installed. Run foundry_scripts/setup.sh (or npm ci)." >&2
    exit 1
fi

ARGS=(--max-warnings 0 --no-warn-ignored)
if [ "$1" = "--fix" ]; then
    ARGS+=(--fix)
fi

"$FOUNDRY_SCRIPTS_DIR/list_project_files.sh" '\.(js|mjs|cjs)$' |
    xargs -0 --no-run-if-empty node_modules/.bin/eslint "${ARGS[@]}"

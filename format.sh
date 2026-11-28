#!/bin/bash
# Formats the project with Prettier (configured by .prettierrc.json, symlinked by setup.sh).
#
# Usage: format.sh [--check]
#   --check  Only report unformatted files and fail if there are any (for CI).

set -e

# Change to git root directory
cd "$(git rev-parse --show-toplevel)"

FOUNDRY_SCRIPTS_DIR="$(dirname "$(readlink -f "$0")")"

# Run Prettier on the pinned Node.js version
. "$FOUNDRY_SCRIPTS_DIR/activate_project_node.sh"

if [ ! -x node_modules/.bin/prettier ]; then
    echo "Prettier is not installed. Run foundry_scripts/setup.sh (or npm ci)." >&2
    exit 1
fi

if [ "$1" = "--check" ]; then
    MODE=--check
else
    MODE=--write
fi

# Handlebars templates are skipped: Prettier's Glimmer parser rejects blocks inside tags, such
# as <option {{#if selected}}selected{{/if}}>, which are idiomatic in Foundry templates.
"$FOUNDRY_SCRIPTS_DIR/list_project_files.sh" . '\.(hbs|handlebars)$' |
    xargs -0 --no-run-if-empty node_modules/.bin/prettier "$MODE" --ignore-unknown

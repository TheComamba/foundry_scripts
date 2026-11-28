#!/bin/bash
# Searches the project files (see list_project_files.sh) for TODOs. Lockfiles, ignored files,
# submodules and this script itself are skipped. Only "todo" as a whole word counts (any case),
# so mentions like "list_todos.sh" or "Check for TODOs" are not flagged.

set -e

SCRIPT_DIR=$(dirname "$(readlink -f "$0")")

# Change to git root directory
cd "$(git rev-parse --show-toplevel)"

MATCHES=$("$SCRIPT_DIR/list_project_files.sh" . '(^|/)list_todos\.sh$' |
    xargs -0 -r grep -inIHw -B 3 -A 3 todo -- || true)

if [ -n "$MATCHES" ]; then
    echo "$MATCHES"
    echo
    echo "TODOs found!"
    exit 1
else
    echo "No TODOs found."
fi

#!/bin/bash
# Prints the files of the project (NUL-separated) that code quality tools should look at:
# everything git tracks plus untracked files that are not ignored. Submodules (including
# foundry_scripts itself) are skipped, as are symlinks (e.g. .npmrc pointing into
# foundry_scripts), deleted files and lockfiles.
#
# Usage: list_project_files.sh [include regex] [exclude regex]
#   Both are extended regexes matched against the path relative to the repo root.

set -e

# Change to git root directory
cd "$(git rev-parse --show-toplevel)"

INCLUDE="${1:-.}"
EXCLUDE="${2:-}"

git ls-files -z --cached --others --exclude-standard --deduplicate |
    while IFS= read -r -d '' FILE; do
        # Submodules show up as directories, deleted files do not exist.
        if [ ! -f "$FILE" ] || [ -L "$FILE" ]; then
            continue
        fi
        case "$(basename "$FILE")" in
            package-lock.json | pnpm-lock.yaml | yarn.lock) continue ;;
        esac
        [[ "$FILE" =~ $INCLUDE ]] || continue
        if [ -n "$EXCLUDE" ] && [[ "$FILE" =~ $EXCLUDE ]]; then
            continue
        fi
        printf '%s\0' "$FILE"
    done

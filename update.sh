#!/bin/bash
#
# Usage: foundry_scripts/update.sh [--majors]
#
# Updates the npm dependencies within their semver ranges, pins the packages shipped with
# Foundry to Foundry's versions and updates the git submodules. All npm updates respect the
# min-release-age cooldown from .npmrc.
#
# Options:
#   --majors  Additionally update every direct dependency (dependencies, devDependencies,
#             optionalDependencies) to the newest version old enough for min-release-age,
#             even across major versions. Packages shipped with Foundry are never touched by
#             this. Exact versions stay exact, ^/~ ranges keep their prefix; dependencies with
#             other specifiers (complex ranges, tags, git/file URLs, ...) are skipped.

set -e

MAJORS=false
for ARG in "$@"; do
    case "$ARG" in
        --majors) MAJORS=true ;;
        -h|--help)
            sed -n '2,/^$/s/^# \{0,1\}//p' "$0"
            exit 0
            ;;
        *)
            echo "Unknown argument: $ARG (usage: $0 [--majors])" >&2
            exit 1
            ;;
    esac
done

# Change to git root directory
cd "$(git rev-parse --show-toplevel)"

# detect real user/home (handles running under sudo)
if [ -n "$SUDO_USER" ]; then
    TARGET_USER="$SUDO_USER"
    TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
else
    TARGET_USER="$(whoami)"
    TARGET_HOME="$HOME"
fi

# Make nvm available in the shell (use the target user's home)
export NVM_DIR="${NVM_DIR:-$([ -z "${XDG_CONFIG_HOME-}" ] && printf %s "${TARGET_HOME}/.nvm" || printf %s "${XDG_CONFIG_HOME}/nvm")}"

echo "Running as: $TARGET_USER (HOME=$TARGET_HOME)"
echo "Using NVM_DIR: $NVM_DIR"

# try to source nvm from common locations
if [ -s "$NVM_DIR/nvm.sh" ]; then
    # shellcheck disable=SC1090
    . "$NVM_DIR/nvm.sh"
elif [ -s "/usr/local/opt/nvm/nvm.sh" ]; then
    . "/usr/local/opt/nvm/nvm.sh"
elif [ -s "$TARGET_HOME/.nvm/nvm.sh" ]; then
    . "$TARGET_HOME/.nvm/nvm.sh"
elif [ -s "$TARGET_HOME/.bashrc" ]; then
    # some installs source nvm from bashrc
    # shellcheck disable=SC1090
    . "$TARGET_HOME/.bashrc"
else
    echo "nvm not found. Ensure nvm is installed or run the script as your user (avoid sudo)." >&2
    exit 1
fi

# verify nvm loaded
if ! command -v nvm >/dev/null 2>&1; then
    echo "nvm loaded but not available in this shell." >&2
    exit 1
fi

# Use the Node.js version Foundry requires (pinned in .nvmrc)
. "$(dirname "$(readlink -f "$0")")/use_foundry_node.sh"

# Determine packages that are shipped with Foundry and pin them to Foundry's versions.
# Configure the Foundry installation via FOUNDRY_LOCAL_INSTALLATION_PATH (environment or .env in the repo root).
PINS="$(node "$FOUNDRY_SCRIPTS_DIR/foundry_pins.mjs" packages "$PWD")"

PROD_PINS=()
DEV_PINS=()
OPTIONAL_PINS=()
PINNED_NAMES=()
while read -r FIELD NAME VERSION; do
    [ -z "$NAME" ] && continue
    echo "Pinning $NAME to $VERSION (shipped with Foundry)"
    PINNED_NAMES+=("$NAME")
    case "$FIELD" in
        dependencies) PROD_PINS+=("$NAME@$VERSION") ;;
        devDependencies) DEV_PINS+=("$NAME@$VERSION") ;;
        optionalDependencies) OPTIONAL_PINS+=("$NAME@$VERSION") ;;
    esac
done <<< "$PINS"

# Update npm packages within their semver ranges (respects min-release-age from .npmrc).
# Packages shipped with Foundry are pinned to exact versions, so this leaves them alone once
# pinned; the pins below are (re)applied afterwards in any case.
npm update --save

if [ "$MAJORS" = true ]; then
    # Update beyond the semver ranges. npm outdated honours min-release-age (npm view does not),
    # so its "latest" is the newest version that is old enough; it is installed as an exact
    # version, saved in the dependency's current specifier style. Packages are installed in
    # batches per dependency field and specifier style, so that interdependent packages (e.g.
    # eslint and @eslint/js) can move to a new major together.
    OUTDATED_JSON="$(npm outdated --json || true)"
    MAJOR_UPDATES="$(node "$FOUNDRY_SCRIPTS_DIR/list_major_updates.mjs" "$PWD" "${PINNED_NAMES[@]}" <<< "$OUTDATED_JSON")"
    declare -A MAJOR_BATCHES=()
    while read -r FIELD STYLE NAME VERSION; do
        [ -z "$NAME" ] && continue
        echo "Updating $NAME to $VERSION (--majors)"
        MAJOR_BATCHES["$FIELD $STYLE"]+=" $NAME@$VERSION"
    done <<< "$MAJOR_UPDATES"
    for BATCH in "${!MAJOR_BATCHES[@]}"; do
        read -r FIELD STYLE <<< "$BATCH"
        case "$FIELD" in
            dependencies) SAVE_FIELD=--save-prod ;;
            devDependencies) SAVE_FIELD=--save-dev ;;
            optionalDependencies) SAVE_FIELD=--save-optional ;;
        esac
        case "$STYLE" in
            exact) SAVE_STYLE=--save-exact ;;
            caret) SAVE_STYLE=--save-prefix=^ ;;
            tilde) SAVE_STYLE=--save-prefix=~ ;;
        esac
        # Package specs never contain whitespace, so word splitting is intended here.
        # shellcheck disable=SC2086
        npm install "$SAVE_FIELD" "$SAVE_STYLE" ${MAJOR_BATCHES[$BATCH]}
    done
fi

# Apply the pins
if [ ${#PROD_PINS[@]} -gt 0 ]; then
    npm install --save-exact --save-prod "${PROD_PINS[@]}"
fi
if [ ${#DEV_PINS[@]} -gt 0 ]; then
    npm install --save-exact --save-dev "${DEV_PINS[@]}"
fi
if [ ${#OPTIONAL_PINS[@]} -gt 0 ]; then
    npm install --save-exact --save-optional "${OPTIONAL_PINS[@]}"
fi

# List available updates outside the semver ranges (e.g. majors) for a deliberate decision
npm outdated || true

# Update git submodule (this is the last step, in order not to interfere with the script that is currently being executed.)
git submodule update --remote

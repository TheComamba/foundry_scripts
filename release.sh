#!/bin/bash

set -e

# Change to git root directory
cd "$(git rev-parse --show-toplevel)"

VENV_DIR="foundry_scripts/venv"

activate_venv() {
    if [ -f "$VENV_DIR/bin/activate" ]; then
        source "$VENV_DIR/bin/activate"
    else
        source "$VENV_DIR/Scripts/activate"
    fi
}

# A venv breaks when the system Python it was created with is upgraded
# (e.g. 3.11 -> 3.13 on a Debian release upgrade): pip is then no longer found.
if [ -d "$VENV_DIR" ]; then
    activate_venv
    if ! python3 -m pip --version > /dev/null 2>&1; then
        echo "The Python venv in $VENV_DIR is broken, probably by a Python upgrade. Recreating it."
        deactivate
        rm -rf "$VENV_DIR"
    fi
fi
if [ ! -d "$VENV_DIR" ]; then
    python3 -m venv "$VENV_DIR"
    activate_venv
fi
python3 -m pip install python-dotenv > /dev/null
python3 -m pip install requests > /dev/null

if [ "$1" = "--release" ]; then
    python3 foundry_scripts/release.py --dry_run False
else
    python3 foundry_scripts/release.py
    echo "Dry run. Use argument --release to actually release."
fi

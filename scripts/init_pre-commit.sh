#!/bin/sh
set -eu

PROJECT_PATH="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$PROJECT_PATH"
if [ ! -x .venv/bin/pre-commit ]; then
    echo "Install development dependencies with REQ=dev ./scripts/venv.sh first." >&2
    exit 1
fi
.venv/bin/pre-commit install --install-hooks

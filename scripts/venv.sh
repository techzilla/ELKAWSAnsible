#!/bin/sh
# Run from the project root; source to retain activation in the current shell.

bootstrap_venv() {
    if [ ! -f ansible.cfg ] || [ ! -f requirements.txt ]; then
        echo "Run this script from the project root." >&2
        return 1
    fi

    case "${REQ:-}" in
        ""|dev) ;;
        *) echo "REQ must be empty or dev." >&2; return 1 ;;
    esac

    if [ ! -x .venv/bin/python ]; then
        "${PYTHON:-python3}" -m venv .venv || return 1
    fi

    .venv/bin/python -c 'import sys; sys.exit(not ((3, 12) <= sys.version_info[:2] <= (3, 14)))' || {
        echo "Python 3.12–3.14 is required; recreate .venv with a supported interpreter." >&2
        return 1
    }

    # shellcheck disable=SC1091
    . .venv/bin/activate || return 1
    if [ "${REQ:-}" = dev ]; then
        python -m pip install -r requirements-dev.txt || return 1
    else
        python -m pip install -r requirements.txt || return 1
    fi
}

bootstrap_venv || { return 1 2>/dev/null || exit 1; }

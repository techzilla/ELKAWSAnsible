#!/bin/sh
set -eu

PROJECT_PATH="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$PROJECT_PATH"
GALAXY="$PROJECT_PATH/.venv/bin/ansible-galaxy"
PYTHON="$PROJECT_PATH/.venv/bin/python"

if [ ! -x "$GALAXY" ]; then
    echo "Initialize the virtual environment with scripts/venv.sh first." >&2
    exit 1
fi

case "${1:-}" in
    "") set -- ;;
    -f|--force) set -- --force ;;
    *) echo "Usage: $0 [-f|--force]" >&2; exit 1 ;;
esac

"$GALAXY" collection install -r collections/requirements.yml -p collections "$@"

# Skip an intentionally empty external role manifest; errors are not ignored.
ROLE_COUNT=$("$PYTHON" -c 'import yaml; roles = yaml.safe_load(open("roles/requirements.yml")); assert isinstance(roles, list), "Role requirements must be a list"; print(len(roles))')
if [ "$ROLE_COUNT" -gt 0 ]; then
    "$GALAXY" role install -r roles/requirements.yml -p ansible_roles "$@"
fi

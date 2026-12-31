#!/bin/sh
set -eu

PROJECT_PATH="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$PROJECT_PATH"
if [ ! -x .venv/bin/ansible-playbook ]; then
    echo "Initialize the virtual environment with scripts/venv.sh first." >&2
    exit 1
fi
case "${1:-}" in
    ""|--syntax-only) ;;
    *) echo "Usage: $0 [--syntax-only]" >&2; exit 1 ;;
esac
PATH="$PROJECT_PATH/.venv/bin:$PATH"
export PATH

for script in scripts/*.sh; do
    sh -n "$script"
done
TEMP_INVENTORY="$(mktemp -d)"
trap 'rm -rf "$TEMP_INVENTORY"' EXIT HUP INT TERM
cp inventory/example/hosts.yml.example "$TEMP_INVENTORY/hosts.yml"
python scripts/check_templates.py
ansible-inventory -i "$TEMP_INVENTORY/hosts.yml" --graph
ansible-playbook -i inventory/localhost.yml --syntax-check playbooks/test.yml
ansible-playbook -i inventory/localhost.yml --syntax-check playbooks/provision.yml
ansible-playbook -i "$TEMP_INVENTORY/hosts.yml" --syntax-check playbooks/deploy.yml
ansible-playbook -i "$TEMP_INVENTORY/hosts.yml" --syntax-check playbooks/configure.yml
if [ -x .venv/bin/ansible-lint ]; then
    ansible-lint --offline playbooks/*.yml roles/
fi
if [ "${1:-}" != --syntax-only ]; then
    ansible-playbook -i inventory/localhost.yml playbooks/test.yml
fi

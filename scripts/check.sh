#!/bin/sh
set -eu

PROJECT_PATH="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$PROJECT_PATH"
if [ ! -x .venv/bin/ansible-playbook ]; then
    echo "Initialize the virtual environment with scripts/venv.sh first." >&2
    exit 1
fi

for script in scripts/*.sh; do
    sh -n "$script"
done
.venv/bin/ansible-inventory -i inventory/localhost.yml --graph
.venv/bin/ansible-playbook -i inventory/localhost.yml --syntax-check playbooks/test.yml
.venv/bin/ansible-playbook -i inventory/localhost.yml playbooks/test.yml
if [ -x .venv/bin/ansible-lint ]; then
    .venv/bin/ansible-lint --offline playbooks/test.yml
fi

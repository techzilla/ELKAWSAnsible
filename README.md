# ELKAWSAnsible

Ansible project for deploying and managing the Elastic Stack on AWS EC2.
The project uses the layout and tooling conventions from
[ansible-skel](https://github.com/techzilla/ansible-skel).

## Scope

The initial deployment is a single-tenant environment: three distinct Linux
EC2 instances, one each for Elasticsearch, Logstash and Kibana. Infrastructure
will be provisioned with the `amazon.aws` Ansible collection; no Terraform,
Kubernetes or ECE is required.

| Component | Initial sizing | Storage |
| --- | --- | --- |
| Elasticsearch | `r7g.large` (16 GiB RAM) | 30 GiB root; 120 GiB gp3 data |
| Logstash | `t4g.medium` (4 GiB RAM) | 30 GiB root; queue storage TBD |
| Kibana | `t4g.medium` (4 GiB RAM) | 30 GiB root |
| Frozen searchable snapshots | S3 Intelligent-Tiering | Initial planning target: 1 TB |

These are planning defaults for a light workload, not performance guarantees.
The 120 GiB Elasticsearch data volume includes a 20 GiB shared frozen cache;
disk watermarks reduce usable hot capacity below the nominal remaining 100 GiB.
Elasticsearch will use a single node for hot, content and frozen data. S3
capacity is a planning target, not a provisioned quota.

### Architecture constraints

- Instances are separate and the initial design is not highly available.
- The initial instance types assume Arm64-compatible Linux, Elastic packages
  and Logstash plugins; sizing and AMIs will be confirmed during development.
- Use private networking, security groups, IAM instance profiles and an S3
  gateway endpoint. Do not expose Elasticsearch to the internet.
- Frozen snapshots require an Elastic Enterprise entitlement; use
  S3 Intelligent-Tiering with only its instantaneous access tiers. Never use
  S3 object expiration or asynchronous archive tiers for a live repository.
- Keep credentials, private keys and environment-specific inventory out of Git.
- The initial baseline does not create AWS resources, install Elastic or
  configure ILM. These are subsequent implementation stages.

## Controller setup

Linux, WSL or macOS with Python 3.12–3.14, Git and access to PyPI and Galaxy.
Run commands from the repository root.

```sh
# Install controller dependencies, including optional development tools.
REQ=dev . ./scripts/venv.sh
./scripts/init_requirements.sh
./scripts/init_pre-commit.sh
./scripts/init_vscode.sh  # optional
```

For a non-development controller, omit `REQ=dev`. The scripts use a
repository-local virtual environment and install collections into
`collections/ansible_collections`. External roles, if added, install into
`ansible_roles/`; project-owned roles live under `roles/`. Re-run setup after
updating requirements. For AWS credentials, use your approved AWS profile,
SSO session or assumed IAM role; do not put keys in inventory.

## Validate the foundation

```sh
./scripts/check.sh
```

This runs the playbook syntax check and a local smoke test without contacting AWS
or changing infrastructure.

## Inventory

The default inventory contains only the local controller. See
[inventory/README.md](inventory/README.md) for example static and EC2 dynamic
inventories and the intended host groups. Always provide the target inventory
explicitly for future deployment plays.

## Repository layout

| Path | Purpose |
| --- | --- |
| `inventory/` | Inventory and environment variables |
| `playbooks/` | Ordered top-level orchestration |
| `roles/` | Project-owned roles and external role requirements |
| `collections/` | Galaxy collection requirements and local installation |
| `filter_plugins/`, `library/`, `module_utils/` | Custom plugins and modules if needed |
| `scripts/` | Controller setup and validation |

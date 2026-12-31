# ELKAWSAnsible

Ansible automation for deploying and managing a single-tenant Elastic Stack on
AWS EC2. The project follows the layout and tooling conventions from
[ansible-skel](https://github.com/techzilla/ansible-skel).

## Architecture

| Component | Initial sizing | Storage |
| --- | --- | --- |
| Elasticsearch | `r7g.large` (16 GiB RAM) | 30 GiB root; dedicated encrypted 120 GiB gp3 data |
| Logstash | `t4g.medium` (4 GiB RAM) | 30 GiB root; 4 GiB persistent queue by default |
| Kibana | `t4g.medium` (4 GiB RAM) | 30 GiB root |
| Frozen searchable snapshots | S3 Intelligent-Tiering | Initial planning target: 1 TB |

The three services run on separate instances. The Elasticsearch instance owns
the hot, content and frozen roles; the 120 GiB volume includes a 20 GiB shared
frozen cache. Disk watermarks reduce usable hot capacity below the nominal
remaining 100 GiB. S3 capacity is a planning estimate, not a provisioned quota.
This is not a high-availability design.

## Controller setup

Linux, WSL or macOS with Python 3.12–3.14, Git and access to PyPI and Galaxy.
From the repository root:

```sh
REQ=dev . ./scripts/venv.sh
./scripts/init_requirements.sh
./scripts/init_pre-commit.sh
./scripts/check.sh --syntax-only
```

Omit `REQ=dev` and the pre-commit step for non-development controllers.
`./scripts/check.sh` additionally runs a local controller smoke test.
Neither validation mode contacts AWS.

## 1. Provision infrastructure

Use an approved AWS profile/SSO or role with permission to manage the dedicated
EC2, IAM, EBS, security group and S3 resources in the intended account. The
controller must be able to reach private instance addresses over SSH. The
instances need DNS resolution and outbound access to the Elastic APT repository.
A private subnet, VPC, and SSH key pair must already exist.

```sh
cp -R inventory/example inventory/local
# Edit inventory/local/group_vars/all.yml:
# Set target account, region, non-example environment, VPC, subnet, Arm64
# Debian-based AMI, key name, trusted IPv4 CIDRs and a new dedicated S3 bucket.
ansible-playbook -i inventory/localhost.yml playbooks/provision.yml \
  -e @inventory/local/group_vars/all.yml -e elk_aws_confirm_provision=true
```

The default instance types require Arm64-compatible packages and plugins.
The play verifies the AWS account and subnet, creates an instance per service
and attaches a separately managed data disk to Elasticsearch with
delete-on-termination disabled. It reports instance IDs, private addresses and
the data volume ID. Existing tagged resources are reconciled; conflicting
instances or volumes are refused rather than replaced. It is designed for
dedicated project resources, not adoption of unrelated infrastructure. Run
provisioning serially for a given environment.

Use an existing S3 gateway endpoint, or expressly enable
`elk_aws_manage_s3_endpoint` and specify route table IDs. Do not use this option
to manage a shared endpoint unless the supplied route table list is intended.
The bucket must not have lifecycle expiry/transitions, asynchronous
Intelligent-Tiering archive configurations, or external writers.
Only Elastic manages repository objects. No S3 access keys are installed.

## 2. Prepare deployment inventory, certificates and secrets

Rename the chosen example inventory source:

```sh
mv inventory/local/elk.aws_ec2.yml.example inventory/local/elk.aws_ec2.yml
# Update its regions, tag:Project and tag:Environment to match group_vars/all.yml.
ansible-inventory -i inventory/local/elk.aws_ec2.yml --graph
```

Alternatively use the static inventory example and enter the three private IPs.
Verify SSH identities using your trusted provisioning records; host key checking
is enabled. The dynamic inventory is a read-only query.

Fill in the remaining values in the local inventory:

- `elk_stack_version`: approved exact 9.x.y release, same for all components.
- `elk_elasticsearch_data_volume_id`: value returned by provisioning. Set
  `elk_allow_format_data_volume: true` only for a verified new, empty volume;
  turn it off after the first deployment.
- `elk_elasticsearch_url` and `elk_kibana_url`: private HTTPS endpoints matching
  their certificate SANs; URLs must be resolvable/reachable from the relevant nodes.
- `elk_enterprise_license_file`: path to an approved Enterprise license JSON.
  Searchable snapshots require Enterprise. An already-active trial is accepted
  only with `elk_allow_trial_license: true`; the play never starts a trial.
- `elk_ilm_hot_days` and `elk_ilm_retention_days`: example 7/365 days. Set these
  from your ingestion rate, retention needs and available disk; the age policy
  does not automatically enforce the 100 GiB or 1 TB planning targets.

Supply a trusted CA and signed service certificate/key pairs under
`inventory/local/tls/` (`ca.crt`, `elasticsearch.crt/key`, `logstash.crt/key`,
`kibana.crt/key`, all PEM; Logstash key must be unencrypted PKCS#8). The
Elasticsearch certificate must be usable for TLS server and transport peer
authentication. Beats clients must also have valid client certificates signed
by the trusted CA. Certificates must be produced by your approved PKI; the play
does not manufacture trust or disable verification.

Create the encrypted Ansible Vault variables in the ignored local inventory directory:

```sh
cp inventory/local/vault.yml.example inventory/local/vault.yml
# Populate vault.yml with distinct random secrets, at least 20 characters for
# elastic/kibana, 24 URL-safe characters for Logstash, and 32 for each Kibana key.
ansible-vault encrypt inventory/local/vault.yml
```

The ignored local directory and Vault protect source secrets. During deployment,
Logstash and Kibana configuration files contain service credentials restricted
to root and the respective service group (0640); APT packages and service
configuration reside on encrypted EBS. Tasks handling passwords use no_log.
Protect the host, Vault password, and backups; production keystore/secret-store
integration can replace these protected configuration files. Do not put secrets
directly into command-line extra variables. Keep the Kibana encryption keys stable.

## 3. Deploy and configure Elastic

```sh
ansible-playbook -i inventory/local/elk.aws_ec2.yml playbooks/deploy.yml -e @inventory/local/vault.yml --ask-vault-pass
```

The play installs Elasticsearch, bootstraps security, configures Elasticsearch
APIs, and only then starts Logstash and Kibana. Its separate configuration
playbook is also runnable after Elasticsearch is available:

```sh
ansible-playbook -i inventory/local/elk.aws_ec2.yml playbooks/configure.yml -e @inventory/local/vault.yml --ask-vault-pass
```

The initial Logstash pipeline accepts Beats events on TCP/5044 with mutual TLS.
It sends daily `elk-logs-*` indices to Elasticsearch using a restricted writer.
Kibana listens on HTTPS/5601. Both ports are restricted to explicit ingress CIDRs;
Elasticsearch 9200 is permitted from those two component security groups only.
SSH is restricted to controller CIDRs. Change the pipeline and ingress ports
deliberately for a different protocol; no syslog-specific parsing is assumed.

The configuration play registers and verifies the S3 repository (using the
instance role), applies the zero-replica index template, freezes older indices
as partially mounted searchable snapshots and deletes expired indices/snapshots
via ILM. It also schedules separate daily snapshots of hot application indices
with seven-day SLM retention. System indices and global state are not covered by
that SLM policy. Review independent cluster-state/security backup requirements
before production use.

## Repository layout and validation

- [playbooks/](playbooks/README.md): top-level orchestration
- [roles/](roles/README.md): reusable provisioning and configuration
- [inventory/](inventory/README.md): inventory and environment variables
- `collections/`: collection requirements and local installation
- `filter_plugins/`, `library/`, `module_utils/`: custom plugins as needed
- `scripts/`: controller setup and validation

This is an initial implementation. Syntax/lint checks and dependency validation
are supported locally; actual provisioning, installation and snapshot recovery
must be verified in a test AWS account. Do not use concurrent runs, automatic
teardown, or in-place upgrades as a production recovery procedure.

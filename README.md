# ELKAWSAnsible

Deploy a self-managed Elastic Stack on AWS with Ansible. ELKAWSAnsible
provisions three EC2 instances, installs Elasticsearch, Logstash and Kibana,
and configures S3-backed frozen searchable snapshots.

No Terraform, EKS or Elastic Cloud service is required.

> **Status:** Initial implementation. Local syntax, lint and template checks
> have passed, but deployment and snapshot recovery have not yet been tested
> against a live AWS account. Test in a non-production environment first.

## What you get

| Service | Default instance | Storage |
| --- | --- | --- |
| Elasticsearch | `r7g.large` — 16 GiB RAM | 30 GiB root, 120 GiB gp3 data |
| Logstash | `t4g.medium` — 4 GiB RAM | 30 GiB root, 4 GiB persistent queue |
| Kibana | `t4g.medium` — 4 GiB RAM | 30 GiB root |
| Frozen snapshots | S3 Intelligent-Tiering | 1 TB planning target |

The Elasticsearch data volume includes 100 GiB of nominal hot capacity and a
20 GiB shared frozen cache. Actual usable hot capacity is lower due to filesystem
overhead and Elasticsearch disk watermarks. The frozen target is an estimate,
not an S3 quota. Each service runs on its own instance; there is no failover.

## 1. Prerequisites

Before starting, you need:

- **An Ansible controller:** Linux, macOS or WSL with Git, Python 3.12–3.14
  and access to PyPI and Ansible Galaxy.
- **AWS credentials:** An authorized profile, SSO session or assumed role in the
  target AWS account. Permissions must cover EC2 instances, EBS, security groups,
  S3 bucket management, EC2 discovery, IAM roles, instance profiles and
  `iam:PassRole`; VPC endpoint permissions are needed if managing the endpoint.
- **Existing AWS networking:** A VPC and private subnet, plus an EC2 SSH key pair.
  Your controller must be able to reach the private IPs using SSH and the
  instances must have DNS and outbound access to their OS and Elastic APT
  repositories. No public IPs are assigned.
- **A compatible AMI:** An Arm64, HVM, EBS-backed Debian-based Linux image,
  such as Ubuntu, with a Python 3 interpreter and an SSH user that can sudo.
- **S3 connectivity:** An existing S3 gateway endpoint, or permission to create
  one and associate your subnet's route table.
- **An Elastic Enterprise license:** Required for searchable snapshots. Obtain
  the license JSON from Elastic before deploying. An already-active trial can
  be used explicitly; this project does not activate trials.
- **TLS certificates:** A trusted CA and certificate/key pairs for the three
  services. You can issue the service certificates after provisioning, when their
  private IPs or DNS names are known.

The provisioning play creates the AWS security groups, instances, persistent
Elasticsearch EBS volume, S3 bucket and Elasticsearch IAM instance profile.
It does **not** create a VPC, subnet, SSH key, DNS records or certificate authority.

## 2. Install the controller dependencies

```sh
git clone https://github.com/techzilla/ELKAWSAnsible.git
cd ELKAWSAnsible

. ./scripts/venv.sh
./scripts/init_requirements.sh
./scripts/check.sh --syntax-only
```

Reopen the virtual environment in later sessions with
`. .venv/bin/activate`. For developers only, set `REQ=dev` when sourcing
`scripts/venv.sh` to install pre-commit and linting tools.

Authenticate to AWS using your organization's approved method. For example, if
you have the AWS CLI configured for SSO:

```sh
aws sso login --profile my-profile
export AWS_PROFILE=my-profile
aws sts get-caller-identity
```

Replace `my-profile` with your configured profile. Never put AWS credentials
in the repository.

## 3. Configure the AWS environment

Create your own inventory from the example. Do this once; keep the local
directory for subsequent runs.

```sh
cp -R inventory/example inventory/local
```

Edit `inventory/local/group_vars/all.yml` and fill in the following settings:

| Variable | Value to supply |
| --- | --- |
| `elk_aws_region` | AWS region, defaults to `us-east-2` |
| `elk_aws_environment` | Unique environment name, e.g. `dev` (not `example`) |
| `elk_aws_expected_account_id` | Your 12-digit AWS account ID, quoted |
| `elk_aws_vpc_id` | Existing VPC ID |
| `elk_aws_subnet_id` | Existing private subnet ID in that VPC |
| `elk_aws_ami_id` | ID of your approved Arm64 Debian-based AMI in this region |
| `elk_aws_root_device_name` | AMI root device name, defaults to `/dev/sda1` |
| `elk_aws_key_name` | Existing EC2 key pair name |
| `elk_aws_ssh_cidrs` | Trusted IPv4 CIDRs from which the controller connects over SSH |
| `elk_aws_kibana_cidrs` | Trusted IPv4 CIDRs for Kibana users on TCP/5601 |
| `elk_aws_logstash_cidrs` | Trusted IPv4 CIDRs for Beats clients on TCP/5044 |
| `elk_snapshot_bucket` | Globally unique name for a new, dedicated S3 bucket |

CIDRs are YAML lists, for example `["10.10.0.0/24"]`; replace these with
your actual networks. Empty Kibana or Logstash lists leave those ports
inaccessible to clients. Public /0 CIDRs are rejected.

Keep `elk_aws_manage_s3_endpoint: false` if a suitable S3 gateway endpoint
already exists. Otherwise set it to `true` and supply
`elk_aws_route_table_ids` with the intended route table IDs. Do not manage a
shared endpoint without reviewing its existing route tables.

You can change instance sizes, gp3 allocation, cache size and the Logstash
queue size in the same file. The defaults assume a light workload.

## 4. Provision the AWS resources

Run from the repository root:

```sh
ansible-playbook -i inventory/localhost.yml playbooks/provision.yml \
  -e @inventory/local/group_vars/all.yml \
  -e elk_aws_confirm_provision=true
```

**This creates billable AWS resources.** Review your AWS account, CIDRs and
settings before running the command.

The play creates or reconciles the project's tagged resources. Record the
private IP addresses, EC2 instance IDs and the Elasticsearch data volume ID
reported at the end. Conflicting instances and volumes are refused rather than
automatically replaced or destroyed. Provision only one run at a time per
environment.

## 5. Prepare the deployment inventory

Choose one inventory source.

**Dynamic EC2 inventory (recommended)**

```sh
mv inventory/local/elk.aws_ec2.yml.example inventory/local/elk.aws_ec2.yml
```

Edit the resulting file so `regions`, `tag:Project` and
`tag:Environment` match the configured AWS settings.

```sh
export ELK_INVENTORY=inventory/local/elk.aws_ec2.yml
ansible-inventory -i "$ELK_INVENTORY" --graph
```

**Alternatively, static inventory:**

```sh
mv inventory/local/hosts.yml.example inventory/local/hosts.yml
# Edit hosts.yml and replace the example addresses with the actual private IPs.
export ELK_INVENTORY=inventory/local/hosts.yml
ansible-inventory -i "$ELK_INVENTORY" --graph
```

The inventory must contain exactly one distinct host in each group:
`elasticsearch`, `logstash` and `kibana`.

Set `ansible_user` in `group_vars/all.yml` to the AMI's SSH user (the example
uses `ubuntu`). Make the private SSH key available via your SSH agent or SSH
configuration, and verify the hosts' SSH fingerprints through a trusted
channel. Host key verification is enabled.

Test access before deploying:

```sh
ansible -i "$ELK_INVENTORY" all -m ansible.builtin.ping
```

## 6. Configure Elastic and its TLS certificates

Return to `inventory/local/group_vars/all.yml` and complete these settings:

| Variable | Value |
| --- | --- |
| `elk_stack_version` | Exact approved Elastic version, `9.x.y`; all three components use the same version |
| `elk_elasticsearch_data_volume_id` | Persistent `vol-...` ID returned by provisioning |
| `elk_allow_format_data_volume` | Set `true` only for a verified new, empty disk; return it to `false` after the first deployment |
| `elk_elasticsearch_url` | `https://<ES private DNS name or IP>:9200` |
| `elk_kibana_url` | `https://<Kibana private DNS name or IP>:5601` |
| `elk_enterprise_license_file` | Controller path to the Enterprise license JSON (single `license` object) |
| `elk_ilm_hot_days` | Days before freezing indices, default 7; minimum 2 |
| `elk_ilm_retention_days` | Days before deleting indices, default 365; must exceed hot days |

You may place the license JSON at `inventory/local/license.json` and set
`elk_enterprise_license_file: "{{ inventory_dir }}/license.json"`. If an
Enterprise license is already installed, the file can be omitted. An already
active trial requires `elk_allow_trial_license: true`.

The endpoints must be resolvable and reachable from the applicable instances,
and match the DNS names or IP addresses in their TLS certificates. Create the
following files from your PKI:

```text
inventory/local/tls/
├── ca.crt
├── elasticsearch.crt
├── elasticsearch.key
├── logstash.crt
├── logstash.key
├── kibana.crt
└── kibana.key
```

The certificates and keys must be PEM files with unencrypted service private
keys. Logstash requires a PKCS#8 key. The Elasticsearch certificate must support
both TLS server and transport peer authentication. Use the trusted CA
certificate (or trust chain); do not copy the CA's private signing key.
Beats clients also need their own client certificate and key signed by the
trusted CA. The playbooks install the supplied TLS material and enforce
certificate verification; they do not generate certificates.

## 7. Create the encrypted secrets file

```sh
cp inventory/local/vault.yml.example inventory/local/vault.yml
chmod 600 inventory/local/vault.yml
```

Edit `inventory/local/vault.yml` and supply distinct, randomly generated values:

| Variable | Requirement |
| --- | --- |
| `elk_elastic_password` | At least 20 characters |
| `elk_kibana_password` | At least 20 characters, for the internal `kibana_system` user |
| `elk_logstash_password` | At least 24 characters, letters, digits, underscores and hyphens only |
| `elk_kibana_security_encryption_key` | At least 32 characters |
| `elk_kibana_saved_objects_encryption_key` | At least 32 characters |
| `elk_kibana_reporting_encryption_key` | At least 32 characters |

For example, `openssl rand -hex 32` generates a suitable random value; run it
separately for each secret. Encrypt the completed file:

```sh
ansible-vault encrypt inventory/local/vault.yml
```

Keep the Vault password and Kibana encryption keys safe. The local inventory
directory is git-ignored. Never commit private keys, license files or plaintext
credentials. On the deployed instances, Kibana and Logstash service credentials
are written to configuration files readable only by root and their service
groups (mode 0640), rather than injected through a separate secrets manager.

## 8. Deploy the Elastic Stack

```sh
ansible-playbook -i "$ELK_INVENTORY" playbooks/deploy.yml \
  -e @inventory/local/vault.yml --ask-vault-pass
```

This play installs and initializes Elasticsearch, configures the license,
snapshot repository, data lifecycle and application accounts, then installs
and starts Logstash and Kibana.

After a successful first deployment, set `elk_allow_format_data_volume: false`
in the local settings.

## 9. Start using it

- Open `elk_kibana_url` in your browser from an authorized network, trusting
  the CA. Initially sign in as `elastic` with the password in your Vault file;
  create appropriate user accounts for ongoing access.
- Configure Beats clients to connect to the Logstash private DNS name or IP on
  TCP/5044, using the trusted CA and an issued client certificate and key.
  The default Logstash pipeline accepts Beats, not raw syslog.
- Create a Kibana data view for `elk-logs-*` after events reach Elasticsearch.
  Daily indices are created automatically.

The default index lifecycle policy freezes data into partially mounted
S3-backed searchable snapshots after seven days and deletes it after 365 days.
Change retention to match ingest volume and available storage. Age-based ILM
does not enforce a byte quota. Never enable object expiry, Glacier transitions
or optional asynchronous Intelligent-Tiering archive tiers on the repository
bucket. Elasticsearch manages repository retention itself.

Daily snapshots of hot application indices are retained for seven days by
SLM. System indices and global state are not covered; establish independent
security and cluster-state backup procedures for production.

## Maintenance

| Command | Purpose |
| --- | --- |
| `playbooks/provision.yml` | Provision or reconcile the dedicated AWS resources |
| `playbooks/deploy.yml` | Install and configure all three services in order |
| `playbooks/configure.yml` | Reconcile Elasticsearch API configuration, lifecycle and service accounts |
| `./scripts/check.sh --syntax-only` | Validate the project without contacting AWS |

To apply only Elasticsearch API configuration changes:

```sh
ansible-playbook -i "$ELK_INVENTORY" playbooks/configure.yml \
  -e @inventory/local/vault.yml --ask-vault-pass
```

Always run using the intended inventory and a full three-host topology. Do not
use `--check` or concurrent deployment runs. There is no automatic teardown or
production upgrade/rollback workflow; resources remain billable until removed
through your approved AWS process.

See [playbooks](playbooks/README.md), [roles](roles/README.md) and
[inventory](inventory/README.md) for implementation details.

# Inventory

The default `localhost.yml` inventory is used for controller validation only.

The example directory contains static and dynamic alternatives. Copy it into
the ignored `inventory/local/` directory and choose one inventory source:

```sh
cp -R inventory/example inventory/local
# Dynamic:
mv inventory/local/elk.aws_ec2.yml.example inventory/local/elk.aws_ec2.yml
# OR static:
# mv inventory/local/hosts.yml.example inventory/local/hosts.yml
```

Before using the dynamic inventory, replace the example environment and region
with your actual scope, matching `group_vars/all.yml`. EC2 discovery uses:

- `Project=ELKAWSAnsible` (change if needed)
- `Environment=<your environment>`
- `Role=elasticsearch`, `logstash` or `kibana`

The three corresponding Ansible groups will contain one EC2 host each in the
initial deployment. The example uses private IP addresses for connectivity;
your controller needs a network route and an appropriate SSH user/identity.

For static inventory, replace the documentation-only example IP addresses.
Choose the SSH user for your AMI rather than embedding credentials.

Validate discovery after activating your authorized AWS profile:

```sh
. .venv/bin/activate
ansible-inventory -i inventory/local/elk.aws_ec2.yml --graph
```

This is a read-only AWS lookup. Use an explicit inventory path for every
deployment. Keep real account IDs, subnet IDs, credentials and secrets in
local configuration or your approved secret store; use Ansible Vault if
encrypted inventory variables need to be versioned.

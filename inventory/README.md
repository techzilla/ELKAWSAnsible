# Inventory

The default `localhost.yml` inventory is for controller validation and the
provisioning play. Copy the example directory to ignored `inventory/local/`,
fill in `group_vars/all.yml`, and use one of the two inventory sources:

```sh
cp -R inventory/example inventory/local
mv inventory/local/elk.aws_ec2.yml.example inventory/local/elk.aws_ec2.yml
# OR static:
# mv inventory/local/hosts.yml.example inventory/local/hosts.yml
```

Update dynamic region and tag filters to match your environment. The dynamic
source groups instances by `Project`, `Environment`, and `Role` tags:
`elasticsearch`, `logstash`, and `kibana`. Use exactly one distinct host in
each group. The static example uses reserved documentation addresses; replace
them after provisioning. Choose the SSH user for your AMI.

Follow the main [README](../README.md) for the complete provision/deploy workflow,
TLS assets and encrypted Vault variables. All commands use explicit inventories.

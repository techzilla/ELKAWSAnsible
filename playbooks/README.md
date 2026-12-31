# Playbooks

| Playbook | Purpose |
| --- | --- |
| `provision.yml` | Creates the three EC2 instances, persistent encrypted data EBS volume, dedicated security groups, S3 repository bucket and Elasticsearch IAM profile in an existing VPC/subnet. Optionally manages the S3 gateway endpoint. |
| `deploy.yml` | Validates topology, installs and initializes Elasticsearch, imports configuration, then installs Logstash and Kibana. |
| `configure.yml` | Reconciles the license, snapshot repository, ILM, SLM, index template and Elastic service credentials. Also invoked by the deploy playbook. |
| `test.yml` | Local controller smoke test, no AWS access. |

Run from the repository root using an explicit inventory. Use the full
inventory for deployment; limiting a play can bypass topology and service-order
checks. Do not run concurrent provisioning or deployment plays for the same
environment. These plays do not implement destructive teardown, automatic region
migration, Elastic version rollback, or high-availability upgrades.

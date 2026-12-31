# Roles

| Role | Responsibility |
| --- | --- |
| `aws_provision` | Controller-side AWS resource provisioning |
| `elastic_packages` | Verified, version-pinned Elastic APT packages and prerequisites |
| `elastic_tls` | Restricted permissions and installation of supplied TLS material |
| `elasticsearch` | Persistent data mount, single-node configuration and security bootstrap |
| `elastic_configuration` | Enterprise entitlement, repository, ILM, SLM, template and restricted application users |
| `logstash` | Persistent queue and initial TLS Beats ingestion pipeline |
| `kibana` | TLS, Elasticsearch connectivity, stable encryption keys |

The common inventory interface is intentionally named `elk_*`; internal
role facts use role-specific prefixes. Roles do not independently choose
the order of deployment. The plays control orchestration and host selection.

Declare external Galaxy roles in `requirements.yml`; the setup script installs
them separately into the ignored `ansible_roles/` directory.

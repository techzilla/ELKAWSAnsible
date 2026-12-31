# Roles

Project-owned reusable roles live here. The initial deployment will require AWS
provisioning and component configuration for Elasticsearch, Logstash and Kibana.
No component implementation is included yet.

Declare external Galaxy roles in `requirements.yml`; the setup script installs
them separately into the ignored `ansible_roles/` directory.

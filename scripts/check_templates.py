"""Render service templates using dummy settings; never read real inventory."""
import json
from pathlib import Path

import jinja2
import yaml


def main():
    root = Path(__file__).resolve().parents[1]
    env = jinja2.Environment(
        loader=jinja2.FileSystemLoader(root),
        undefined=jinja2.StrictUndefined,
    )
    env.filters["to_json"] = json.dumps
    sample = {
        "elk_cluster_name": "elk-test",
        "inventory_hostname": "es01",
        "elk_elasticsearch_frozen_cache_gib": 20,
        "elk_elasticsearch_url": "https://es.example.invalid:9200",
        "elk_kibana_url": "https://kb.example.invalid:5601",
        "elk_logstash_queue_size": "4gb",
        "elk_logstash_user": "elk_logstash",
        "elk_logstash_password": "dummy_password_not_a_secret",
        "elk_log_index_prefix": "elk-logs",
        "elk_kibana_password": "dummy_password_not_a_secret",
        "elk_kibana_security_encryption_key": "a" * 32,
        "elk_kibana_saved_objects_encryption_key": "b" * 32,
        "elk_kibana_reporting_encryption_key": "c" * 32,
    }
    for path in sorted((root / "roles").rglob("*.j2")):
        template = path.relative_to(root).as_posix()
        rendered = env.get_template(template).render(sample)
        if path.name.endswith(".yml.j2"):
            config = yaml.safe_load(rendered)
            assert isinstance(config, dict), template
            if path.name == "elasticsearch.yml.j2":
                assert config["node.roles"] == [
                    "master", "data_hot", "data_content", "data_frozen", "ingest"
                ]
                assert config["xpack.searchable.snapshot.shared_cache.size"] == "20gb"
                assert config["xpack.security.http.ssl.enabled"] is True
            elif path.name == "kibana.yml.j2":
                assert config["server.ssl.enabled"] is True
                assert config["elasticsearch.ssl.verificationMode"] == "full"
            elif path.name == "logstash.yml.j2":
                assert config["queue.type"] == "persisted"
        elif path.name == "pipeline.conf.j2":
            assert 'ssl_client_authentication => "required"' in rendered
            assert 'ssl_verification_mode => "full"' in rendered
        print("Rendered:", template)


if __name__ == "__main__":
    main()

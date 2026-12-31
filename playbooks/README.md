# Playbooks

Top-level plays coordinate the deployment and call roles in the required order.
Keep deployment orchestration here and component-specific implementation in
`roles/`.

`test.yml` is a controller-only smoke test. No deployment plays are
implemented in this baseline.

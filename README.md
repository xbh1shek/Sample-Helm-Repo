# Sample Helm Repository

A beginner-friendly Helm example for deploying a small, multi-environment platform. It is designed to be read, rendered, linted, and discussed in an interview. It is a learning scaffold, not a production-ready application: replace the example image repositories and domains with your own before installing it.

## What is in this repo?

```text
charts/
  platform/                 Umbrella chart: groups all platform workloads into one release
    Chart.yaml              Chart metadata and eight aliases of the reusable chart
    values.yaml             Shared defaults for every workload
  workload/                 Reusable Helm chart: renders one Deployment and Service
    templates/              Kubernetes resource templates and helpers
    values.schema.json      Validates workload values before rendering
environments/
  test.yaml                 Small, inexpensive test environment
  stage.yaml                Production-like pre-release environment
  prod.yaml                 Higher availability production settings
```

The umbrella chart includes **five APIs** (three Java and two .NET), **two web apps**, and a separate **API gateway** workload. The gateway is separate from the five APIs so its ingress has a real Service backend. The two web apps and gateway each have one Ingress, for **three Ingress resources per environment**.

The gateway Ingress sends traffic to the gateway Service. Routing from the gateway to the five APIs is application configuration and must be implemented by the gateway image; Helm does not invent those routes.

| Workload | Example technology | Public ingress |
|---|---|---|
| `catalog-api` | Java | No |
| `orders-api` | .NET | No |
| `identity-api` | Java | No |
| `payments-api` | .NET | No |
| `inventory-api` | Java | No |
| `customer-portal` | Web app | Yes |
| `admin-console` | Web app | Yes |
| `api-gateway` | Gateway | Yes |

These are illustrative image names, not applications in this repository. The sample chart renders Kubernetes resources but cannot provide working application containers or health endpoints until you supply images that listen on the configured port and implement the configured probes.

## Prerequisites

- Helm 3.12+ or Helm 4
- A Kubernetes cluster and `kubectl` for installation (rendering and linting do not need a cluster)
- An Ingress controller for the three Ingress resources to accept traffic
- A metrics API (commonly Metrics Server) if you enable the HorizontalPodAutoscaler

## Quick start: render before deploying

Run these commands from the repository root in PowerShell, Bash, or a terminal:

```sh
# Resolve the umbrella chart's local dependency on charts/workload.
helm dependency build charts/platform

# Check chart structure, values, and templates.
helm lint charts/platform -f environments/test.yaml

# Render locally; this does not contact a Kubernetes cluster.
helm template sample-platform charts/platform -f environments/test.yaml

# Confirm the sample has three Ingress resources.
helm template sample-platform charts/platform -f environments/test.yaml | grep -c "kind: Ingress"
```

The final command should print `3`. In PowerShell, replace the `grep` part with:

```powershell
helm template sample-platform charts/platform -f environments/test.yaml |
  Select-String "kind: Ingress" | Measure-Object | Select-Object -ExpandProperty Count
```

Use the same commands with `stage.yaml` or `prod.yaml` to inspect another environment. Helm merges values in this order: chart defaults, then the files passed with `-f` (later files override earlier ones), then any `--set` values.

## Configure your images and domains

1. Update each workload's `image.repository` and `image.tag` in `charts/platform/values.yaml`, or override them in an environment file.
2. Set the three ingress hosts in the matching `environments/*.yaml` file.
3. Ensure each container listens on its configured `containerPort` (8080 by default) and serves the readiness and liveness paths in `charts/workload/values.yaml`.
4. Configure TLS with a Kubernetes TLS Secret that already exists in the target namespace. This chart references the Secret; it does not create certificates.
5. Add application settings as strings in `appConfig`. For sensitive values, create a Secret with your normal secret-management process and list its name in `existingSecretNames`. **Do not put passwords, tokens, or private keys in Helm values or commit them to Git.**

Example: override one image without editing files:

```sh
helm upgrade --install sample-platform charts/platform --namespace sample-test --create-namespace -f environments/test.yaml --set catalogApi.image.repository=ghcr.io/your-org/catalog-api --set catalogApi.image.tag=1.2.3
```

The example domains (`*.test.example.com`, `*.stage.example.com`, and `*.example.com`) are placeholders. Point DNS at your Ingress controller and use domains you control.

## Deploy and operate

```sh
# Preview changes against a cluster without applying them.
helm upgrade --install sample-platform charts/platform --namespace sample-test --create-namespace -f environments/test.yaml --dry-run --debug

# Install or update the test release.
helm upgrade --install sample-platform charts/platform --namespace sample-test --create-namespace -f environments/test.yaml

# Inspect release state and rendered resources.
helm status sample-platform -n sample-test
helm get values sample-platform -n sample-test --all
helm get manifest sample-platform -n sample-test

# Run the chart's connection checks (requires working app images and a cluster).
helm test sample-platform -n sample-test

# Review history and roll back to a previous revision if needed.
helm history sample-platform -n sample-test
helm rollback sample-platform 1 -n sample-test

# Remove the release. This does not delete the namespace.
helm uninstall sample-platform -n sample-test
```

For a real release, use a separate namespace and release name per environment (for example `sample-stage` in `sample-stage`, and `sample-prod` in `sample-prod`). This prevents one environment's upgrade from changing another.

## Environment design

All three environments use the same chart. Each environment file changes only values that vary:

| Environment | Replicas / scaling | Ingress host examples | Intended use |
|---|---|---|---|
| Test | One replica; autoscaling and PDB off | `portal.test.example.com` | Fast, low-cost integration testing |
| Stage | Two minimum replicas; autoscaling and PDB on | `portal.stage.example.com` | Production-like validation |
| Prod | Three minimum replicas; autoscaling and PDB on | `portal.example.com` | Higher availability |

The full hostnames for all three Ingresses are listed in each environment values file. The sample sets resource requests and limits, but production sizing must be based on measured application behavior. A PDB and multiple replicas improve voluntary disruption handling; they do not guarantee availability.

## Helm concepts demonstrated

- **Chart API v2 and semantic versions:** chart version is separate from the application image version.
- **Umbrella chart and aliased dependencies:** the platform chart installs eight instances of one reusable workload chart in a single release. Aliases give each instance independent values.
- **Local chart dependency and lock file:** `Chart.lock` records the resolved chart dependency; `helm dependency build` prepares it.
- **Values and environment overlays:** shared defaults live with the chart; test, stage, and prod supply small overrides.
- **Go-template helpers:** named templates keep names and labels consistent across resources.
- **`range`, conditionals, and YAML rendering:** templates iterate over lists and emit optional resources only when enabled.
- **JSON Schema validation:** the workload chart rejects malformed values before they produce confusing Kubernetes YAML.
- **Labels and selectors:** standard Kubernetes labels make resources easier to query and are kept stable in selectors.
- **Deployment, ClusterIP Service, and Ingress v1:** common application resources, with an explicit Ingress class and TLS-ready configuration.
- **ConfigMaps and existing Secrets:** non-sensitive settings are rendered from values; Secret contents are referenced, never generated by this chart.
- **Health probes and rollout-safe config changes:** readiness, liveness, startup probes, and a ConfigMap checksum annotation help Kubernetes manage updates.
- **Security defaults:** non-root containers, seccomp, dropped Linux capabilities, read-only root filesystem, and a dedicated ServiceAccount without an automatically mounted API token.
- **Requests, limits, HPA v2, PDB, and scheduling hooks:** resource planning, optional autoscaling and disruption protection, plus configurable node placement.
- **Helm test hook:** `helm test` creates a short-lived in-cluster connection check for each workload.
- **OCI chart distribution:** Helm charts can be packaged and pushed to an OCI registry (example below).

This is a representative set of useful modern practices, not every Helm feature. Add features such as RBAC, NetworkPolicies, external-secret operators, or progressive delivery when the application and cluster have a concrete need for them.

## Package and publish with OCI

```sh
helm dependency build charts/platform
helm lint charts/platform -f environments/prod.yaml
helm package charts/platform
helm push sample-platform-0.1.0.tgz oci://ghcr.io/your-org/helm
```

Replace the example registry with one you own and authenticate with `helm registry login` first. The package version comes from `charts/platform/Chart.yaml`; bump it when chart behavior or templates change. Bump `appVersion` or image tags when the application changes.

## Troubleshooting

- **`helm template` says a dependency is missing:** run `helm dependency build charts/platform` from the repository root.
- **Schema validation fails:** check the named value and expected type. For example, `replicaCount` is an integer and ConfigMap entries must be strings.
- **Ingress has no address:** install/configure an Ingress controller, then check its Service and events. Creating an Ingress object alone does not provision a controller.
- **HPA shows `<unknown>` metrics:** install/configure the cluster metrics API and make sure CPU requests are set.
- **Pods cannot pull images:** replace the placeholder image repository/tag and configure `imagePullSecrets` for a private registry.
- **Helm tests fail:** make sure the application image is running, the Service has ready endpoints, and `/health/ready` returns a successful HTTP response.
- **PDB blocks an upgrade or drain:** verify that enough replicas are healthy to satisfy `minAvailable`; a PDB cannot create replacement capacity by itself.

Useful inspection commands:

```sh
kubectl get deploy,svc,ingress,hpa,pdb -n sample-test
kubectl get events -n sample-test --sort-by=.metadata.creationTimestamp
kubectl describe pod -n sample-test
```

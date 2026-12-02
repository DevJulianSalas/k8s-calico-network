#!/usr/bin/env bash
set -euxo pipefail

# Application images used by the OpenTelemetry demo manifests.
# Pre-pulling them into the k8s.io namespace lets kubelet start the workloads
# without downloading from external registries at runtime.
IMAGES=(
  "docker.io/otel/opentelemetry-collector-contrib:0.160.0"
  "docker.io/grafana/grafana:13.2.2-distroless"
  "quay.io/kiwigrid/k8s-sidecar:2.11.2"
  "docker.io/jaegertracing/jaeger:2.20.0"
  "quay.io/prometheus/prometheus:v3.14.0"
  "ghcr.io/open-telemetry/demo:3.1.0-accounting"
  "ghcr.io/open-telemetry/demo:3.1.0-ad"
  "ghcr.io/open-telemetry/demo:3.1.0-agent"
  "docker.io/library/postgres:18.4"
  "ghcr.io/open-telemetry/demo:3.1.0-cart"
  "ghcr.io/open-telemetry/demo:3.1.0-chatbot"
  "ghcr.io/open-telemetry/demo:3.1.0-checkout"
  "ghcr.io/open-telemetry/demo:3.1.0-currency"
  "ghcr.io/open-telemetry/demo:3.1.0-email"
  "ghcr.io/open-feature/flagd:v0.16.0"
  "ghcr.io/open-telemetry/demo:3.1.0-fraud-detection"
  "ghcr.io/open-telemetry/demo:3.1.0-frontend"
  "ghcr.io/open-telemetry/demo:3.1.0-frontend-proxy"
  "ghcr.io/open-telemetry/demo:3.1.0-image-provider"
  "ghcr.io/open-telemetry/demo:3.1.0-kafka"
  "ghcr.io/open-telemetry/demo:3.1.0-load-generator"
  "ghcr.io/open-telemetry/demo:3.1.0-mcp"
  "ghcr.io/open-telemetry/demo:3.1.0-opamp-server"
  "ghcr.io/open-telemetry/demo:3.1.0-payment"
  "ghcr.io/open-telemetry/demo:3.1.0-product-catalog"
  "ghcr.io/open-telemetry/demo:3.1.0-quote"
  "ghcr.io/open-telemetry/demo:3.1.0-recommendation"
  "ghcr.io/open-telemetry/demo:3.1.0-shipping"
  "ghcr.io/open-telemetry/demo:3.1.0-telemetry-docs"
  "ghcr.io/valkey-io/valkey:9.0.4-alpine3.23"
  "docker.io/opensearchproject/opensearch:3.8.0"
  "ghcr.io/open-telemetry/demo:3.1.0-flagd-ui"
  "docker.io/library/busybox:latest"
)

# Stage the OpenTelemetry demo manifest so user_data can apply it at runtime
mkdir -p /opt/otel
install -m 0644 /tmp/opentelemetry-demo.yaml /opt/otel/demo-manifests.yaml
test -s /opt/otel/demo-manifests.yaml

# Pull every image into the same containerd namespace kubelet uses
for image in "${IMAGES[@]}"; do
  ctr -n k8s.io images pull --platform linux/arm64 "${image}"
done

# Verify the images are now available locally
for image in "${IMAGES[@]}"; do
  ctr -n k8s.io images ls -q | grep -F "${image}" >/dev/null
done

echo "=== Application images pre-fetched ==="

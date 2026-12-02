
#!/usr/bin/env bash
set -euxo pipefail

. /tmp/k8s-versions.env

BASE="https://raw.githubusercontent.com/projectcalico/calico/${CALICO_VERSION}/manifests"

mkdir -p /opt/calico /opt/calico/policies

# Stage every Calico network policy so user_data can apply them at runtime
if compgen -G "/tmp/calico-policies/*.yaml" >/dev/null; then
  install -m 0644 /tmp/calico-policies/*.yaml /opt/calico/policies/
fi
test -n "$(find /opt/calico/policies -maxdepth 1 -type f -name '*.yaml' -print -quit)"

# Tigera Operator installation
curl -fsSL "${BASE}/tigera-operator.yaml" \
  -o /opt/calico/tigera-operator.yaml

# Calico custom resources
curl -fsSL "${BASE}/custom-resources.yaml" \
  -o /opt/calico/custom-resources.yaml

# Calico native CRDs, if required by this release's installation method
curl -fsSL "${BASE}/v3_projectcalico_org.yaml" \
  -o /opt/calico/v3_projectcalico_org.yaml

# Validate downloaded files
test -s /opt/calico/tigera-operator.yaml
test -s /opt/calico/custom-resources.yaml
test -s /opt/calico/v3_projectcalico_org.yaml

echo "=== Calico artifacts downloaded ==="

# Pre-pull operator image
OPERATOR_IMAGE="$(grep -oE 'quay\.io/tigera/operator:[^"'\''[:space:]]+' \
  /opt/calico/tigera-operator.yaml | head -n1)"

ctr -n k8s.io images pull "${OPERATOR_IMAGE}"

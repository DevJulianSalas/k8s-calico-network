#!/bin/bash
set -euo pipefail

exec > >(tee -a /var/log/k8s-bootstrap.log) 2>&1
echo "=== bootstrapping control plane ==="

# Ensure the container runtime is running
systemctl enable --now containerd

# Initialize the control plane
kubeadm init --pod-network-cidr="${POD_NETWORK_CIDR}" --upload-certs

# Expose kubeconfig to the default login user
mkdir -p /home/ec2-user/.kube
cp -f /etc/kubernetes/admin.conf /home/ec2-user/.kube/config
chown -R ec2-user:ec2-user /home/ec2-user/.kube

export KUBECONFIG=/etc/kubernetes/admin.conf

# Install Calico (operator + VXLAN installation)
echo "=== Installing Tigera Operator ==="
kubectl apply --server-side -f /opt/calico/tigera-operator.yaml
echo "=== Waiting for Tigera Operator deployment ==="
kubectl -n tigera-operator rollout status \
  deployment/tigera-operator \
  --timeout=500s


REQUIRED_CRDS=(
  installations.operator.tigera.io
  apiservers.operator.tigera.io
  goldmanes.operator.tigera.io
  whiskers.operator.tigera.io
)

echo "=== Waiting for operator CRD creation ==="
for crd in "${REQUIRED_CRDS[@]}"; do
  for i in $(seq 1 60); do
    if kubectl get crd "${crd}" >/dev/null 2>&1; then
      break
    fi
    echo "Waiting for ${crd} ($i/60)"
    sleep 5
  done
  # Fail explicitly if the operator didn't create this CRD
  kubectl get crd "${crd}" >/dev/null
done
echo "=== Waiting for all CRDs to be established ==="
kubectl wait \
  --for=condition=Established \
  --timeout=180s \
  "${REQUIRED_CRDS[@]/#/crd/}"

echo "=== Applying Calico custom resources ==="

kubectl apply -f /opt/calico/custom-resources.yaml


# Publish the join command so worker nodes can join
JOIN_COMMAND="$(kubeadm token create --print-join-command)"
aws ssm put-parameter \
  --name "${PARAM_NAME}" \
  --type SecureString \
  --overwrite \
  --value "${JOIN_COMMAND}"

# Wait for CoreDNS to become available (needs the CNI up)
echo "=== Install coredns ==="
kubectl -n kube-system rollout status deployment/coredns --timeout=300s 

echo "=== cluster and CNI ready ==="

echo "=== Applying Calico policies ==="
if compgen -G "/opt/calico/policies/*.yaml" >/dev/null; then
  kubectl apply -f /opt/calico/policies/
fi


echo "=== Install open-telemetry demo manifests ==="
kubectl apply -f /opt/otel/demo-manifests.yaml



echo "=== control plane bootstrap complete ==="
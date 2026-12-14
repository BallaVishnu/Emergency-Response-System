#!/usr/bin/env bash
# Writes a self-contained kubeconfig (certificates embedded) for the CURRENT kubectl context.
# Upload the file to Jenkins as a "Secret file" credential with ID  kubeconfig-minikube
# and then delete it from disk.
set -euo pipefail
OUT="${1:-kubeconfig-jenkins.yaml}"
kubectl config view --raw --minify --flatten > "$OUT"
chmod 600 "$OUT"
echo "Written: $OUT"
echo "Next: Jenkins -> Manage Jenkins -> Credentials -> Add -> 'Secret file' -> ID: kubeconfig-minikube"
echo "Then: shred -u $OUT   (or rm $OUT)"

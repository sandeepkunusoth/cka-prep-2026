#!/usr/bin/env bash
# prep.sh
set -euo pipefail

echo "==> Creating required folder (/home/argo)"
sudo mkdir -p /home/argo 2>/dev/null || mkdir -p /home/argo
sudo chown -R "$(whoami)":"$(whoami)" /home/argo 2>/dev/null || true

echo "==> Ensuring namespace 'argocd' exists"
kubectl get ns argocd >/dev/null 2>&1 || kubectl create ns argocd

echo "==> Simulating: Argo CD CRDs already exist (apply minimal CRDs locally)"
# These are minimal placeholder CRDs to simulate the exam statement "CRDs are already pre-installed".
# We do NOT need full Argo CD CRDs for this task; we only need CRDs to exist in the cluster.
cat <<'YAML' | kubectl apply -f -
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: applications.argoproj.io
spec:
  group: argoproj.io
  scope: Namespaced
  names:
    plural: applications
    singular: application
    kind: Application
  versions:
    - name: v1alpha1
      served: true
      storage: true
      schema:
        openAPIV3Schema:
          type: object
---
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: appprojects.argoproj.io
spec:
  group: argoproj.io
  scope: Namespaced
  names:
    plural: appprojects
    singular: appproject
    kind: AppProject
  versions:
    - name: v1alpha1
      served: true
      storage: true
      schema:
        openAPIV3Schema:
          type: object
YAML

echo
echo "✅ Prep complete."
ech

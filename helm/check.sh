#!/usr/bin/env bash
# check.sh
set -euo pipefail

OUT="/home/argo/argo_helm.yaml"

fail() { echo "❌ $1"; exit 1; }
pass() { echo "✅ $1"; }

echo "==> Checking required output file exists: ${OUT}"
[[ -f "${OUT}" ]] || fail "File not found: ${OUT}"

pass "Output file exists."

echo "==> Checking Helm is installed..."
command -v helm >/dev/null 2>&1 || fail "helm not found in PATH."

pass "Helm is installed."

echo "==> Checking repo named 'argo' exists and points to argoproj argo-helm..."
# Expect: 'argo' repo name and URL contains argoproj/argo-helm
repo_line="$(helm repo list 2>/dev/null | awk '$1=="argo"{print $0}')"
[[ -n "${repo_line}" ]] || fail "Helm repo named 'argo' not found. Run: helm repo add argo https://argoproj.github.io/argo-helm"

echo "${repo_line}" | grep -q "argoproj.github.io/argo-helm" || fail "Repo 'argo' does not point to https://argoproj.github.io/argo-helm"
pass "Repo 'argo' exists and URL is correct."

echo "==> Checking the manifest targets namespace 'argocd'..."
# Many resources include metadata.namespace: argocd
grep -qE "namespace:\s*argocd" "${OUT}" || fail "Manifest does not appear to target namespace 'argocd' (missing 'namespace: argocd')."
pass "Manifest includes namespace 'argocd'."

echo "==> Checking CRDs are NOT included in the generated YAML..."
# CRDs are typically Kind: CustomResourceDefinition with apiVersion apiextensions.k8s.io
if grep -qE "kind:\s*CustomResourceDefinition" "${OUT}"; then
  fail "CRDs found in ${OUT}. You must disable them (use: --set crds.install=false)."
fi
if grep -qE "apiextensions\.k8s\.io" "${OUT}"; then
  fail "CRD API group found in ${OUT}. You must disable CRDs (use: --set crds.install=false)."
fi
pass "No CRDs detected in the output YAML."

echo "==> Checking chart version requirement (best-effort verification)..."
# We can't perfectly verify the chart version from rendered YAML alone, but we can sanity check it contains Argo CD components.
grep -qE "app\.kubernetes\.io/name:\s*argo-cd|argocd-server|argocd-repo-server|argocd-application-controller" "${OUT}" \
  || fail "Output doesn't look like Argo CD manifests. Ensure you templated argo/argo-cd chart."

pass "Output looks like Argo CD chart manifests."

echo
echo "🎉 All checks passed for Question 01."
echo "Reminder: version 7.7.3 is enforced by YOU during helm template command:"
echo "  helm template argocd argo/argo-cd --version 7.7.3 --namespace argocd --set crds.install=false > ${OUT}"

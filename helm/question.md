# Question 01 – Argo CD Install (Helm Template, No CRDs) — CKA Exam Style

## Task

Install **Argo CD** in a Kubernetes cluster using **Helm**, while ensuring that **CRDs are NOT installed** (assume CRDs are already pre-installed).

Follow these requirements:

### Requirements

1. Add the official **Argo CD Helm repository** with the name: `argo`
2. Generate a **Helm template** from the Argo CD chart **version `7.7.3`** for the **`argocd` namespace**
3. Ensure that **CRDs are not installed** by configuring the chart accordingly
4. Save the generated YAML manifest to:

   `/home/argo/argo_helm.yaml`

---

# ✅ Solution (Exam-Style)

## 1) Add the Helm repo (name must be `argo`)

```bash
helm repo add argo https://argoproj.github.io/argo-helm
helm repo update
```

Optional verification:

```bash
helm repo list | grep -w argo
```

---

## 2) Generate the manifest using `helm template` (chart version 7.7.3)

### Key detail:

To prevent CRDs from being installed, set:

- `crds.install=false`

```bash
helm template argocd argo/argo-cd \
  --namespace argocd \
  --version 7.7.3 \
  --set crds.install=false \
  > /home/argo/argo_helm.yaml
```

---

## 3) Verify the manifest file was created

```bash
ls -l /home/argo/argo_helm.yaml
```

---

## 4) Confirm there are no CRDs in the generated YAML

This should return nothing (or zero matches):

```bash
grep -n "CustomResourceDefinition" /home/argo/argo_helm.yaml
```

Also check for CRD API group:

```bash
grep -n "apiextensions.k8s.io" /home/argo/argo_helm.yaml
```

If both greps return nothing → ✅ CRDs are excluded.

---

## 5) (Optional) Dry-run apply check (safe)

```bash
kubectl apply -n argocd --dry-run=client -f /home/argo/argo_helm.yaml
```

---

## Notes (What the examiner is testing)

- You know the difference between **installing** a chart and **templating** a chart
- You can pin a chart version using `--version`
- You can disable CRD generation using chart values (`crds.install=false`)
- You can target a namespace correctly using `--namespace`

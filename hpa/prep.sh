#!/usr/bin/env bash
set -euo pipefail

NS="autoscale"
DEPLOY="apache-deployment"

echo "==> Creating namespace: ${NS}"
kubectl get ns "${NS}" >/dev/null 2>&1 || kubectl create ns "${NS}"

echo "==> Creating Deployment: ${DEPLOY} (with CPU requests for HPA)"
kubectl -n "${NS}" apply -f - <<EOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: ${DEPLOY}
  namespace: ${NS}
spec:
  replicas: 1
  selector:
    matchLabels:
      app: ${DEPLOY}
  template:
    metadata:
      labels:
        app: ${DEPLOY}
    spec:
      containers:
        - name: apache
          image: httpd:2.4
          ports:
            - containerPort: 80
          resources:
            requests:
              cpu: 100m
              memory: 128Mi
            limits:
              cpu: 200m
              memory: 256Mi
EOF

echo "==> Waiting for rollout..."
kubectl -n "${NS}" rollout status deploy/"${DEPLOY}"

echo "==> Checking if metrics API is available (best-effort)..."
set +e
kubectl get --raw /apis/metrics.k8s.io/v1beta1 >/dev/null 2>&1
RC=$?
set -e
if [ "${RC}" -ne 0 ]; then
  echo "WARN: metrics.k8s.io not reachable. HPA may show <unknown> until metrics-server is running."
fi

echo
echo "✅ Prep complete."
echo "You must create HPA 'apache-server' in namespace '${NS}' targeting '${DEPLOY}'."

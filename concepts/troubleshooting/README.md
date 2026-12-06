# Kubernetes Troubleshooting Guide

A practical guide to diagnosing and fixing Kubernetes cluster failures for CKA preparation.

The goal is to understand:
1. What is failing?
2. How to identify the failing component?
3. Which logs and commands to inspect?
4. How to identify the root cause?
5. How to fix the issue?
6. How to verify that the cluster is healthy again?

---

# Table of Contents

- [1. Troubleshooting Methodology](#1-troubleshooting-methodology)
- [2. Control Plane Troubleshooting](#2-control-plane-troubleshooting)
- [3. etcd Troubleshooting](#3-etcd-troubleshooting)
- [4. Static Pod Troubleshooting](#4-static-pod-troubleshooting)
- [5. Worker Node Troubleshooting](#5-worker-node-troubleshooting)
- [6. Kubelet Troubleshooting](#6-kubelet-troubleshooting)
- [7. Container Runtime Troubleshooting](#7-container-runtime-troubleshooting)
- [8. Pod Troubleshooting](#8-pod-troubleshooting)
- [9. Scheduling Troubleshooting](#9-scheduling-troubleshooting)
- [10. CNI and Flannel Troubleshooting](#10-cni-and-flannel-troubleshooting)
- [11. CoreDNS and DNS Troubleshooting](#11-coredns-and-dns-troubleshooting)
- [12. Service and Networking Troubleshooting](#12-service-and-networking-troubleshooting)
- [13. Storage Troubleshooting](#13-storage-troubleshooting)
- [14. TLS and Certificate Troubleshooting](#14-tls-and-certificate-troubleshooting)
- [15. Useful Commands Reference](#15-useful-commands-reference)

---

# 1. Troubleshooting Methodology

Always investigate systematically instead of randomly restarting components.

## Step 1: Check cluster health

```bash
kubectl cluster-info
kubectl get nodes -o wide
kubectl get pods -A
```

## Step 2: Identify the failing component

```bash
kubectl get pods -n kube-system -o wide
kubectl get events -A --sort-by=.metadata.creationTimestamp
```

## Step 3: Inspect the resource

```bash
kubectl describe pod <pod-name> -n <namespace>
```

## Step 4: Check logs

```bash
kubectl logs <pod-name> -n <namespace>

kubectl logs <pod-name> \
  --previous -n <namespace>
```

## Step 5: Inspect node-level components

```bash
systemctl status kubelet
systemctl status containerd

journalctl -u kubelet -xe
journalctl -u containerd -xe

crictl ps -a
```

## Step 6: Fix and verify

After fixing the issue:

```bash
kubectl get nodes
kubectl get pods -A
kubectl get events -A
```

---

# 2. Control Plane Troubleshooting

The Kubernetes control plane consists of:

| Component | Responsibility |
|---|---|
| kube-apiserver | API requests and cluster communication |
| etcd | Stores cluster state |
| kube-scheduler | Schedules Pods |
| kube-controller-manager | Maintains desired state |

Control-plane components are commonly deployed as static Pods in kubeadm clusters.

## 2.1 API Server Failure

### Symptoms

- `kubectl get nodes` fails.
- `kubectl get pods` cannot connect to the API server.
- API server Pod is in CrashLoopBackOff.
- Connection refused on port 6443.

### Investigation

```bash
kubectl get pods -n kube-system

crictl ps -a

crictl ps -a | grep kube-apiserver
```

If the API server is unavailable, use the container runtime directly.

```bash
crictl logs <container-id>
```

Inspect the manifest:

```bash
cat /etc/kubernetes/manifests/kube-apiserver.yaml
```

Check important arguments:

```text
--advertise-address
--bind-address
--secure-port
--etcd-servers
--authorization-mode
--service-cluster-ip-range
```

Check API server port:

```bash
ss -lntp | grep 6443
```

### Common failure scenarios

**Scenario 1: Incorrect etcd endpoint**

Example:

```yaml
- --etcd-servers=https://127.0.0.1:2378
```

But etcd listens on 2379.

Fix the endpoint in the API server manifest.

**Scenario 2: Invalid argument**

Example:

```yaml
- --authorization-modes=Node,RBAC
```

The correct argument is:

```yaml
- --authorization-mode=Node,RBAC
```

**Scenario 3: Certificate problems**

Inspect certificate files and their validity:

```bash
openssl x509 -in /etc/kubernetes/pki/apiserver.crt \
  -noout -dates -subject
```

### Verification

```bash
kubectl get nodes
kubectl get pods -n kube-system
```

---

## 2.2 Scheduler Failure

### Symptoms

- Pods remain in Pending.
- Scheduler Pod is CrashLoopBackOff.
- New Pods are not assigned to nodes.

### Investigation

```bash
kubectl get pods -n kube-system | grep scheduler

kubectl describe pod <pod-name> -n kube-system

crictl ps -a | grep scheduler

crictl logs <container-id>
```

Inspect the manifest:

```bash
cat /etc/kubernetes/manifests/kube-scheduler.yaml
```

Check:

- Incorrect command-line arguments.
- Incorrect kubeconfig.
- Certificate paths.
- File mounts.
- Resource requests.
- Health probe configuration.

### Example failure

Scheduler Pod has an invalid configuration or cannot authenticate to the API server.

Fix the relevant manifest or configuration.

### Verification

```bash
kubectl get pods -n kube-system
kubectl get pods -o wide
```

Create a test Pod and verify that NODE is assigned.

---

## 2.3 Controller Manager Failure

### Symptoms

- ReplicaSets do not create Pods.
- Deployments do not reach desired replicas.
- Node-related controllers do not work.
- Controller Manager is CrashLoopBackOff.

### Investigation

```bash
crictl ps -a | grep controller

crictl logs <container-id>

cat /etc/kubernetes/manifests/kube-controller-manager.yaml
```

Inspect:

- `--kubeconfig`
- `--cluster-signing-cert-file`
- `--cluster-signing-key-file`
- `--service-account-private-key-file`
- Resource requests and limits.

### Verification

```bash
kubectl get deployments -A
kubectl get replicasets -A
kubectl get pods -A
```

---

# 3. etcd Troubleshooting

etcd is the key-value database that stores Kubernetes cluster state.

## Symptoms

- API server cannot connect to etcd.
- API server crashes.
- Cluster operations fail.
- etcd Pod is unhealthy.

## Investigation

```bash
kubectl get pods -n kube-system | grep etcd

crictl ps -a | grep etcd

crictl logs <etcd-container-id>
```

Inspect the manifest:

```bash
cat /etc/kubernetes/manifests/etcd.yaml
```

Important arguments:

```text
--name
--data-dir
--listen-client-urls
--advertise-client-urls
--initial-advertise-peer-urls
--listen-peer-urls
--initial-cluster
```

## Check etcd health

For a kubeadm cluster, use the appropriate etcd client certificates:

```bash
ETCDCTL_API=3 etcdctl \
  --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key \
  endpoint health
```

Check endpoint status:

```bash
ETCDCTL_API=3 etcdctl \
  --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key \
  endpoint status --write-out=table
```

Check members:

```bash
ETCDCTL_API=3 etcdctl \
  --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key \
  member list
```

## Common failures

- Wrong data directory.
- Incorrect client or peer URLs.
- Expired certificates.
- Incorrect peer configuration.
- Disk space exhaustion.
- Corrupted data directory.
- etcd process not running.

Always verify the actual certificate paths and endpoint configuration from the manifest before executing commands.

---

# 4. Static Pod Troubleshooting

Static Pods are managed directly by kubelet rather than by the API server.

In kubeadm clusters, control-plane components are usually static Pods.

## Location

```bash
ls -l /etc/kubernetes/manifests/
```

Expected files:

```text
etcd.yaml
kube-apiserver.yaml
kube-controller-manager.yaml
kube-scheduler.yaml
```

## How static Pods work

1. systemd starts kubelet.
2. kubelet reads the static Pod manifest directory.
3. kubelet creates containers through the container runtime.
4. Containers run independently of API server availability.
5. kubelet monitors the manifests and recreates containers when necessary.

## Investigation

```bash
systemctl status kubelet

crictl pods

crictl ps -a

crictl logs <container-id>
```

Inspect the manifest:

```bash
cat /etc/kubernetes/manifests/kube-apiserver.yaml
```

## Important

Do not depend on `kubectl apply` to repair a static Pod when the API server is unavailable.

Edit the appropriate manifest on the node. Kubelet will detect the change and recreate the container.

Verify:

```bash
crictl ps -a

kubectl get pods -n kube-system
```

---

# 5. Worker Node Troubleshooting

## Symptoms

- Node is NotReady.
- Pods cannot be scheduled.
- Node has stopped reporting status.
- Pods are stuck in ContainerCreating.

## Investigation

```bash
kubectl get nodes -o wide

kubectl describe node <node-name>
```

Check node conditions:

- Ready
- MemoryPressure
- DiskPressure
- PIDPressure
- NetworkUnavailable

Check services on the affected node:

```bash
systemctl status kubelet
systemctl status containerd
```

Check logs:

```bash
journalctl -u kubelet -xe

journalctl -u containerd -xe
```

Check disk and memory:

```bash
df -h

free -m

top

df -i
```

Check node networking:

```bash
ip addr

ip route

ip link
```

## Common reasons for NotReady

| Reason | Investigation |
|---|---|
| Kubelet stopped | `systemctl status kubelet` |
| Container runtime stopped | `systemctl status containerd` |
| CNI missing | Inspect `/etc/cni/net.d/` |
| Disk pressure | `df -h` |
| Memory pressure | `free -m` |
| Certificate expired | `openssl x509` |
| Network failure | `ip route`, `ip addr` |

---

# 6. Kubelet Troubleshooting

Kubelet is responsible for managing Pods on a node.

## Check status

```bash
systemctl status kubelet
```

## Check logs

```bash
journalctl -u kubelet -xe

journalctl -u kubelet -f
```

## Check startup configuration

```bash
systemctl cat kubelet

ps aux | grep kubelet

cat /var/lib/kubelet/config.yaml
```

Inspect:

- kubelet configuration.
- Bootstrap kubeconfig.
- Node kubeconfig.
- API server endpoint.
- Certificate paths.
- Container runtime endpoint.
- Static Pod manifest directory.

## Common failures

- Invalid kubelet configuration.
- Missing kubeconfig.
- Expired client certificate.
- Incorrect container runtime socket.
- Missing CNI configuration.
- API server connectivity issues.

## Restart

Only after correcting the underlying problem:

```bash
systemctl restart kubelet
```

Verify:

```bash
systemctl status kubelet

kubectl get nodes
```

---

# 7. Container Runtime Troubleshooting

Kubernetes uses a container runtime such as containerd.

## Check runtime

```bash
systemctl status containerd

journalctl -u containerd -xe
```

## Check containers

```bash
crictl info

crictl pods

crictl ps -a

crictl images
```

## Inspect a container

```bash
crictl inspect <container-id>

crictl logs <container-id>
```

## Common issues

- containerd is stopped.
- Incorrect CRI socket.
- Runtime configuration errors.
- Image pull failures.
- Incorrect cgroup configuration.
- Disk exhaustion.

Check runtime endpoint:

```bash
crictl info
```

Typical containerd socket:

```text
unix:///run/containerd/containerd.sock
```

---

# 8. Pod Troubleshooting

## Common Pod states

| Status | Possible reason |
|---|---|
| Pending | Scheduling constraints or resource shortage |
| ContainerCreating | Volume, CNI or runtime issue |
| ImagePullBackOff | Image pull failure |
| ErrImagePull | Invalid image or registry issue |
| CrashLoopBackOff | Container repeatedly crashes |
| CreateContainerConfigError | Invalid configuration |
| Evicted | Node resource pressure |
| Init:Error | Init container failure |

## General investigation

```bash
kubectl get pods -A -o wide

kubectl describe pod <pod-name> -n <namespace>

kubectl logs <pod-name> -n <namespace>

kubectl logs <pod-name> --previous -n <namespace>

kubectl get events -n <namespace>
```

## ImagePullBackOff

Check:

- Image name.
- Image tag.
- Registry access.
- ImagePullSecrets.

```bash
kubectl describe pod <pod-name>
```

## CrashLoopBackOff

Check logs:

```bash
kubectl logs <pod-name> --previous
```

Check:

- Application errors.
- Startup command.
- Environment variables.
- ConfigMaps and Secrets.
- Liveness probes.
- Resource limits.

## ContainerCreating

Check:

- CNI configuration.
- Container runtime.
- PVC binding.
- Volume mounts.
- Node conditions.

---

# 9. Scheduling Troubleshooting

A Pod can remain Pending even when the cluster is healthy.

## Investigation

```bash
kubectl describe pod <pod-name>
```

Look at the Events section.

## Common causes

### Insufficient CPU or memory

```bash
kubectl describe nodes

kubectl top nodes

kubectl top pods -A
```

### Taints and tolerations

```bash
kubectl describe node <node-name>
```

Check Pod tolerations:

```bash
kubectl get pod <pod-name> -o yaml
```

### Node selector

```bash
kubectl get nodes --show-labels
```

### Node affinity

Inspect:

```bash
kubectl get pod <pod-name> -o yaml
```

### Other causes

- Node affinity mismatch.
- Pod affinity or anti-affinity mismatch.
- Untolerated taints.
- PersistentVolume unavailable.
- PVC not bound.
- Node selector mismatch.
- Pod topology spread constraints.

## Verification

```bash
kubectl get pods -o wide

kubectl describe pod <pod-name>
```

---

# 10. CNI and Flannel Troubleshooting

The Container Network Interface (CNI) is responsible for configuring Pod networking.

## Check CNI files

```bash
ls -l /etc/cni/net.d/

ls -l /opt/cni/bin/
```

Check configuration:

```bash
cat /etc/cni/net.d/*
```

## Check Flannel

```bash
kubectl get pods -n kube-flannel

kubectl get pods -n kube-system -o wide
```

Inspect logs:

```bash
kubectl logs <flannel-pod> -n kube-flannel
```

Inspect ConfigMap:

```bash
kubectl get configmap -n kube-flannel

kubectl describe configmap kube-flannel-cfg \
  -n kube-flannel
```

Check Pod CIDR:

```bash
kubectl get nodes \
  -o custom-columns=NAME:.metadata.name,PODCIDR:.spec.podCIDR
```

Check interfaces and routes:

```bash
ip addr

ip route

ip link
```

## Common failures

- Missing CNI binaries.
- Missing CNI configuration.
- Flannel Pod CrashLoopBackOff.
- Incorrect Pod CIDR.
- Flannel ConfigMap mismatch.
- Incorrect network interface.
- Missing kernel modules or sysctl settings.

## Verification

```bash
kubectl get nodes

kubectl get pods -A -o wide
```

Create test Pods on different nodes and verify Pod-to-Pod connectivity.

---

# 11. CoreDNS and DNS Troubleshooting

CoreDNS provides DNS resolution inside Kubernetes.

## Check CoreDNS

```bash
kubectl get pods -n kube-system -l k8s-app=kube-dns

kubectl get svc -n kube-system
```

Inspect logs:

```bash
kubectl logs -n kube-system \
  -l k8s-app=kube-dns
```

Check ConfigMap:

```bash
kubectl get configmap coredns -n kube-system -o yaml
```

## DNS testing

Create a temporary test Pod:

```bash
kubectl run dns-test \
  --image=busybox:1.36 \
  --restart=Never \
  --command -- sleep 3600
```

Test Kubernetes DNS:

```bash
kubectl exec dns-test -- \
  nslookup kubernetes.default
```

Test a Service:

```bash
kubectl exec dns-test -- \
  nslookup <service-name>.<namespace>.svc.cluster.local
```

Inspect resolver configuration:

```bash
kubectl exec dns-test -- cat /etc/resolv.conf
```

## Common failures

- CoreDNS Pod not running.
- CoreDNS Service missing.
- Incorrect CoreDNS ConfigMap.
- NetworkPolicy blocking DNS.
- CNI networking failure.
- Incorrect Pod DNS configuration.

---

# 12. Service and Networking Troubleshooting

## Service not accessible

Check Service:

```bash
kubectl get svc -A

kubectl describe svc <service-name>
```

Check selectors:

```bash
kubectl get svc <service-name> -o yaml
```

Check endpoints:

```bash
kubectl get endpoints <service-name>

kubectl get endpointslices
```

If endpoints are empty, investigate the Service selector and Pod labels.

## Pod connectivity

```bash
kubectl get pods -o wide
```

Test from a temporary debugging Pod:

```bash
kubectl run net-test \
  --image=busybox:1.36 \
  --restart=Never \
  --command -- sleep 3600
```

Test connectivity:

```bash
kubectl exec net-test -- \
  wget -qO- http://<service-name>:<port>
```

## NetworkPolicy

```bash
kubectl get networkpolicy -A

kubectl describe networkpolicy <policy-name>
```

Check:

- Pod selector.
- Ingress rules.
- Egress rules.
- Namespace selectors.
- Ports and protocols.
- DNS egress rules.

Remember: NetworkPolicies only have an effect when the installed network plugin supports them.

---

# 13. Storage Troubleshooting

## PVC Pending

```bash
kubectl get pv

kubectl get pvc -A

kubectl describe pvc <pvc-name>
```

Check StorageClass:

```bash
kubectl get storageclass

kubectl describe storageclass <storageclass-name>
```

Common causes:

- No matching PV.
- StorageClass missing.
- Incorrect access mode.
- Requested capacity unavailable.
- Provisioner failure.
- Volume topology mismatch.

## Pod unable to mount volume

```bash
kubectl describe pod <pod-name>

kubectl describe pvc <pvc-name>
```

Check Events for:
- FailedMount.
- FailedAttachVolume.
- ProvisioningFailed.

## Verification

```bash
kubectl get pv

kubectl get pvc

kubectl get pods -o wide
```

---

# 14. TLS and Certificate Troubleshooting

Kubernetes uses certificates for secure communication between components.

## Check certificate expiration

```bash
kubeadm certs check-expiration
```

Inspect individual certificates:

```bash
openssl x509 \
  -in /etc/kubernetes/pki/apiserver.crt \
  -noout -dates -subject -issuer
```

## Check certificate details

```bash
openssl x509 \
  -in <certificate-file> \
  -text -noout
```

## Check kubeconfig

```bash
kubectl config view --raw
```

Check client certificate information:

```bash
openssl x509 \
  -in <client-certificate> \
  -noout -dates -subject
```

## Common problems

- Expired client certificate.
- Expired API server certificate.
- Incorrect certificate authority.
- Certificate hostname mismatch.
- Incorrect certificate path.
- Incorrect kubeconfig credentials.

## Verification

```bash
kubectl get nodes

kubectl get pods -A
```

---

# 15. Useful Commands Reference

## Cluster

```bash
kubectl cluster-info
kubectl get nodes -o wide
kubectl get pods -A
kubectl get events -A
```

## Pods

```bash
kubectl get pods -A -o wide
kubectl describe pod <pod-name>
kubectl logs <pod-name>
kubectl logs <pod-name> --previous
```

## Nodes

```bash
kubectl describe node <node-name>
kubectl top nodes
kubectl top pods -A
```

## System services

```bash
systemctl status kubelet
systemctl status containerd

journalctl -u kubelet -xe
journalctl -u containerd -xe
```

## Container runtime

```bash
crictl ps -a
crictl pods
crictl images
crictl logs <container-id>
crictl inspect <container-id>
```

## Networking

```bash
ip addr
ip route
ip link
ss -lntp
```

## Control plane

```bash
ls -l /etc/kubernetes/manifests/

crictl ps -a

kubectl get pods -n kube-system
```

---

# Troubleshooting Golden Rule

Always follow this sequence:

```text
Identify the symptom
       |
       v
Check Kubernetes resources
       |
       v
Describe the failing resource
       |
       v
Inspect events and logs
       |
       v
Check node-level services
       |
       v
Inspect configuration and manifests
       |
       v
Identify root cause
       |
       v
Apply the minimum required fix
       |
       v
Verify cluster health
```

**Remember:** In CKA, troubleshooting is not about restarting everything. It is about identifying the exact component that is failing, understanding why it is failing, and fixing it without introducing additional problems.

Happy Troubleshooting! 🚀


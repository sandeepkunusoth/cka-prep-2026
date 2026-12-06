# Kubernetes Control Plane

A detailed guide to Kubernetes control-plane components, their responsibilities, communication flow, configuration, startup arguments and troubleshooting.

## Table of Contents

1. [Introduction](#1-introduction)
2. [Control Plane Architecture](#2-control-plane-architecture)
3. [kube-apiserver](#3-kube-apiserver)
4. [etcd](#4-etcd)
5. [kube-scheduler](#5-kube-scheduler)
6. [kube-controller-manager](#6-kube-controller-manager)
7. [Cloud Controller Manager](#7-cloud-controller-manager)
8. [How Control Plane Components Communicate](#8-how-control-plane-components-communicate)
9. [Static Pods](#9-static-pods)
10. [Control Plane Configuration Files](#10-control-plane-configuration-files)
11. [Important Startup Arguments](#11-important-startup-arguments)
12. [Control Plane Startup Process](#12-control-plane-startup-process)
13. [Control Plane Failure Scenarios](#13-control-plane-failure-scenarios)
14. [Monitoring and Health Checks](#14-monitoring-and-health-checks)
15. [Important Commands](#15-important-commands)
16. [CKA Revision Questions](#16-cka-revision-questions)
17. [Official Documentation](#17-official-documentation)

---

# 1. Introduction

The Kubernetes Control Plane is responsible for managing the overall state of a Kubernetes cluster.

It makes decisions about:
- Which node should run a Pod.
- How many replicas should exist.
- Whether a node is healthy.
- How cluster resources should be reconciled.
- How API requests are processed.
- How cluster state is stored.

The control plane continuously works to maintain the desired state defined by users.

For example:

If a Deployment specifies three replicas, Kubernetes ensures that three Pods are running.

If one Pod crashes, the control plane detects the difference between the desired state and actual state and takes corrective action.

## Main Components

| Component | Responsibility |
|---|---|
| kube-apiserver | Exposes the Kubernetes API |
| etcd | Stores cluster state |
| kube-scheduler | Assigns Pods to nodes |
| kube-controller-manager | Runs Kubernetes controllers |
| cloud-controller-manager | Integrates Kubernetes with cloud providers |

---

# 2. Control Plane Architecture

The following diagram shows the major control-plane components.

```text
                  kubectl
                     |
                     |
                     v
             +---------------+
             | kube-apiserver|
             +---------------+
                     |
          +----------+----------+
          |          |          |
          v          v          v
       +------+  +---------+ +------------------+
       | etcd |  |Scheduler| |Controller Manager|
       +------+  +---------+ +------------------+
                     |          |
                     |          |
                     v          v
                Node Binding  Controllers
                     |
                     v
               Worker Nodes
```

Important points:

- The API server is the central communication interface.
- etcd stores persistent cluster state.
- The scheduler assigns Pods to nodes.
- Controllers continuously reconcile cluster state.
- Components generally communicate through the Kubernetes API server.

---

# 3. kube-apiserver

## 3.1 What is kube-apiserver?

The kube-apiserver is the central entry point for Kubernetes API operations.

It exposes the Kubernetes API and processes requests from:
- kubectl
- Kubernetes controllers
- Scheduler
- Kubelet
- Other Kubernetes clients

It is responsible for:
- Authentication.
- Authorization.
- Admission control.
- API request validation.
- Resource persistence through etcd.

## 3.2 API Request Processing Flow

When a user executes:

```bash
kubectl create deployment nginx --image=nginx
```

The following happens:

1. kubectl sends an HTTP request to the API server.
2. API server authenticates the request.
3. Authorization checks whether the user can create Deployments.
4. Admission controllers process applicable policies.
5. API server validates the resource.
6. The resource is persisted in etcd.
7. API server returns the response.

Note: The Deployment controller subsequently creates a ReplicaSet, which creates Pods.

## 3.3 Important API Server Arguments

Configuration is generally available in:

```text
/etc/kubernetes/manifests/kube-apiserver.yaml
```

Important arguments:

| Argument | Purpose |
|---|---|
| `--advertise-address` | Address advertised by API server |
| `--bind-address` | Local address to bind |
| `--secure-port` | HTTPS listening port |
| `--etcd-servers` | etcd endpoints |
| `--client-ca-file` | Client certificate CA |
| `--tls-cert-file` | API server TLS certificate |
| `--tls-private-key-file` | API server private key |
| `--authorization-mode` | Authorization modes |
| `--service-cluster-ip-range` | Service IP range |
| `--service-account-issuer` | Service account token issuer |
| `--enable-admission-plugins` | Enabled admission plugins |

Example:

```yaml
spec:
  containers:
  - name: kube-apiserver
    image: registry.k8s.io/kube-apiserver:v1.xx.x
    command:
    - kube-apiserver
    - --advertise-address=192.168.1.10
    - --secure-port=6443
    - --etcd-servers=https://127.0.0.1:2379
    - --authorization-mode=Node,RBAC
```

## 3.4 API Server Port

Default secure port:

```text
6443
```

Check:

```bash
ss -lntp | grep 6443
```

Check API health:

```bash
kubectl get --raw='/livez?verbose'
kubectl get --raw='/readyz?verbose'
```

## 3.5 API Server Troubleshooting

Symptoms:
- kubectl cannot connect.
- Connection refused.
- API server Pod is crashing.
- API requests are failing.

Investigation:

```bash
kubectl get pods -n kube-system

crictl ps -a | grep kube-apiserver

crictl logs <container-id>

cat /etc/kubernetes/manifests/kube-apiserver.yaml

journalctl -u kubelet -xe

ss -lntp | grep 6443
```

Common root causes:
- Incorrect etcd endpoint.
- Expired certificates.
- Incorrect API server arguments.
- Invalid manifest.
- etcd unavailable.
- Port conflict.
- Missing certificate files.

---

# 4. etcd

etcd is a distributed, consistent key-value store used to persist Kubernetes cluster state.

It stores information such as:
- Pods
- Deployments
- ConfigMaps
- Secrets
- Services
- Nodes
- Cluster configuration

Refer to the separate `concepts/etcd/README.md` for detailed coverage of etcd architecture, Raft, snapshots and recovery.

## Important etcd information

| Property | Default in kubeadm |
|---|---|
| Client port | 2379 |
| Peer port | 2380 |
| Data directory | `/var/lib/etcd` |
| Manifest | `/etc/kubernetes/manifests/etcd.yaml` |

Important arguments:

```text
--name
--data-dir
--listen-client-urls
--advertise-client-urls
--listen-peer-urls
--initial-advertise-peer-urls
--initial-cluster
```

Check etcd:

```bash
kubectl get pods -n kube-system | grep etcd

crictl ps -a | grep etcd

crictl logs <etcd-container-id>
```

---

# 5. kube-scheduler

## 5.1 What is kube-scheduler?

The kube-scheduler is responsible for selecting an appropriate worker node for newly created Pods that do not yet have a node assigned.

It does not directly start containers.

Instead, it selects a node and communicates the scheduling decision through the API server.

## 5.2 Scheduling Workflow

```text
          Pod Created
               |
               v
        API Server
               |
               v
          etcd stores
          Pod object
               |
               v
        kube-scheduler
               |
               v
       Filter candidate nodes
               |
               v
        Score candidate nodes
               |
               v
        Select best node
               |
               v
       Bind Pod to node
               |
               v
          API Server
               |
               v
       Kubelet on node
               |
               v
       Container Runtime
               |
               v
          Pod Running
```

## 5.3 Scheduling Phases

### Filtering

Removes nodes that cannot run the Pod.

Examples:
- Insufficient CPU.
- Insufficient memory.
- Node selector mismatch.
- Untolerated taints.
- Volume topology constraints.

### Scoring

Ranks the remaining eligible nodes based on scheduling preferences and scoring plugins.

### Binding

The selected node is recorded in the Pod's scheduling information through the API server.

## 5.4 Scheduler Configuration

Manifest:

```text
/etc/kubernetes/manifests/kube-scheduler.yaml
```

Important arguments:

```text
--kubeconfig
--authentication-kubeconfig
--authorization-kubeconfig
--leader-elect
--config
```

Example:

```yaml
spec:
  containers:
  - name: kube-scheduler
    command:
    - kube-scheduler
    - --kubeconfig=/etc/kubernetes/scheduler.conf
    - --leader-elect=true
```

## 5.5 Troubleshooting

Symptoms:
- Pods remain Pending.
- Pods have no assigned node.
- Scheduler is not running.

Commands:

```bash
kubectl get pods -n kube-system | grep scheduler

kubectl describe pod <pod-name>

kubectl get pods -o wide

crictl ps -a | grep scheduler

crictl logs <container-id>

cat /etc/kubernetes/manifests/kube-scheduler.yaml
```

Remember: A Pending Pod does not automatically mean the scheduler is broken. Check the Pod's events first.

---

# 6. kube-controller-manager

## 6.1 What is kube-controller-manager?

The controller manager runs Kubernetes controllers that continuously monitor the cluster and reconcile actual state with desired state.

Example:

Desired state:

```yaml
spec:
  replicas: 3
```

Actual state:

```text
2 Pods Running
1 Pod Missing
```

The ReplicaSet controller detects the difference and creates another Pod.

## 6.2 Important Controllers

| Controller | Responsibility |
|---|---|
| Node Controller | Monitors node health |
| ReplicaSet Controller | Maintains desired Pod replicas |
| Deployment Controller | Manages Deployment updates |
| Job Controller | Manages Jobs |
| EndpointSlice Controller | Maintains EndpointSlices |
| ServiceAccount Controller | Manages ServiceAccounts and related resources |

## 6.3 Reconciliation Loop

```text
        Observe actual state
                 |
                 v
        Compare desired state
                 |
                 v
          Difference found?
                 |
           +-----+-----+
           |           |
          Yes          No
           |           |
           v           v
      Take action    Wait
           |
           v
       Observe again
```

## 6.4 Important Arguments

Manifest:

```text
/etc/kubernetes/manifests/kube-controller-manager.yaml
```

Important arguments:

```text
--kubeconfig
--cluster-signing-cert-file
--cluster-signing-key-file
--service-account-private-key-file
--root-ca-file
--leader-elect
```

## 6.5 Troubleshooting

```bash
kubectl get pods -n kube-system | grep controller

crictl ps -a | grep controller

crictl logs <container-id>

cat /etc/kubernetes/manifests/kube-controller-manager.yaml

kubectl get deployments -A

kubectl get replicasets -A
```

Common issues:
- Invalid kubeconfig.
- Certificate problems.
- Invalid arguments.
- Controller-manager not running.
- API server connectivity issues.

---

# 7. Cloud Controller Manager

The Cloud Controller Manager integrates Kubernetes with cloud infrastructure providers.

Responsibilities include:
- Node lifecycle integration.
- Cloud route management.
- Load balancer integration.
- Cloud-specific resource management.

It allows cloud-specific logic to operate independently of the core Kubernetes controller manager.

Not every cluster uses an in-tree or separately deployed cloud controller manager. The implementation depends on the cloud provider and cluster configuration.

---

# 8. How Control Plane Components Communicate

The API server is the central communication interface.

Examples:

| Component | Interaction |
|---|---|
| kubectl | Sends API requests to API server |
| Scheduler | Watches Pods and submits binding decisions |
| Controller Manager | Watches resources and updates desired state |
| Kubelet | Watches assigned Pods and reports status |
| etcd | Stores persistent cluster state |

Important:

- Scheduler does not directly start containers.
- Controller Manager does not directly start containers.
- Kubelet communicates with the API server.
- API server communicates with etcd for persistent state operations.

---

# 9. Static Pods

In kubeadm clusters, control-plane components are commonly deployed as static Pods.

Static Pods are managed directly by kubelet.

Manifest directory:

```text
/etc/kubernetes/manifests/
```

Typical files:

```text
etcd.yaml
kube-apiserver.yaml
kube-controller-manager.yaml
kube-scheduler.yaml
```

Check:

```bash
ls -l /etc/kubernetes/manifests/
```

How they work:

1. Kubelet reads the manifest directory.
2. Kubelet detects static Pod definitions.
3. Kubelet asks the container runtime to create containers.
4. Kubelet monitors the containers.
5. Changes to manifests trigger reconciliation.

Important distinction:

Static Pods are not created through the normal Deployment or ReplicaSet controllers.

A mirror Pod may appear in the API server to represent a static Pod, but the local kubelet manages the actual static Pod.

---

# 10. Control Plane Configuration Files

Common paths in kubeadm-based clusters:

| Path | Purpose |
|---|---|
| `/etc/kubernetes/manifests/` | Static Pod manifests |
| `/etc/kubernetes/pki/` | Certificates and keys |
| `/etc/kubernetes/admin.conf` | Administrator kubeconfig |
| `/etc/kubernetes/controller-manager.conf` | Controller manager kubeconfig |
| `/etc/kubernetes/scheduler.conf` | Scheduler kubeconfig |
| `/var/lib/kubelet/config.yaml` | Kubelet configuration |

Inspect:

```bash
ls -l /etc/kubernetes/

ls -l /etc/kubernetes/manifests/

ls -l /etc/kubernetes/pki/
```

---

# 11. Important Startup Arguments

| Component | Argument | Meaning |
|---|---|---|
| API Server | `--advertise-address` | Advertised API server address |
| API Server | `--bind-address` | Address to bind |
| API Server | `--secure-port` | HTTPS port |
| API Server | `--etcd-servers` | etcd endpoints |
| etcd | `--listen-client-urls` | Client listening URLs |
| etcd | `--advertise-client-urls` | Advertised client URLs |
| etcd | `--listen-peer-urls` | Peer listening URLs |
| etcd | `--initial-advertise-peer-urls` | Advertised peer URLs |
| Scheduler | `--kubeconfig` | Scheduler credentials |
| Controller Manager | `--kubeconfig` | Controller manager credentials |

When troubleshooting, always inspect the actual manifest rather than relying on memorized defaults.

---

# 12. Control Plane Startup Process

In a kubeadm cluster, the control-plane components run as static Pods.

A simplified startup sequence:

1. The operating system boots.
2. Container runtime starts.
3. Kubelet starts through systemd.
4. Kubelet reads its configuration.
5. Kubelet watches the static Pod manifest directory.
6. etcd and other static Pod containers are started.
7. API server becomes available.
8. Scheduler and controller manager connect to the API server.
9. The cluster begins normal operation.

The exact startup ordering can vary because components retry connections until their dependencies become available.

---

# 13. Control Plane Failure Scenarios

| Failure | Symptoms | First place to investigate |
|---|---|---|
| API Server | kubectl unavailable | API server logs and port 6443 |
| etcd | API requests fail | etcd health and logs |
| Scheduler | Pods remain unscheduled | Scheduler logs and Pod events |
| Controller Manager | Controllers stop reconciling | Controller manager logs |
| Certificates | TLS errors | Certificate validity and kubeconfig |
| Kubelet | Static Pods disappear | Kubelet service and logs |
| Container Runtime | Containers cannot start | containerd and CRI |

General troubleshooting commands:

```bash
kubectl get nodes

kubectl get pods -n kube-system

crictl ps -a

journalctl -u kubelet -xe

journalctl -u containerd -xe

ls -l /etc/kubernetes/manifests/
```

---

# 14. Monitoring and Health Checks

## API Server

```bash
kubectl get --raw='/livez?verbose'

kubectl get --raw='/readyz?verbose'
```

## Scheduler and Controller Manager

Check their component Pods and logs:

```bash
kubectl get pods -n kube-system

kubectl logs <scheduler-pod> -n kube-system

kubectl logs <controller-manager-pod> -n kube-system
```

## etcd

Use etcdctl to inspect endpoint health and status.

See `concepts/etcd/README.md`.

## Node Health

```bash
kubectl get nodes

kubectl describe node <node-name>

systemctl status kubelet
```

---

# 15. Important Commands

```bash
# Control plane Pods
kubectl get pods -n kube-system -o wide

# Inspect API server
crictl ps -a | grep kube-apiserver

# Inspect scheduler
crictl ps -a | grep kube-scheduler

# Inspect controller manager
crictl ps -a | grep kube-controller-manager

# Inspect etcd
crictl ps -a | grep etcd

# Read container logs
crictl logs <container-id>

# Inspect static Pod manifests
ls -l /etc/kubernetes/manifests/

# Kubelet logs
journalctl -u kubelet -xe

# Check API server port
ss -lntp | grep 6443

# Cluster health
kubectl get nodes
kubectl get pods -A
```

---

# 16. CKA Revision Questions

These questions should be practised separately in the `questions/` directory.

1. What happens internally when a Deployment is created?
2. What is the responsibility of kube-apiserver?
3. What happens if etcd becomes unavailable?
4. What is the difference between scheduler and controller manager?
5. Does the scheduler create containers?
6. How does kubelet know which Pods to run?
7. What are static Pods?
8. Why do control-plane components run as static Pods in kubeadm?
9. What happens if kube-scheduler crashes?
10. What happens if kube-controller-manager crashes?
11. How do Kubernetes controllers maintain desired state?
12. What is the difference between liveness and readiness probes?
13. How does the API server authenticate and authorize requests?
14. What is the purpose of admission controllers?
15. How does the API server communicate with etcd?

---

# 17. Official Documentation

- [Kubernetes Components](https://kubernetes.io/docs/concepts/overview/components/)
- [Kubernetes Architecture](https://kubernetes.io/docs/concepts/architecture/)
- [kube-apiserver](https://kubernetes.io/docs/reference/command-line-tools-reference/kube-apiserver/)
- [kube-scheduler](https://kubernetes.io/docs/reference/command-line-tools-reference/kube-scheduler/)
- [kube-controller-manager](https://kubernetes.io/docs/reference/command-line-tools-reference/kube-controller-manager/)
- [Static Pods](https://kubernetes.io/docs/concepts/workloads/pods/static-pods/)
- [Cloud Controller Manager](https://kubernetes.io/docs/concepts/architecture/cloud-controller/)

---

## Key Takeaway

The Kubernetes control plane is responsible for managing cluster state.

- API Server: Entry point for Kubernetes API operations.
- etcd: Persistent cluster state.
- Scheduler: Selects nodes for Pods.
- Controller Manager: Reconciles actual and desired state.
- Kubelet: Runs and monitors Pods on worker nodes.

**Understand the communication flow between these components. It is essential for both Kubernetes administration and troubleshooting.**


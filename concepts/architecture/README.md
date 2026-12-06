# Kubernetes Architecture

## 1. Introduction

Kubernetes is an open-source container orchestration platform used to deploy, scale, manage and maintain containerized applications.

It follows a declarative model where users define the desired state, and Kubernetes continuously works to maintain that state.

## 2. High-Level Architecture

A Kubernetes cluster consists of two major parts:

1. Control Plane
2. Worker Nodes

### Control Plane

Responsible for managing the overall cluster state and making scheduling and orchestration decisions.

Components:

- kube-apiserver
- etcd
- kube-scheduler
- kube-controller-manager
- cloud-controller-manager (when applicable)

### Worker Node

Responsible for running application workloads.

Components:

- kubelet
- kube-proxy (when used)
- Container Runtime (containerd, CRI-O)

## 3. Control Plane Components

### kube-apiserver

- Entry point for Kubernetes API requests.
- Exposes the Kubernetes API.
- Authenticates and authorizes requests.
- Performs admission control.
- Validates and persists resource changes through etcd.

### etcd

- Distributed key-value store.
- Stores Kubernetes cluster state.
- Maintains persistent cluster configuration and resource data.
- Uses Raft consensus for replicated clusters.

### kube-scheduler

- Watches for unscheduled Pods.
- Filters nodes based on scheduling requirements.
- Scores eligible nodes.
- Selects a node for the Pod.

### kube-controller-manager

Runs controllers that continuously compare actual state with desired state.

Examples:

- Node Controller
- Deployment Controller
- ReplicaSet Controller
- Job Controller
- EndpointSlice Controller

## 4. Worker Node Components

### kubelet

- Communicates with the API server.
- Ensures assigned Pods are running.
- Monitors containers.
- Reports node and Pod status.

### Container Runtime

Responsible for pulling images and running containers.

Examples:

- containerd
- CRI-O

### kube-proxy

- Implements Service networking rules when deployed.
- Uses supported packet-filtering mechanisms such as iptables or IPVS.

Note: Some clusters use alternative implementations such as eBPF-based Service networking.

## 5. How Kubernetes Works

Example: Creating a Deployment with three replicas.

1. User submits a Deployment manifest.
2. API server receives and validates the request.
3. Desired state is persisted in etcd.
4. Deployment Controller observes the new Deployment.
5. ReplicaSet Controller ensures three Pods are created.
6. Scheduler assigns Pods to suitable nodes.
7. Kubelet on each selected node receives the Pod assignment.
8. Container runtime starts the containers.
9. Kubelet reports Pod status.
10. Controllers continuously reconcile actual state with desired state.

## 6. Important Concepts

- Declarative configuration
- Desired state and actual state
- Reconciliation loops
- Control plane
- Worker node
- Kubernetes API
- Controllers
- Scheduling
- Container runtime

## 7. Important Commands

```bash
# Cluster information
kubectl cluster-info

# Nodes
kubectl get nodes -o wide

# System components
kubectl get pods -n kube-system -o wide

# API resources
kubectl api-resources

# API discovery
kubectl explain pod

# Cluster events
kubectl get events -A

# Node information
kubectl describe node <node-name>
```

## 8. Important Configuration Locations

```text
/etc/kubernetes/manifests/
/etc/kubernetes/pki/
/etc/kubernetes/admin.conf
/var/lib/kubelet/
/etc/containerd/
/etc/cni/net.d/
/opt/cni/bin/
```

These are common paths in kubeadm-based Linux clusters. Other Kubernetes distributions may use different paths.

## 9. Common Questions

1. What are the main components of Kubernetes?
2. What happens when a Deployment is created?
3. What is the role of etcd?
4. How does the scheduler select a node?
5. What is a reconciliation loop?
6. How does kubelet communicate with the API server?
7. What happens when a worker node becomes NotReady?
8. What are static Pods?
9. What is the difference between the control plane and worker node?
10. What happens when the API server becomes unavailable?

## 10. Official Documentation

- https://kubernetes.io/docs/concepts/architecture/
- https://kubernetes.io/docs/concepts/overview/
- https://kubernetes.io/docs/concepts/overview/components/


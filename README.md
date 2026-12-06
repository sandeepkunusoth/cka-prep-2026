# CKA (Certified Kubernetes Administrator) – Preparation Guide 🚀

A collection of hands-on Kubernetes exercises, notes, commands, troubleshooting scenarios, and useful resources for preparing for the **Certified Kubernetes Administrator (CKA)** certification.

This repository is intended to help anyone preparing for CKA through practical, command-line-based learning rather than relying only on theory.

**My goal:** Understand how Kubernetes works internally, gain confidence in cluster administration, and become comfortable troubleshooting real-world Kubernetes problems.

📌 **Repository:** [cka-prep-2026](https://github.com/sandeepkunusoth/cka-prep-2026)

---

## 📚 Table of Contents

- [About CKA](#about-cka)
- [CKA Exam Domains](#cka-exam-domains)
- [How to Prepare for CKA](#how-to-prepare-for-cka)
- [Hands-on Practice Topics](#hands-on-practice-topics)
- [Important kubectl Tips](#important-kubectl-tips)
- [Troubleshooting Approach](#troubleshooting-approach)
- [Exam Preparation Tips](#exam-preparation-tips)
- [Recommended Resources](#recommended-resources)
- [Final Checklist](#final-checklist)

---

## About CKA

The Certified Kubernetes Administrator (CKA) certification is offered by the Cloud Native Computing Foundation (CNCF) in collaboration with The Linux Foundation.

It is a performance-based examination where candidates solve practical Kubernetes administration problems using a command-line environment.

**Exam format:**
- Duration: 2 hours
- Exam type: Online, proctored, hands-on examination
- Environment: Kubernetes cluster(s)
- Focus: Cluster administration, workloads, networking, storage, and troubleshooting.

Always check the [official CKA page](https://training.linuxfoundation.org/certification/certified-kubernetes-administrator-cka/) for the latest exam format and requirements.

## CKA Exam Domains

The published CKA curriculum has five major domains:

| Domain | Weight |
|---|---:|
| Cluster Architecture, Installation & Configuration | 25% |
| Workloads & Scheduling | 15% |
| Services & Networking | 20% |
| Storage | 10% |
| Troubleshooting | 30% |

**Important:** Troubleshooting has the highest weighting. Don't just practise creating Kubernetes resources; learn how to identify and fix broken clusters and applications.

Refer to the [official CNCF CKA curriculum](https://github.com/cncf/curriculum/blob/main/cka/README.md) for the current competencies.

---

## How to Prepare for CKA

My recommendation is to follow a hands-on approach. Spend more time working directly with Kubernetes clusters than watching videos or reading documentation.

### 1. Understand Kubernetes Architecture

Start by understanding how Kubernetes works internally.

Important components to understand:

**Control Plane**
- kube-apiserver
- kube-scheduler
- kube-controller-manager
- etcd

**Worker Node**
- kubelet
- kube-proxy
- Container Runtime (containerd)

Understand:
- How a Pod gets scheduled.
- How the API server communicates with other components.
- How controllers maintain the desired state.
- How etcd stores cluster state.
- How kubelet manages containers.
- How networking works between Pods and Services.

Documentation: [Kubernetes Architecture](https://kubernetes.io/docs/concepts/architecture/)

### 2. Learn kubectl Thoroughly

You will use `kubectl` extensively during the examination.

Become comfortable with:
- Creating resources using imperative commands.
- Generating YAML manifests.
- Editing existing resources.
- Inspecting resources.
- Reading logs and events.
- Switching contexts and namespaces.
- Applying and patching configurations.

Useful commands:

```bash
# Cluster information
kubectl cluster-info
kubectl get nodes -o wide
kubectl get pods -A

# Resource inspection
kubectl describe pod <pod-name>
kubectl get pod <pod-name> -o yaml

# Logs and events
kubectl logs <pod-name>
kubectl logs <pod-name> --previous
kubectl get events --sort-by=.metadata.creationTimestamp

# Generate YAML
kubectl run nginx --image=nginx --dry-run=client -o yaml

# Imperative resource creation
kubectl create deployment nginx --image=nginx
kubectl expose deployment nginx --port=80 --target-port=80

# Scaling
kubectl scale deployment nginx --replicas=3

# Context and namespace
kubectl config get-contexts
kubectl config use-context <context-name>
kubectl config set-context --current --namespace=<namespace>
```

**Tip:** Learn `kubectl explain` as well.

```bash
kubectl explain pod
kubectl explain pod.spec
kubectl explain deployment.spec
kubectl explain networkpolicy.spec
```

### 3. Practise YAML Generation

Avoid writing every manifest from scratch during the exam.

Use imperative commands with `--dry-run=client -o yaml` wherever appropriate.

Examples:

```bash
kubectl create deployment nginx \
  --image=nginx \
  --dry-run=client -o yaml

kubectl create service clusterip nginx \
  --tcp=80:80 \
  --dry-run=client -o yaml

kubectl create configmap app-config \
  --from-literal=APP_ENV=production \
  --dry-run=client -o yaml

kubectl create secret generic app-secret \
  --from-literal=password=secret123 \
  --dry-run=client -o yaml
```

Generate the initial YAML, save it, and modify the required fields.

### 4. Practise Troubleshooting Every Day

Do not limit yourself to creating working resources.

Intentionally introduce failures in your lab:
- Use an incorrect container image.
- Configure an incorrect Service selector.
- Break a NetworkPolicy.
- Introduce incorrect resource requests.
- Configure an invalid volume mount.
- Break DNS resolution.
- Simulate a node NotReady condition.
- Investigate failed control-plane components.

Learn to identify the root cause instead of immediately deleting and recreating resources.

---

## Hands-on Practice Topics

This repository contains practical exercises organized by topic.

| Topic | What to practise |
|---|---|
| CNI | CNI installation and troubleshooting |
| CRI / containerd | Container runtime configuration |
| Gateway API | Gateway and HTTPRoute configuration |
| Helm | Helm installation, repositories, templates and upgrades |
| HPA | Horizontal Pod Autoscaling |
| Ingress | Ingress resources and controllers |
| NetworkPolicy | Pod-to-Pod traffic restrictions |
| NodePort | Service exposure |
| PriorityClass | Pod priority and preemption |
| PVC | PersistentVolume and PersistentVolumeClaim |
| Resources | CPU and memory requests and limits |
| Sidecar | Multi-container Pod patterns |
| StorageClass | Dynamic volume provisioning |
| Taints and Tolerations | Node scheduling |
| TLS | Certificates and Kubernetes authentication |
| Troubleshooting | Cluster and application debugging |

Explore the corresponding directories in this repository for practical examples and notes.

---

## Important kubectl Tips

These shortcuts can save considerable time during the exam.

### Set aliases

```bash
alias k=kubectl
export do="--dry-run=client -o yaml"
```

Examples:

```bash
k get pods -A
k run nginx --image=nginx $do
k create deployment nginx --image=nginx $do
```

### Useful output formats

```bash
kubectl get pods -o wide
kubectl get pods -o yaml
kubectl get pods -o json
kubectl get nodes -o wide
```

### Field selectors and labels

```bash
kubectl get pods -l app=nginx

kubectl get pods \
  --field-selector=status.phase=Running

kubectl get pods -A -o wide
```

### Quickly inspect resources

```bash
kubectl describe node <node-name>
kubectl describe pod <pod-name>
kubectl get endpoints
kubectl get endpointslices
kubectl get svc
```

### Work with multiple containers

```bash
kubectl logs <pod-name> -c <container-name>

kubectl exec -it <pod-name> \
  -c <container-name> -- /bin/sh
```

More commands: [kubectl Cheat Sheet](https://kubernetes.io/docs/reference/kubectl/cheatsheet/)

---

## Troubleshooting Approach

Troubleshooting is one of the most important skills for CKA.

Whenever something fails, follow a systematic approach.

### Pod Troubleshooting

```bash
kubectl get pods -A -o wide

kubectl describe pod <pod-name> -n <namespace>

kubectl logs <pod-name> -n <namespace>

kubectl logs <pod-name> --previous -n <namespace>

kubectl get events -n <namespace> \
  --sort-by=.metadata.creationTimestamp
```

Common issues:
- Pending
- ImagePullBackOff
- ErrImagePull
- CrashLoopBackOff
- CreateContainerConfigError
- ContainerCreating

### Node Troubleshooting

```bash
kubectl get nodes -o wide

kubectl describe node <node-name>

systemctl status kubelet

journalctl -u kubelet -f

crictl ps -a

crictl pods
```

### Control Plane Troubleshooting

Check static Pod manifests:

```bash
ls -l /etc/kubernetes/manifests/
```

Check component containers:

```bash
crictl ps -a
crictl logs <container-id>
```

Check service logs:

```bash
journalctl -u kubelet
journalctl -u containerd
```

Also understand how to investigate:
- kube-apiserver failures
- etcd failures
- kube-scheduler failures
- kube-controller-manager failures
- CNI plugin failures
- kubelet failures



# CKA (Certified Kubernetes Administrator) – Preparation Guide 🚀

A collection of hands-on Kubernetes exercises, detailed concept notes, commands, troubleshooting scenarios, and useful resources for preparing for the **Certified Kubernetes Administrator (CKA)** certification.

This repository is intended to help anyone preparing for CKA through practical, command-line-based learning rather than relying only on theory.

**My goal:** Understand how Kubernetes works internally, gain confidence in cluster administration, and become comfortable troubleshooting real-world Kubernetes problems.

---

## 📚 Table of Contents

- [About CKA](#about-cka)
- [CKA Exam Domains](#cka-exam-domains)
- [Repository Structure](#repository-structure)
- [How to Prepare for CKA](#how-to-prepare-for-cka)
- [Concepts – Kubernetes Theory and Internals](#concepts--kubernetes-theory-and-internals)
- [Questions – Hands-on Practice](#questions--hands-on-practice)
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

## Repository Structure

This repository separates Kubernetes learning material into two major sections:

1. **Concepts:** Understand Kubernetes architecture, components, networking, storage, security, and internal working.
2. **Questions:** Practise hands-on, exam-style tasks and validate your solutions.

```text
cka-prep-2026/
│
├── concepts/
│   ├── architecture/
│   ├── cni/
│   ├── config/
│   ├── control-plane/
│   ├── etcd/
│   ├── networking/
│   ├── scheduling/
│   ├── security/
│   ├── storage/
│   ├── troubleshooting/
│   ├── worker-node/
│   └── workloads/
│
├── questions/
│   ├── cni/
│   ├── crds/
│   ├── cri-docker/
│   ├── gatewayapi/
│   ├── helm/
│   ├── hpa/
│   ├── ingress/
│   ├── networkpolicy/
│   ├── nodeport/
│   ├── priorityclass/
│   ├── pvc/
│   ├── resources/
│   ├── sidecar/
│   ├── storageclass/
│   ├── taint-toleration/
│   ├── tls/
│   └── troubleshooting/
│       ├── check.sh
│       ├── prep.sh
│       ├── question.md
│       └── SETUP_README.md
│
└── README.md
```

---

## Concepts – Kubernetes Theory and Internals

The `concepts/` directory contains detailed notes explaining Kubernetes concepts, architecture, components, and troubleshooting.

The objective is to understand **how Kubernetes works internally**, rather than just memorizing commands.

| Directory | Topics covered |
|---|---|
| `architecture/` | Kubernetes architecture, control plane, worker nodes, and component interaction |
| `cni/` | Container Network Interface, CNI plugins, IPAM, Pod networking, and CNI troubleshooting |
| `config/` | ConfigMaps, Secrets, environment variables, and application configuration |
| `control-plane/` | API server, scheduler, controller manager, static Pods, and control-plane troubleshooting |
| `etcd/` | Distributed key-value store, Raft, quorum, snapshots, and restore |
| `networking/` | Services, DNS, Ingress, Gateway API, NetworkPolicy, and networking concepts |
| `scheduling/` | Scheduler, node affinity, Pod affinity, taints, tolerations, and PriorityClass |
| `security/` | RBAC, ServiceAccounts, security contexts, capabilities, and Pod Security |
| `storage/` | Volumes, PV, PVC, StorageClass, CSI, and storage troubleshooting |
| `troubleshooting/` | Systematic investigation of Pods, nodes, networking, and control-plane failures |
| `worker-node/` | Kubelet, container runtime, CRI, containerd, namespaces, and cgroups |
| `workloads/` | Pods, ReplicaSets, Deployments, StatefulSets, DaemonSets, Jobs, CronJobs, and probes |

**Recommended approach:** Read the corresponding concept before attempting questions on that topic.

---

## Questions – Hands-on Practice

The `questions/` directory contains practical Kubernetes exercises organized by topic.

These exercises are designed to improve command-line skills, YAML configuration, debugging, and problem-solving under exam conditions.

| Directory | What to practise |
|---|---|
| `cni/` | CNI installation and troubleshooting |
| `crds/` | Custom Resource Definitions |
| `cri-docker/` | Container runtime configuration |
| `gatewayapi/` | Gateway and HTTPRoute configuration |
| `helm/` | Helm repositories, charts, templates, releases, and upgrades |
| `hpa/` | Horizontal Pod Autoscaling |
| `ingress/` | Ingress resources and routing |
| `networkpolicy/` | Pod-to-Pod traffic restrictions |
| `nodeport/` | NodePort Services and application exposure |
| `priorityclass/` | Pod priority and preemption |
| `pvc/` | PersistentVolumes and PersistentVolumeClaims |
| `resources/` | CPU and memory requests and limits |
| `sidecar/` | Multi-container Pod patterns |
| `storageclass/` | Dynamic volume provisioning |
| `taint-toleration/` | Node scheduling restrictions |
| `tls/` | Certificates and TLS configuration |
| `troubleshooting/` | Cluster and application troubleshooting |

### Question directory structure

Where applicable, a question directory can contain:

| File | Purpose |
|---|---|
| `question.md` | Problem statement and requirements |
| `prep.sh` | Prepares the environment or creates the initial scenario |
| `check.sh` | Validates whether the task was completed correctly |
| `SETUP_README.md` | Explains how to set up and run the exercise |

Not every question requires all these files.

### How to practise

1. Read the question carefully.
2. Understand the expected outcome.
3. Prepare the environment using `prep.sh`, if available.
4. Solve the task independently.
5. Run `check.sh` to validate the result, if available.
6. Review the solution and understand any mistakes.

Try solving questions without looking at the solution first.

---

## How to Prepare for CKA

My recommendation is to follow a hands-on approach. Spend more time working directly with Kubernetes clusters than watching videos or reading documentation.

### 1. Understand Kubernetes Architecture

Start by understanding how Kubernetes works internally.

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
- Investigate CNI plugin failures.

Learn to identify the root cause instead of immediately deleting and recreating resources.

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

Whenever something fails, follow a systematic approach:

1. Identify the failing resource.
2. Check its current status.
3. Inspect events.
4. Check logs.
5. Inspect configuration.
6. Investigate dependent components.
7. Fix the root cause.
8. Verify the result.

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
- OOMKilled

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

### Networking Troubleshooting

```bash
kubectl get pods -A -o wide
kubectl get svc -A
kubectl get endpointslices -A
kubectl get networkpolicy -A

# Node networking
ip addr
ip route
ip link

# DNS testing from a Pod
nslookup kubernetes.default.svc.cluster.local
```

Investigate:

- Pod-to-Pod connectivity.
- Service selectors and endpoints.
- CoreDNS availability.
- CNI plugin health.
- NetworkPolicy rules.
- Node routing and firewall configuration.

### Storage Troubleshooting

```bash
kubectl get pv
kubectl get pvc -A
kubectl get storageclass

kubectl describe pvc <pvc-name>
kubectl describe pv <pv-name>
```

Investigate:

- PVC Pending.
- PV binding failures.
- StorageClass configuration.
- Volume provisioning.
- Mount failures.
- Access mode mismatches.

---

## Exam Preparation Tips

- Read the complete question before executing commands.
- Identify the namespace and resource names carefully.
- Use imperative commands where they save time.
- Use YAML when multiple fields need to be configured.
- Verify every change before moving to the next task.
- Be comfortable with `kubectl explain`, `kubectl get`, `kubectl describe`, and `kubectl logs`.
- Practise troubleshooting without immediately looking at the solution.
- Keep an eye on time and avoid spending too long on one question.
- Practise switching contexts carefully.
- Verify the final state of every resource.

---

## Recommended Resources

### Official Kubernetes documentation

- [Kubernetes Documentation](https://kubernetes.io/docs/)
- [Kubernetes Concepts](https://kubernetes.io/docs/concepts/)
- [Kubernetes Tasks](https://kubernetes.io/docs/tasks/)
- [kubectl Cheat Sheet](https://kubernetes.io/docs/reference/kubectl/cheatsheet/)
- [Kubernetes API Reference](https://kubernetes.io/docs/reference/kubernetes-api/)

### CKA certification

- [Certified Kubernetes Administrator – CNCF](https://www.cncf.io/training/certification/cka/)
- [Linux Foundation CKA Certification](https://training.linuxfoundation.org/certification/certified-kubernetes-administrator-cka/)
- [Official CKA Curriculum](https://github.com/cncf/curriculum/blob/main/cka/README.md)

---

## Final Checklist

Before attempting the CKA examination, make sure you can independently perform the following tasks.

### Cluster Administration

- [ ] Understand Kubernetes architecture.
- [ ] Understand control-plane components.
- [ ] Understand worker-node components.
- [ ] Troubleshoot kubelet and container runtime.
- [ ] Work with kubeadm.
- [ ] Understand etcd backup and restore.

### Workloads and Scheduling

- [ ] Create and troubleshoot Pods.
- [ ] Configure Deployments and ReplicaSets.
- [ ] Perform rolling updates and rollbacks.
- [ ] Work with StatefulSets and DaemonSets.
- [ ] Create Jobs and CronJobs.
- [ ] Configure probes and resource requests/limits.
- [ ] Configure node affinity, taints, tolerations, and PriorityClass.

### Services and Networking

- [ ] Understand CNI and Pod networking.
- [ ] Configure ClusterIP and NodePort Services.
- [ ] Configure Ingress and Gateway API.
- [ ] Troubleshoot CoreDNS.
- [ ] Configure NetworkPolicies.
- [ ] Troubleshoot Pod-to-Pod and Service connectivity.

### Storage

- [ ] Create PVs and PVCs.
- [ ] Configure StorageClasses.
- [ ] Understand dynamic provisioning.
- [ ] Troubleshoot volume mounting and binding.

### Troubleshooting

- [ ] Investigate Pending Pods.
- [ ] Troubleshoot CrashLoopBackOff.
- [ ] Troubleshoot ImagePullBackOff.
- [ ] Investigate nodes in NotReady state.
- [ ] Troubleshoot CNI failures.
- [ ] Investigate control-plane failures.
- [ ] Read logs, events, and component configurations.

---

**Practice consistently, understand the internals, and learn to troubleshoot independently. Good luck with your CKA preparation! 🚀**


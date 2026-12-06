# Kubernetes Scheduling

## Table of Contents

1. [Introduction](#1-introduction)
2. [How the Scheduler Works](#2-how-the-scheduler-works)
3. [Scheduling Workflow](#3-scheduling-workflow)
4. [Node Selection](#4-node-selection)
5. [Node Affinity](#5-node-affinity)
6. [Pod Affinity and Anti-Affinity](#6-pod-affinity-and-anti-affinity)
7. [Taints and Tolerations](#7-taints-and-tolerations)
8. [Pod Priority and Preemption](#8-pod-priority-and-preemption)
9. [Topology Spread Constraints](#9-topology-spread-constraints)
10. [Resource-Based Scheduling](#10-resource-based-scheduling)
11. [Other Scheduling Considerations](#11-other-scheduling-considerations)
12. [Troubleshooting Pending Pods](#12-troubleshooting-pending-pods)
13. [Important Commands](#13-important-commands)
14. [CKA Revision Questions](#14-cka-revision-questions)
15. [Official Documentation](#15-official-documentation)

---

## 1. Introduction

Kubernetes scheduling is the process of selecting a suitable worker node for a newly created Pod.

The **kube-scheduler** is the control-plane component responsible for scheduling Pods that do not already have a node assigned.

The scheduler considers:

- Available CPU and memory.
- Node labels and selectors.
- Node affinity and anti-affinity.
- Pod affinity and anti-affinity.
- Node taints and Pod tolerations.
- Pod priority.
- Topology spread constraints.
- Persistent volume topology and other scheduling constraints.

### Important distinction

The scheduler decides **where a Pod should run**.

The kubelet on the selected node is responsible for making the Pod run.

```text
Pod created
    |
    v
API Server
    |
    v
kube-scheduler
    |
    | Selects a suitable node
    v
Pod bound to node
    |
    v
kubelet on selected node
    |
    v
Container runtime
    |
    v
Containers started
```

---

## 2. How the Scheduler Works

The scheduler continuously watches the API server for Pods that do not have a node assigned.

It evaluates candidate nodes and selects an appropriate node.

### Main scheduling stages

1. **Queueing:** Pods waiting for scheduling are maintained in scheduling queues.
2. **Filtering:** Nodes that cannot run the Pod are eliminated.
3. **Scoring:** Remaining nodes are evaluated and scored.
4. **Selection:** A suitable node with the best score is selected.
5. **Binding:** The Pod is assigned to the selected node through the API server.

### Example

Assume a cluster has three worker nodes:

| Node | Available CPU | Available Memory |
|---|---:|---:|
| worker-1 | 1 CPU | 2 Gi |
| worker-2 | 4 CPU | 8 Gi |
| worker-3 | 2 CPU | 4 Gi |

A Pod requests:

```yaml
resources:
  requests:
    cpu: "2"
    memory: "4Gi"
```

The scheduler filters out worker-1 because it cannot satisfy the requests.

Worker-2 and worker-3 are potential candidates. The scoring phase determines which one is preferred.

The scheduler does not simply choose the node with the most free memory. It uses configured scheduling plugins and scoring rules.

### Filtering vs scoring

| Stage | Purpose |
|---|---|
| Filtering | Determine which nodes are feasible |
| Scoring | Rank feasible nodes |
| Binding | Assign the Pod to a node |

A node that fails a required scheduling constraint cannot be selected just because it has more resources.

---

## 3. Scheduling Workflow

```text
             Pod created
                  |
                  v
         API Server stores Pod
                  |
                  v
          Scheduler detects Pod
                  |
                  v
             Filtering
                  |
          +-------+-------+
          |               |
       No nodes        Feasible nodes
       available            |
          |                 v
          |              Scoring
          |                 |
          |                 v
          |          Select best node
          |                 |
          |                 v
          |              Binding
          |                 |
          |                 v
          |           kubelet starts Pod
          |
          v
     Pod remains Pending
     Scheduling event explains why
```

### Scheduler plugins

Modern Kubernetes scheduling is implemented using scheduler plugins.

Common extension points include:

- `QueueSort`
- `PreFilter`
- `Filter`
- `PostFilter`
- `PreScore`
- `Score`
- `Reserve`
- `Permit`
- `PreBind`
- `Bind`
- `PostBind`

You generally do not need to configure scheduler plugins for ordinary CKA tasks, but understanding the filtering and scoring process is useful.

---

## 4. Node Selection

### 4.1 nodeName

You can specify a node directly using `spec.nodeName`.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: nginx
spec:
  nodeName: worker-1
  containers:
    - name: nginx
      image: nginx
```

This bypasses the normal scheduler selection process.

**Important:** If the named node is unavailable or unsuitable, the Pod may remain Pending. The scheduler does not choose another node for it.

### 4.2 nodeSelector

`nodeSelector` schedules a Pod only onto nodes containing the specified labels.

First, label a node:

```bash
kubectl label nodes worker-1 disktype=ssd
```

Pod manifest:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: nginx
spec:
  nodeSelector:
    disktype: ssd
  containers:
    - name: nginx
      image: nginx
```

The Pod can only run on a node with:

```text
disktype=ssd
```

Check node labels:

```bash
kubectl get nodes --show-labels
```

Inspect a specific node:

```bash
kubectl describe node worker-1
```

Remove a label:

```bash
kubectl label nodes worker-1 disktype-
```

### 4.3 nodeSelector vs nodeName

| nodeSelector | nodeName |
|---|---|
| Uses node labels | Specifies exact node |
| Scheduler evaluates placement | Bypasses normal scheduler selection |
| Can match multiple nodes | Targets one node |
| Supports simple equality matching | Does not evaluate node labels |

---

## 5. Node Affinity

Node affinity is a more expressive way to constrain Pod placement using node labels.

There are two main types:

- `requiredDuringSchedulingIgnoredDuringExecution`
- `preferredDuringSchedulingIgnoredDuringExecution`

### 5.1 Required node affinity

The Pod must satisfy the specified rules to be scheduled.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: nginx-required
spec:
  affinity:
    nodeAffinity:
      requiredDuringSchedulingIgnoredDuringExecution:
        nodeSelectorTerms:
          - matchExpressions:
              - key: disktype
                operator: In
                values:
                  - ssd
  containers:
    - name: nginx
      image: nginx
```

If no node matches, the Pod remains Pending.

### 5.2 Preferred node affinity

The scheduler prefers matching nodes but can schedule the Pod elsewhere if necessary.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: nginx-preferred
spec:
  affinity:
    nodeAffinity:
      preferredDuringSchedulingIgnoredDuringExecution:
        - weight: 80
          preference:
            matchExpressions:
              - key: disktype
                operator: In
                values:
                  - ssd
  containers:
    - name: nginx
      image: nginx
```

The weight ranges from 1 to 100.

A higher weight contributes more to the node's preference score.

### 5.3 Node affinity operators

| Operator | Meaning |
|---|---|
| In | Label value must match one of the listed values |
| NotIn | Label value must not match listed values |
| Exists | Label key must exist |
| DoesNotExist | Label key must not exist |
| Gt | Label value must be greater than the specified value |
| Lt | Label value must be less than the specified value |

`Gt` and `Lt` are used with a single numeric string value.

### 5.4 Important behavior

`IgnoredDuringExecution` means that if node labels change after the Pod is scheduled, Kubernetes does not automatically evict the Pod because the affinity rule is no longer satisfied.

### 5.5 nodeSelector vs node affinity

| nodeSelector | Node affinity |
|---|---|
| Simple label matching | Advanced label matching |
| Equality-based | Supports multiple operators |
| Required placement | Required and preferred placement |
| Simpler syntax | More flexible syntax |

---

## 6. Pod Affinity and Anti-Affinity

Pod affinity and anti-affinity control Pod placement based on the location of other Pods.

Unlike node affinity, which evaluates node labels, Pod affinity evaluates labels on existing Pods and their topology.

### 6.1 Pod affinity

Pod affinity tells Kubernetes to place a Pod near other matching Pods.

Example: Schedule an application Pod in the same zone as Pods labeled `app=backend`.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: frontend
  labels:
    app: frontend
spec:
  affinity:
    podAffinity:
      requiredDuringSchedulingIgnoredDuringExecution:
        - labelSelector:
            matchLabels:
              app: backend
          topologyKey: topology.kubernetes.io/zone
  containers:
    - name: nginx
      image: nginx
```

The scheduler considers topology domains containing matching backend Pods.

### 6.2 Pod anti-affinity

Pod anti-affinity tells Kubernetes to avoid placing a Pod in the same topology domain as matching Pods.

Example: Keep application replicas in separate nodes.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: app-1
  labels:
    app: web
spec:
  affinity:
    podAntiAffinity:
      requiredDuringSchedulingIgnoredDuringExecution:
        - labelSelector:
            matchLabels:
              app: web
          topologyKey: kubernetes.io/hostname
  containers:
    - name: nginx
      image: nginx
```

This is a hard constraint: the Pod cannot be placed on a node whose topology domain contains a matching Pod.

### 6.3 Required vs preferred

Pod affinity and anti-affinity support:

- `requiredDuringSchedulingIgnoredDuringExecution`
- `preferredDuringSchedulingIgnoredDuringExecution`

Required rules must be satisfied. Preferred rules influence scoring but do not prevent scheduling elsewhere.

### 6.4 Topology keys

A topology key identifies the domain used for placement decisions.

| Topology key | Domain |
|---|---|
| `kubernetes.io/hostname` | Individual node |
| `topology.kubernetes.io/zone` | Availability zone |
| `topology.kubernetes.io/region` | Region |

### 6.5 Pod affinity vs anti-affinity

| Pod affinity | Pod anti-affinity |
|---|---|
| Place near matching Pods | Avoid matching Pods |
| Co-location | Separation |
| Useful for related workloads | Useful for high availability |

---

## 7. Taints and Tolerations

Taints and tolerations control which Pods can be scheduled onto a node.

- A **taint** is applied to a node.
- A **toleration** is specified in a Pod.
- A toleration allows a Pod to tolerate a matching taint, but does not guarantee that the Pod will be scheduled on that node.

### 7.1 Add a taint

```bash
kubectl taint nodes worker-1 app=production:NoSchedule
```

The node now has a taint:

```text
app=production:NoSchedule
```

New Pods without a matching toleration cannot be scheduled there.

### 7.2 Add a toleration

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: production-app
spec:
  tolerations:
    - key: app
      operator: Equal
      value: production
      effect: NoSchedule
  containers:
    - name: nginx
      image: nginx
```

This Pod tolerates the taint and is eligible for scheduling on the node, subject to other scheduling constraints.

### 7.3 Three taint effects

| Effect | Behavior |
|---|---|
| NoSchedule | New Pods that do not tolerate the taint are not scheduled on the node |
| PreferNoSchedule | Scheduler tries to avoid the node, but may use it |
| NoExecute | Non-tolerating Pods are evicted; new non-tolerating Pods are not scheduled |

### 7.4 NoExecute with tolerationSeconds

A Pod can tolerate a `NoExecute` taint for a limited period.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: nginx
spec:
  tolerations:
    - key: maintenance
      operator: Equal
      value: planned
      effect: NoExecute
      tolerationSeconds: 60
  containers:
    - name: nginx
      image: nginx
```

The Pod can remain on the tainted node for up to 60 seconds after the taint is applied, assuming it otherwise remains running.

### 7.5 Remove a taint

```bash
kubectl taint nodes worker-1 app=production:NoSchedule-
```

The trailing `-` removes the taint.

### 7.6 Inspect taints

```bash
kubectl describe node worker-1
```

Look for:

```text
Taints:
```

Or:

```bash
kubectl get nodes -o custom-columns=NAME:.metadata.name,TAINTS:.spec.taints
```

### 7.7 Control-plane taint

Control-plane nodes are commonly tainted to prevent ordinary workloads from running there.

Example:

```text
node-role.kubernetes.io/control-plane:NoSchedule
```

Inspect:

```bash
kubectl describe node <control-plane-node>
```

Remove it if a task explicitly requires scheduling ordinary workloads there:

```bash
kubectl taint nodes <control-plane-node> node-role.kubernetes.io/control-plane:NoSchedule-
```

### 7.8 Taints vs node affinity

| Taints and tolerations | Node affinity |
|---|---|
| Repel Pods from nodes | Attract or constrain Pods to nodes |
| Taint is configured on node | Affinity is configured on Pod |
| Toleration allows placement | Affinity defines placement preference or requirement |
| Commonly used for dedicated nodes | Commonly used for hardware or location selection |

---

## 8. Pod Priority and Preemption

Pod priority determines the relative importance of Pods during scheduling.

When resources are insufficient, a higher-priority Pod may preempt lower-priority Pods to make room.

### 8.1 Create a PriorityClass

```yaml
apiVersion: scheduling.k8s.io/v1
kind: PriorityClass
metadata:
  name: high-priority
value: 100000
globalDefault: false
description: "Priority class for important workloads"
```

Create it:

```bash
kubectl apply -f priorityclass.yaml
```

### 8.2 Use PriorityClass in a Pod

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: critical-app
spec:
  priorityClassName: high-priority
  containers:
    - name: nginx
      image: nginx
      resources:
        requests:
          cpu: "2"
          memory: "2Gi"
```

### 8.3 Inspect PriorityClasses

```bash
kubectl get priorityclass
```

```bash
kubectl describe priorityclass high-priority
```

### 8.4 Preemption

Suppose:

- Node has 4 CPUs.
- Low-priority Pods consume 3 CPUs.
- A high-priority Pod requests 2 CPUs.
- No other node can accommodate it.

The scheduler may evict lower-priority Pods to make room.

Preemption is not guaranteed. It depends on whether a feasible placement can be achieved, and PodDisruptionBudgets and other scheduling constraints can affect the outcome.

### Important

Priority does not mean a Pod will always run first or bypass all scheduling constraints.

A high-priority Pod still needs a feasible node.

---

## 9. Topology Spread Constraints

Topology spread constraints distribute Pods across topology domains such as nodes and availability zones.

They help improve workload availability and reduce the risk of concentrating replicas in one failure domain.

### Example: Spread Pods across zones

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
spec:
  replicas: 3
  selector:
    matchLabels:
      app: web
  template:
    metadata:
      labels:
        app: web
    spec:
      topologySpreadConstraints:
        - maxSkew: 1
          topologyKey: topology.kubernetes.io/zone
          whenUnsatisfiable: DoNotSchedule
          labelSelector:
            matchLabels:
              app: web
      containers:
        - name: nginx
          image: nginx
```

### Important fields

| Field | Meaning |
|---|---|
| `maxSkew` | Maximum permitted difference in matching Pod counts between eligible topology domains |
| `topologyKey` | Node label identifying the topology domain |
| `whenUnsatisfiable` | What happens when the spread rule cannot be satisfied |
| `labelSelector` | Identifies the Pods whose distribution is considered |

### whenUnsatisfiable

Two common values:

- `DoNotSchedule`: Do not schedule a Pod if doing so violates the constraint.
- `ScheduleAnyway`: Prefer placement that improves distribution, but allow scheduling even if the constraint cannot be satisfied.

### Node-level spreading

To spread replicas across nodes, use:

```yaml
topologyKey: kubernetes.io/hostname
```

### Zone-level spreading

To spread replicas across availability zones, use:

```yaml
topologyKey: topology.kubernetes.io/zone
```

### Important considerations

- Nodes need the relevant topology labels.
- The label selector must match the intended Pods.
- `maxSkew` controls the permitted imbalance.
- `minDomains`, `nodeAffinityPolicy`, and `nodeTaintsPolicy` provide additional control in supported Kubernetes versions.
- Topology spread constraints do not create additional nodes or zones.

---

## 10. Resource-Based Scheduling

The scheduler uses resource requests to determine whether a node has sufficient allocatable resources for a Pod.

### 10.1 Requests vs limits

| Requests | Limits |
|---|---|
| Used for scheduling decisions | Enforced at runtime |
| Used when calculating resource fit | Do not generally determine scheduler placement |
| Represent requested resources | Represent maximum allowed resources |

Example:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: resource-pod
spec:
  containers:
    - name: nginx
      image: nginx
      resources:
        requests:
          cpu: "500m"
          memory: "256Mi"
        limits:
          cpu: "1"
          memory: "512Mi"
```

### 10.2 Check node allocatable resources

```bash
kubectl describe node worker-1
```

Look for:

```text
Capacity:
Allocatable:
Allocated resources:
```

### 10.3 Check resource usage

```bash
kubectl top nodes
kubectl top pods -A
```

Remember: `kubectl top` reports observed usage, not the scheduler's resource-request accounting.

### 10.4 Example scheduling failure

A Pod requests:

```yaml
resources:
  requests:
    cpu: "8"
    memory: "16Gi"
```

But no node has sufficient remaining allocatable resources.

The Pod remains Pending.

Inspect:

```bash
kubectl describe pod <pod-name>
```

Possible event:

```text
0/3 nodes are available: 3 Insufficient cpu.
```

---

## 11. Other Scheduling Considerations

### 11.1 DaemonSets

A DaemonSet ensures that a Pod runs on eligible nodes.

Typical examples:

- CNI agents.
- Log collectors.
- Monitoring agents.
- Node-level security agents.

```bash
kubectl get daemonsets -A
```

DaemonSet Pods are not scheduled in exactly the same way as ordinary application Pods; the DaemonSet controller creates Pods for eligible nodes, and the scheduler handles placement subject to DaemonSet scheduling behavior.

### 11.2 Persistent Volume topology

Storage can affect scheduling.

For example, a volume may be available only in a particular availability zone. A Pod using that volume must be scheduled where the volume can be attached or accessed.

Inspect PVCs:

```bash
kubectl get pvc -A
```

Inspect PVs:

```bash
kubectl get pv
```

Inspect storage classes:

```bash
kubectl get storageclass
```

For delayed volume binding, a StorageClass can use:

```yaml
volumeBindingMode: WaitForFirstConsumer
```

This delays volume provisioning or binding until a Pod using the PVC is being scheduled, allowing storage topology to be considered.

### 11.3 Unschedulable nodes

A node marked unschedulable does not accept ordinary new Pods through normal scheduling.

```bash
kubectl cordon worker-1
```

Check:

```bash
kubectl get nodes
```

Allow scheduling again:

```bash
kubectl uncordon worker-1
```

**Important:** `cordon` does not evict existing Pods. `drain` is used to evict eligible workloads during maintenance.

---

## 12. Troubleshooting Pending Pods

A Pod in Pending state may be waiting for scheduling, or it may have been scheduled but still be waiting for resources such as storage.

### Step 1: Check Pod status

```bash
kubectl get pods -A
```

### Step 2: Describe the Pod

```bash
kubectl describe pod <pod-name>
```

Check:

- Node assignment.
- Events.
- Resource requests.
- Node selector.
- Affinity and anti-affinity.
- Tolerations.
- PVC references.

### Step 3: Inspect scheduling events

```bash
kubectl get events --sort-by=.lastTimestamp
```

Or:

```bash
kubectl get events -A --sort-by=.metadata.creationTimestamp
```

Common messages:

| Event | Possible cause |
|---|---|
| `Insufficient cpu` | Not enough allocatable CPU |
| `Insufficient memory` | Not enough allocatable memory |
| `node(s) didn't match Pod's node affinity/selector` | Node labels do not satisfy the Pod rules |
| `node(s) had untolerated taint` | Pod lacks a matching toleration |
| `didn't match pod affinity rules` | Pod affinity requirement cannot be satisfied |
| `pod has unbound immediate PersistentVolumeClaims` | PVC is not bound |
| `Too many pods` | Node has reached its Pod capacity |

### Step 4: Inspect nodes

```bash
kubectl get nodes -o wide
kubectl describe nodes
```

Check:

- Ready status.
- Taints.
- Allocatable CPU and memory.
- Allocated resources.
- Node labels.
- Unschedulable status.

### Step 5: Check scheduler health

```bash
kubectl get pods -n kube-system
```

Find the scheduler Pod on a kubeadm control-plane cluster:

```bash
kubectl get pods -n kube-system | grep scheduler
```

Inspect logs:

```bash
kubectl logs -n kube-system kube-scheduler-<control-plane-node>
```

The scheduler may be configured as a static Pod, so inspect its manifest if needed:

```bash
sudo cat /etc/kubernetes/manifests/kube-scheduler.yaml
```

### Step 6: Fix the actual constraint

Examples:

- Add a missing node label.
- Correct a node selector.
- Add a required toleration.
- Reduce resource requests if appropriate.
- Remove an incorrect affinity constraint.
- Resolve an unbound PVC.
- Uncordon a node if it should accept workloads.

Do not blindly delete and recreate Pods before identifying the scheduling issue.

---

## 13. Important Commands

### Nodes and labels

```bash
kubectl get nodes
kubectl get nodes --show-labels
kubectl describe node <node-name>
kubectl label nodes <node-name> disktype=ssd
kubectl label nodes <node-name> disktype-
```

### Taints

```bash
kubectl taint nodes <node-name> app=production:NoSchedule
kubectl taint nodes <node-name> app=production:NoSchedule-
kubectl describe node <node-name>
```

### Pods

```bash
kubectl get pods -o wide
kubectl describe pod <pod-name>
kubectl get pod <pod-name> -o yaml
```

### Scheduling events

```bash
kubectl get events --sort-by=.lastTimestamp
kubectl get events -A --sort-by=.metadata.creationTimestamp
```

### Priority

```bash
kubectl get priorityclass
kubectl describe priorityclass <name>
```

### Resources

```bash
kubectl top nodes
kubectl top pods -A
kubectl describe nodes
```

### Node maintenance

```bash
kubectl cordon <node-name>
kubectl uncordon <node-name>
kubectl drain <node-name> --ignore-daemonsets
```

---

## 14. CKA Revision Questions

### Question 1: Node Selector

Create a Pod named `nginx` using image `nginx` that can only run on nodes labeled:

```text
disktype=ssd
```

**Expected concept:** `nodeSelector`.

### Question 2: Node Affinity

Create a Pod that requires a node with:

```text
environment=production
```

Use required node affinity.

**Expected concept:** `requiredDuringSchedulingIgnoredDuringExecution`.

### Question 3: Preferred Node Affinity

Create a Pod that prefers nodes labeled:

```text
disktype=ssd
```

but can run elsewhere.

**Expected concept:** `preferredDuringSchedulingIgnoredDuringExecution`.

### Question 4: Taint a Node

Apply this taint to `worker-1`:

```text
dedicated=database:NoSchedule
```

What happens to new Pods without a matching toleration?

### Question 5: Toleration

Create a Pod that tolerates:

```text
dedicated=database:NoSchedule
```

Does this guarantee that the Pod will run on `worker-1`?

**Answer:** No. It only allows the Pod to tolerate that taint. Other scheduling constraints still apply.

### Question 6: NoExecute

Apply a `NoExecute` taint to a node.

What happens to existing Pods that do not tolerate the taint?

**Answer:** They are evicted.

### Question 7: Pod Anti-Affinity

Create a Deployment with three replicas and require its replicas to run on different nodes.

**Expected concept:** Pod anti-affinity using `kubernetes.io/hostname`.

### Question 8: Topology Spread

Configure a Deployment to spread replicas across availability zones with:

```yaml
maxSkew: 1
topologyKey: topology.kubernetes.io/zone
whenUnsatisfiable: DoNotSchedule
```

### Question 9: PriorityClass

Create a PriorityClass named `high-priority` with value `100000` and use it in a Pod.

### Question 10: Pending Pod Troubleshooting

A Pod is Pending and reports:

```text
0/3 nodes are available: 3 Insufficient cpu.
```

What should you inspect?

**Answer:**
- Pod CPU requests.
- Node allocatable CPU.
- Already allocated CPU requests.
- Whether another node can accommodate the Pod.

### Question 11: Scheduler vs kubelet

What is the responsibility of each?

**Answer:**
- Scheduler selects and binds the Pod to a node.
- Kubelet on that node ensures the Pod's containers run.

### Question 12: nodeName

Does specifying `spec.nodeName` use the normal scheduler selection process?

**Answer:** No. It bypasses normal scheduler selection and directly specifies the node.

---

## 15. Official Documentation

- [Kubernetes Scheduling](https://kubernetes.io/docs/concepts/scheduling-eviction/kube-scheduler/)
- [Assigning Pods to Nodes](https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/)
- [Taints and Tolerations](https://kubernetes.io/docs/concepts/scheduling-eviction/taint-and-toleration/)
- [Pod Priority and Preemption](https://kubernetes.io/docs/concepts/scheduling-eviction/pod-priority-preemption/)
- [Pod Topology Spread Constraints](https://kubernetes.io/docs/concepts/scheduling-eviction/topology-spread-constraints/)
- [Resource Management for Pods and Containers](https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/)

---

## Quick Revision

| Concept | Remember |
|---|---|
| kube-scheduler | Selects a node for a Pod |
| Filtering | Removes unsuitable nodes |
| Scoring | Ranks feasible nodes |
| Binding | Assigns Pod to selected node |
| nodeSelector | Simple node label matching |
| nodeName | Direct node assignment; bypasses scheduler selection |
| Node affinity | Required or preferred node placement |
| Pod affinity | Co-locate with matching Pods |
| Pod anti-affinity | Avoid matching Pods |
| Taint | Repels Pods from a node |
| Toleration | Allows a Pod to tolerate a taint |
| NoSchedule | Blocks new non-tolerating Pods |
| PreferNoSchedule | Soft avoidance |
| NoExecute | Evicts non-tolerating Pods |
| PriorityClass | Defines Pod scheduling priority |
| Preemption | May evict lower-priority Pods |
| Topology spread | Distributes Pods across topology domains |
| Resource requests | Used for scheduling fit |

**Most important CKA troubleshooting habit:** When a Pod is Pending, run `kubectl describe pod <pod-name>` first and inspect the Events section. It usually tells you which scheduling constraint is preventing placement.


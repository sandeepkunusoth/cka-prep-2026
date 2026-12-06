# Kubernetes Workloads

A comprehensive guide to Kubernetes workload resources, Pod lifecycle, controllers, deployment strategies, multi-container Pods, health probes and application management.

## Table of Contents

1. [Introduction](#1-introduction)
2. [What are Workloads?](#2-what-are-workloads)
3. [Pods](#3-pods)
4. [Pod Lifecycle](#4-pod-lifecycle)
5. [Multi-Container Pods](#5-multi-container-pods)
6. [Init Containers](#6-init-containers)
7. [Sidecar Containers](#7-sidecar-containers)
8. [ReplicaSets](#8-replicasets)
9. [Deployments](#9-deployments)
10. [Deployment Strategies](#10-deployment-strategies)
11. [Rolling Updates and Rollbacks](#11-rolling-updates-and-rollbacks)
12. [StatefulSets](#12-statefulsets)
13. [DaemonSets](#13-daemonsets)
14. [Jobs](#14-jobs)
15. [CronJobs](#15-cronjobs)
16. [Health Probes](#16-health-probes)
17. [Container Lifecycle Hooks](#17-container-lifecycle-hooks)
18. [Resource Requests and Limits](#18-resource-requests-and-limits)
19. [Workload Comparison](#19-workload-comparison)
20. [Troubleshooting](#20-troubleshooting)
21. [Important Commands](#21-important-commands)
22. [CKA Revision Questions](#22-cka-revision-questions)
23. [Official Documentation](#23-official-documentation)

---

# 1. Introduction

Kubernetes Workloads are resources used to manage applications running inside a cluster.

A workload can represent:
- A standalone application.
- A replicated application.
- A stateful application.
- A node-level application.
- A batch processing task.
- A scheduled task.

Kubernetes provides different workload resources depending on the application requirements.

# 2. What are Workloads?

The main Kubernetes workload resources are:

| Resource | Purpose |
|---|---|
| Pod | Runs one or more containers |
| ReplicaSet | Maintains a desired number of Pods |
| Deployment | Manages stateless applications and ReplicaSets |
| StatefulSet | Manages stateful applications |
| DaemonSet | Runs Pods on selected nodes |
| Job | Runs tasks until successful completion |
| CronJob | Runs Jobs on a schedule |

## Workload Controller Hierarchy

```text
              Deployment
                   |
                   v
               ReplicaSet
                   |
                   v
                  Pods
                   |
                   v
               Containers
```

Other workload controllers:

```text
StatefulSet ------> Pods

DaemonSet --------> Pods on selected nodes

Job --------------> Pods

CronJob ----------> Jobs ----------> Pods
```

# 3. Pods

## 3.1 What is a Pod?

A Pod is the smallest deployable unit in Kubernetes.

It represents one or more containers that share a common execution environment.

Containers within a Pod can share:
- Network namespace.
- Pod IP address.
- Volumes.
- Other configured namespaces.

Each Pod receives its own IP address.

## 3.2 Simple Pod YAML

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: nginx
  labels:
    app: nginx
spec:
  containers:
  - name: nginx
    image: nginx:latest
    ports:
    - containerPort: 80
```

Create:

```bash
kubectl apply -f pod.yaml
```

Inspect:

```bash
kubectl get pods -o wide

kubectl describe pod nginx

kubectl logs nginx
```

## 3.3 Pod IP

Check Pod IP:

```bash
kubectl get pods -o wide
```

Describe:

```bash
kubectl describe pod nginx
```

A Pod IP is generally ephemeral. When a Pod is replaced, its new instance may receive a different IP.

This is why Services provide stable networking endpoints.

## 3.4 Labels and Selectors

Labels identify and organize Kubernetes resources.

Example:

```yaml
metadata:
  labels:
    app: nginx
    environment: production
```

Query using labels:

```bash
kubectl get pods -l app=nginx

kubectl get pods -l environment=production
```

Multiple selectors:

```bash
kubectl get pods -l 'app=nginx,environment=production'
```

# 4. Pod Lifecycle

## 4.1 Pod Phases

| Phase | Meaning |
|---|---|
| Pending | Pod accepted but not fully running |
| Running | At least one container is running or starting |
| Succeeded | All containers completed successfully |
| Failed | All containers have terminated and at least one failed |
| Unknown | Pod state cannot be determined |

Important: `CrashLoopBackOff`, `ImagePullBackOff` and `ContainerCreating` are not Pod phases. They are commonly seen as container waiting or runtime-related status reasons.

## 4.2 Container States

Containers have three primary states:

| State | Meaning |
|---|---|
| Waiting | Waiting to start |
| Running | Currently executing |
| Terminated | Finished execution |

Inspect:

```bash
kubectl describe pod <pod-name>
```

## 4.3 Restart Policies

```yaml
spec:
  restartPolicy: Always
```

Supported values:

- Always
- OnFailure
- Never

| Policy | Behavior |
|---|---|
| Always | Restart containers after termination |
| OnFailure | Restart when containers exit unsuccessfully |
| Never | Do not restart containers |

For Deployments, StatefulSets and DaemonSets, restart policy must be `Always`.

# 5. Multi-Container Pods

A Pod can contain multiple containers.

Containers in the same Pod share the Pod network namespace and can communicate through localhost.

Common patterns:

- Sidecar
- Ambassador
- Adapter

## Example: Two Containers

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: multi-container
spec:
  containers:
  - name: nginx
    image: nginx
  - name: busybox
    image: busybox
    command: ["sh", "-c", "sleep 3600"]
```

Inspect containers:

```bash
kubectl get pod multi-container -o jsonpath='{.spec.containers[*].name}'
```

Execute into a particular container:

```bash
kubectl exec -it multi-container -c nginx -- sh
```

# 6. Init Containers

Init containers run before application containers.

They are useful for:
- Initializing application configuration.
- Waiting for dependencies.
- Performing setup tasks.
- Preparing shared volumes.

## Example

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: init-example
spec:
  initContainers:
  - name: init
    image: busybox
    command:
    - sh
    - -c
    - echo Initializing application

  containers:
  - name: nginx
    image: nginx
```

Execution order:

```text
Pod Created
    |
    v
Init Container Starts
    |
    v
Init Container Completes
    |
    v
Application Container Starts
```

Regular init containers run sequentially. Each must complete successfully before the next init container starts.

# 7. Sidecar Containers

A sidecar is an additional container that provides supporting functionality to the main application.

Examples:
- Log collection.
- Metrics collection.
- Proxy.
- Configuration synchronization.

## Example

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: sidecar-example
spec:
  containers:
  - name: application
    image: nginx
    volumeMounts:
    - name: shared-logs
      mountPath: /var/log/nginx

  - name: log-collector
    image: busybox
    command:
    - sh
    - -c
    - tail -F /var/log/nginx/access.log
    volumeMounts:
    - name: shared-logs
      mountPath: /var/log/nginx

  volumes:
  - name: shared-logs
    emptyDir: {}
```

Note: Kubernetes also supports native sidecar containers using restartable init containers in supported versions.

# 8. ReplicaSets

## 8.1 What is a ReplicaSet?

A ReplicaSet ensures that a specified number of identical Pods are running.

Example:

Desired replicas: 3

Actual replicas: 2

ReplicaSet creates another Pod.

## 8.2 ReplicaSet YAML

```yaml
apiVersion: apps/v1
kind: ReplicaSet
metadata:
  name: nginx-rs
spec:
  replicas: 3
  selector:
    matchLabels:
      app: nginx
  template:
    metadata:
      labels:
        app: nginx
    spec:
      containers:
      - name: nginx
        image: nginx
```

Create:

```bash
kubectl apply -f replicaset.yaml
```

Inspect:

```bash
kubectl get rs

kubectl describe rs nginx-rs
```

Scale:

```bash
kubectl scale rs nginx-rs --replicas=5
```

## 8.3 ReplicaSet Reconciliation

```text
Desired Replicas = 3
Actual Replicas  = 2
        |
        v
ReplicaSet Controller
        |
        v
Creates Another Pod
        |
        v
Desired Replicas = 3
```

# 9. Deployments

## 9.1 What is a Deployment?

A Deployment manages ReplicaSets and provides declarative application updates.

It is commonly used for stateless applications.

Responsibilities:

- Scaling.
- Rolling updates.
- Rollbacks.
- Revision management.
- ReplicaSet management.

## 9.2 Deployment YAML

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: nginx-deployment
spec:
  replicas: 3

  selector:
    matchLabels:
      app: nginx

  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxSurge: 1
      maxUnavailable: 1

  template:
    metadata:
      labels:
        app: nginx

    spec:
      containers:
      - name: nginx
        image: nginx:1.27
        ports:
        - containerPort: 80
```

## 9.3 Deployment Commands

Create:

```bash
kubectl apply -f deployment.yaml
```

Get Deployments:

```bash
kubectl get deployments
```

Describe:

```bash
kubectl describe deployment nginx-deployment
```

Scale:

```bash
kubectl scale deployment nginx-deployment --replicas=5
```

Update image:

```bash
kubectl set image deployment/nginx-deployment nginx=nginx:1.28
```

Inspect rollout:

```bash
kubectl rollout status deployment/nginx-deployment

kubectl rollout history deployment/nginx-deployment
```

# 10. Deployment Strategies

## 10.1 RollingUpdate

Gradually replaces old Pods with new Pods.

```yaml
strategy:
  type: RollingUpdate
  rollingUpdate:
    maxSurge: 1
    maxUnavailable: 1
```

- `maxSurge`: Maximum number of additional Pods above desired replicas.
- `maxUnavailable`: Maximum number of unavailable Pods during the update.

## 10.2 Recreate

Terminates old Pods before creating new ones.

```yaml
strategy:
  type: Recreate
```

This may cause application downtime.

## Comparison

| Feature | RollingUpdate | Recreate |
|---|---|---|
| Old Pods | Replaced gradually | Terminated first |
| Downtime | Can avoid downtime | Usually causes downtime |
| Availability | Better when configured correctly | Lower during update |
| Use case | Most stateless workloads | Applications requiring replacement rather than overlap |

# 11. Rolling Updates and Rollbacks

## Update Image

```bash
kubectl set image deployment/nginx-deployment nginx=nginx:1.28
```

Check rollout:

```bash
kubectl rollout status deployment/nginx-deployment
```

View history:

```bash
kubectl rollout history deployment/nginx-deployment
```

Rollback:

```bash
kubectl rollout undo deployment/nginx-deployment
```

Rollback to a specific revision:

```bash
kubectl rollout undo deployment/nginx-deployment --to-revision=2
```

Pause rollout:

```bash
kubectl rollout pause deployment/nginx-deployment
```

Resume rollout:

```bash
kubectl rollout resume deployment/nginx-deployment
```

# 12. StatefulSets

## 12.1 What is a StatefulSet?

StatefulSets manage stateful applications that require stable identity and storage association.

Examples:

- Databases.
- Distributed databases.
- Stateful messaging systems.

Features:

- Stable Pod identity.
- Predictable Pod names.
- Ordered deployment and scaling.
- Stable storage association through volumeClaimTemplates.

## 12.2 StatefulSet YAML

```yaml
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: nginx-stateful
spec:
  serviceName: nginx-headless
  replicas: 3

  selector:
    matchLabels:
      app: nginx

  template:
    metadata:
      labels:
        app: nginx

    spec:
      containers:
      - name: nginx
        image: nginx
        volumeMounts:
        - name: data
          mountPath: /usr/share/nginx/html

  volumeClaimTemplates:
  - metadata:
      name: data
    spec:
      accessModes:
      - ReadWriteOnce
      resources:
        requests:
          storage: 1Gi
```

A StatefulSet commonly uses a Headless Service for stable network identities.

## 12.3 Pod Names

```text
nginx-stateful-0
nginx-stateful-1
nginx-stateful-2
```

Unlike Deployment Pods, StatefulSet Pod identities are predictable.

# 13. DaemonSets

## 13.1 What is a DaemonSet?

A DaemonSet ensures that a Pod runs on every eligible node.

Common use cases:

- Log collectors.
- Monitoring agents.
- Node-level networking agents.
- Security agents.

## 13.2 DaemonSet YAML

```yaml
apiVersion: apps/v1
kind: DaemonSet
metadata:
  name: nginx-daemon
spec:
  selector:
    matchLabels:
      app: nginx

  template:
    metadata:
      labels:
        app: nginx

    spec:
      containers:
      - name: nginx
        image: nginx
```

## 13.3 Commands

```bash
kubectl get daemonsets -A

kubectl describe daemonset nginx-daemon

kubectl get pods -o wide
```

A DaemonSet does not necessarily run on every node. Node selectors, affinity and taints can restrict eligible nodes.

# 14. Jobs

## 14.1 What is a Job?

A Job creates Pods that run until a specified task completes successfully.

Use cases:

- Data processing.
- Database migrations.
- Batch tasks.
- One-time operations.

## 14.2 Job YAML

```yaml
apiVersion: batch/v1
kind: Job
metadata:
  name: hello-job
spec:
  completions: 3
  parallelism: 2

  template:
    spec:
      containers:
      - name: hello
        image: busybox
        command:
        - sh
        - -c
        - echo Hello Kubernetes

      restartPolicy: Never
```

Important fields:

| Field | Purpose |
|---|---|
| completions | Number of successful completions required |
| parallelism | Maximum concurrent Pods |
| backoffLimit | Number of retries before failure |
| activeDeadlineSeconds | Maximum active duration |

Commands:

```bash
kubectl get jobs

kubectl describe job hello-job

kubectl logs job/hello-job
```

# 15. CronJobs

## 15.1 What is a CronJob?

A CronJob creates Jobs on a recurring schedule.

Examples:

- Daily database backups.
- Scheduled cleanup.
- Periodic reports.
- Maintenance tasks.

## 15.2 CronJob YAML

```yaml
apiVersion: batch/v1
kind: CronJob
metadata:
  name: backup-job
spec:
  schedule: "0 2 * * *"

  jobTemplate:
    spec:
      template:
        spec:
          containers:
          - name: backup
            image: busybox
            command:
            - sh
            - -c
            - echo Performing backup

          restartPolicy: OnFailure
```

The example schedule runs daily at 02:00 according to the controller's configured timezone behavior. Set `.spec.timeZone` when a specific timezone is required.

## 15.3 Cron Syntax

```text
* * * * *
| | | | |
| | | | +---- Day of week
| | | +------ Month
| | +-------- Day of month
| +---------- Hour
+------------ Minute
```

Examples:

| Schedule | Meaning |
|---|---|
| `*/5 * * * *` | Every 5 minutes |
| `0 * * * *` | Every hour |
| `0 2 * * *` | Every day at 02:00 |
| `0 0 * * 0` | Every Sunday at midnight |
| `0 0 1 * *` | First day of every month |

## 15.4 Commands

```bash
kubectl get cronjobs

kubectl describe cronjob backup-job

kubectl get jobs

kubectl get pods
```

# 16. Health Probes

Kubernetes uses probes to monitor application health.

There are three main probes.

## 16.1 Liveness Probe

Determines whether a container should be restarted.

Example:

```yaml
livenessProbe:
  httpGet:
    path: /healthz
    port: 8080
  initialDelaySeconds: 10
  periodSeconds: 5
```

## 16.2 Readiness Probe

Determines whether a container should receive Service traffic.

Example:

```yaml
readinessProbe:
  httpGet:
    path: /ready
    port: 8080
  initialDelaySeconds: 5
  periodSeconds: 5
```

## 16.3 Startup Probe

Protects slow-starting containers from premature liveness and readiness probe failures.

Example:

```yaml
startupProbe:
  httpGet:
    path: /startup
    port: 8080
  failureThreshold: 30
  periodSeconds: 10
```

## Probe Comparison

| Probe | Purpose | Failure behavior |
|---|---|---|
| Liveness | Is the application alive? | Container is restarted |
| Readiness | Can it receive traffic? | Container is marked unready |
| Startup | Has startup completed? | Container is restarted after threshold failure |

# 17. Container Lifecycle Hooks

Kubernetes supports lifecycle hooks.

## postStart

Runs after a container is created.

```yaml
lifecycle:
  postStart:
    exec:
      command:
      - sh
      - -c
      - echo Container started
```

## preStop

Runs before a container is terminated.

```yaml
lifecycle:
  preStop:
    exec:
      command:
      - sh
      - -c
      - sleep 5
```

Lifecycle hooks are useful for application initialization and graceful shutdown coordination.

# 18. Resource Requests and Limits

Containers can define resource requests and limits.

Example:

```yaml
resources:
  requests:
    cpu: "250m"
    memory: "128Mi"

  limits:
    cpu: "500m"
    memory: "256Mi"
```

## Requests

Used by the scheduler when selecting a node.

## Limits

Set resource usage boundaries.

- CPU limits generally throttle CPU usage.
- Memory limits can result in container termination with an OOM kill when exceeded.

Check:

```bash
kubectl describe pod <pod-name>

kubectl top pods
```

# 19. Workload Comparison

| Resource | Primary purpose | Pod behavior |
|---|---|---|
| Pod | Basic workload unit | Runs specified containers |
| ReplicaSet | Maintain replicas | Replaces missing Pods |
| Deployment | Manage stateless applications | Creates and manages ReplicaSets |
| StatefulSet | Stateful workloads | Stable identities and storage |
| DaemonSet | Node-level workloads | One Pod per eligible node |
| Job | Finite tasks | Runs to completion |
| CronJob | Scheduled tasks | Creates Jobs periodically |

# 20. Troubleshooting

## 20.1 Deployment Not Creating Pods

```bash
kubectl get deployment

kubectl describe deployment <name>

kubectl get rs

kubectl get events --sort-by=.metadata.creationTimestamp
```

Investigate:
- Invalid selector.
- Invalid Pod template.
- ReplicaSet failure.
- Admission rejection.
- Resource constraints.

## 20.2 ReplicaSet Not Maintaining Replicas

```bash
kubectl describe rs <name>

kubectl get pods -l app=<label>
```

Check:
- Pod template.
- Resource requests.
- Scheduling constraints.
- Admission policies.
- Events.

## 20.3 StatefulSet Pods Not Starting

```bash
kubectl describe statefulset <name>

kubectl get pvc

kubectl get pods -o wide
```

Check:
- Headless Service.
- VolumeClaimTemplates.
- PVC provisioning.
- Storage capacity.
- Pod scheduling.

## 20.4 DaemonSet Missing Pods on Some Nodes

```bash
kubectl describe daemonset <name>

kubectl get nodes --show-labels
```

Check:
- Node selector.
- Node affinity.
- Untolerated taints.
- Node readiness.

## 20.5 Job Not Completing

```bash
kubectl describe job <name>

kubectl get pods -l job-name=<name>

kubectl logs job/<name>
```

Check:
- Container exit code.
- Image availability.
- Restart policy.
- Backoff limit.
- Application errors.

## 20.6 CronJob Not Creating Jobs

```bash
kubectl get cronjobs

kubectl describe cronjob <name>

kubectl get jobs
```

Check:
- Cron expression.
- Suspend setting.
- Time zone.
- Starting deadline.
- Concurrency policy.

# 21. Important Commands

## Pods

```bash
kubectl get pods -A -o wide

kubectl describe pod <pod-name>

kubectl logs <pod-name>

kubectl logs <pod-name> --previous

kubectl exec -it <pod-name> -- sh
```

## Deployments

```bash
kubectl get deployments

kubectl describe deployment <name>

kubectl scale deployment <name> --replicas=3

kubectl rollout status deployment/<name>

kubectl rollout history deployment/<name>

kubectl rollout undo deployment/<name>
```

## ReplicaSets

```bash
kubectl get rs

kubectl describe rs <name>
```

## StatefulSets

```bash
kubectl get statefulsets

kubectl describe statefulset <name>
```

## DaemonSets

```bash
kubectl get daemonsets -A

kubectl describe daemonset <name>
```

## Jobs

```bash
kubectl get jobs

kubectl describe job <name>
```

## CronJobs

```bash
kubectl get cronjobs

kubectl describe cronjob <name>
```

---

# 22. CKA Revision Questions

These should be practised separately under `questions/workloads/`.

1. What is a Pod?
2. What is the difference between a Pod and a container?
3. What is a ReplicaSet?
4. How does a Deployment manage ReplicaSets?
5. What is the difference between RollingUpdate and Recreate?
6. What are maxSurge and maxUnavailable?
7. How do you rollback a Deployment?
8. What is a StatefulSet?
9. Why does a StatefulSet need stable identity?
10. What is a Headless Service?
11. What is a DaemonSet?
12. How do you ensure a Pod runs on every eligible node?
13. What is a Job?
14. What is a CronJob?
15. What is the difference between init containers and application containers?
16. What is a sidecar container?
17. What is the difference between liveness and readiness probes?
18. What is a startup probe?
19. What happens when a liveness probe fails?
20. What is the difference between resource requests and limits?
21. How does a ReplicaSet detect missing Pods?
22. What happens when a Deployment image is updated?
23. How do you pause and resume a rollout?
24. How do you inspect a failed Job?
25. How do you troubleshoot a CronJob that is not creating Jobs?

---

# 23. Official Documentation

### Workloads

- [Workloads Overview](https://kubernetes.io/docs/concepts/workloads/)
- [Pods](https://kubernetes.io/docs/concepts/workloads/pods/)
- [ReplicaSets](https://kubernetes.io/docs/concepts/workloads/controllers/replicaset/)
- [Deployments](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/)
- [StatefulSets](https://kubernetes.io/docs/concepts/workloads/controllers/statefulset/)
- [DaemonSets](https://kubernetes.io/docs/concepts/workloads/controllers/daemonset/)
- [Jobs](https://kubernetes.io/docs/concepts/workloads/controllers/job/)
- [CronJobs](https://kubernetes.io/docs/concepts/workloads/controllers/cron-jobs/)

### Containers and Health

- [Init Containers](https://kubernetes.io/docs/concepts/workloads/pods/init-containers/)
- [Sidecar Containers](https://kubernetes.io/docs/concepts/workloads/pods/sidecar-containers/)
- [Container Probes](https://kubernetes.io/docs/concepts/configuration/liveness-readiness-startup-probes/)
- [Container Lifecycle Hooks](https://kubernetes.io/docs/concepts/containers/container-lifecycle-hooks/)
- [Resource Management](https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/)

---

## Key Takeaways

- Pods are the smallest deployable Kubernetes units.
- ReplicaSets maintain desired Pod replicas.
- Deployments manage ReplicaSets and application updates.
- StatefulSets provide stable identity and storage association.
- DaemonSets run Pods on eligible nodes.
- Jobs execute finite tasks.
- CronJobs schedule recurring Jobs.
- Probes monitor application health.
- Resource requests influence scheduling; limits constrain resource usage.

**Understand how Kubernetes controllers manage the desired state of workloads. This is fundamental to Kubernetes administration.**


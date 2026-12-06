
# Kubernetes Workloads

## 1. What are Kubernetes workloads?

A workload is an application running on Kubernetes.

Kubernetes provides workload resources to manage application Pods.

Important workload resources:

| Resource | Purpose |
|---|---|
| Pod | Smallest deployable unit |
| ReplicaSet | Maintains a specified number of Pod replicas |
| Deployment | Manages stateless applications and rolling updates |
| StatefulSet | Manages stateful applications with stable identities |
| DaemonSet | Runs a Pod on selected nodes |
| Job | Runs a task to completion |
| CronJob | Runs Jobs on a schedule |

## 2. Pod

A Pod is the smallest deployable unit in Kubernetes.

A Pod can contain one or more containers.

Containers in the same Pod share:

- Network namespace.
- Pod IP address.
- Port space.
- Volumes explicitly mounted by the containers.

Example:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: nginx
spec:
  containers:
    - name: nginx
      image: nginx:1.27
      ports:
        - containerPort: 80
```

Create and inspect:

```bash
kubectl apply -f pod.yaml
kubectl get pods
kubectl describe pod nginx
kubectl logs nginx
kubectl exec -it nginx -- sh
```

Delete:

```bash
kubectl delete pod nginx
```

## 3. Multi-container Pods

Multiple containers can run in one Pod.

Common patterns:

### Sidecar pattern

A helper container runs alongside the main application.

Example:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: sidecar-example
spec:
  containers:
    - name: app
      image: nginx
      volumeMounts:
        - name: shared
          mountPath: /usr/share/nginx/html

    - name: sidecar
      image: busybox
      command: ["sh", "-c", "while true; do date >> /data/index.html; sleep 5; done"]
      volumeMounts:
        - name: shared
          mountPath: /data

  volumes:
    - name: shared
      emptyDir: {}
```

Both containers share the same volume.

### Ambassador pattern

A helper container acts as a proxy between the application and an external service.

### Adapter pattern

A helper container transforms application output into a standard format.

## 4. Init containers

Init containers run before application containers.

They execute sequentially. Each init container must complete successfully before the next init container starts.

Example:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: init-example
spec:
  initContainers:
    - name: init
      image: busybox
      command: ["sh", "-c", "echo Initializing; sleep 5"]

  containers:
    - name: app
      image: nginx
```

Inspect:

```bash
kubectl get pod init-example
kubectl describe pod init-example
kubectl logs init-example -c init
```

If an init container fails, Kubernetes retries it according to the Pod restart policy and other applicable settings.

## 5. Restart policies

Pod restart policies:

| Policy | Behavior |
|---|---|
| Always | Restart containers when they terminate |
| OnFailure | Restart containers when they exit unsuccessfully |
| Never | Do not restart terminated containers |

Example:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: restart-example
spec:
  restartPolicy: OnFailure
  containers:
    - name: app
      image: busybox
      command: ["sh", "-c", "exit 1"]
```

Deployments and StatefulSets generally use `restartPolicy: Always`.

Jobs commonly use `OnFailure` or `Never`.

## 6. ReplicaSet

A ReplicaSet ensures that a specified number of matching Pods are running.

Example:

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
kubectl apply -f rs.yaml
kubectl get rs
kubectl get pods
```

Scale:

```bash
kubectl scale rs nginx-rs --replicas=5
```

A ReplicaSet replaces deleted or failed Pods to maintain the desired replica count.

**Important:** Deployments manage ReplicaSets. In normal application management, use Deployments instead of creating ReplicaSets directly.

## 7. Deployment

A Deployment manages stateless applications.

Features:

- Creates and manages ReplicaSets.
- Maintains the desired number of replicas.
- Supports rolling updates.
- Supports rollbacks.
- Allows scaling.

Example:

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

Create:

```bash
kubectl apply -f deployment.yaml
```

Inspect:

```bash
kubectl get deployments
kubectl get rs
kubectl get pods
```

Scale:

```bash
kubectl scale deployment nginx-deployment --replicas=5
```

Update image:

```bash
kubectl set image deployment/nginx-deployment nginx=nginx:1.28
```

Check rollout:

```bash
kubectl rollout status deployment/nginx-deployment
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

Pause and resume:

```bash
kubectl rollout pause deployment/nginx-deployment
kubectl rollout resume deployment/nginx-deployment
```

## 8. Deployment update strategies

Two common strategies:

### RollingUpdate

Replaces old Pods gradually with new Pods.

```yaml
spec:
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxSurge: 1
      maxUnavailable: 1
```

- `maxSurge`: Maximum number of additional Pods above the desired replica count.
- `maxUnavailable`: Maximum number of Pods that can be unavailable during the update.

### Recreate

Terminates existing Pods before creating new Pods.

```yaml
spec:
  strategy:
    type: Recreate
```

This can cause downtime during an update.

## 9. StatefulSet

StatefulSets are used for stateful applications that require stable identities and/or stable persistent storage.

Features:

- Stable Pod names.
- Stable network identities when combined with a headless Service.
- Ordered deployment and scaling by default.
- Persistent storage association through `volumeClaimTemplates`.

Example:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: nginx-headless
spec:
  clusterIP: None
  selector:
    app: nginx
  ports:
    - port: 80
      name: web
---
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: nginx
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
          ports:
            - containerPort: 80
              name: web
```

Pod names:

```text
nginx-0
nginx-1
nginx-2
```

Scaling:

```bash
kubectl scale statefulset nginx --replicas=5
```

Inspect:

```bash
kubectl get statefulsets
kubectl get pods -l app=nginx
```

### StatefulSet with persistent storage

```yaml
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: web
spec:
  serviceName: web
  replicas: 2
  selector:
    matchLabels:
      app: web
  template:
    metadata:
      labels:
        app: web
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

Each StatefulSet Pod gets its own PVC.

For example:

```text
data-web-0
data-web-1
```

## 10. DaemonSet

A DaemonSet ensures that a Pod runs on each eligible node.

Common use cases:

- Log collection agents.
- Monitoring agents.
- CNI networking agents.
- Node-level security agents.

Example:

```yaml
apiVersion: apps/v1
kind: DaemonSet
metadata:
  name: node-exporter
spec:
  selector:
    matchLabels:
      app: node-exporter
  template:
    metadata:
      labels:
        app: node-exporter
    spec:
      containers:
        - name: exporter
          image: prom/node-exporter
```

Create:

```bash
kubectl apply -f daemonset.yaml
```

Inspect:

```bash
kubectl get daemonsets
kubectl get pods -o wide
```

A DaemonSet normally creates one Pod per eligible node. Node selectors, affinity, and tolerations can affect which nodes are eligible.

## 11. Jobs

A Job creates Pods that run until a task completes successfully.

Example:

```yaml
apiVersion: batch/v1
kind: Job
metadata:
  name: hello-job
spec:
  completions: 1
  parallelism: 1
  template:
    spec:
      restartPolicy: Never
      containers:
        - name: hello
          image: busybox
          command: ["sh", "-c", "echo Hello Kubernetes"]
```

Important fields:

| Field | Meaning |
|---|---|
| `completions` | Number of successful completions required |
| `parallelism` | Maximum number of concurrently running Pods |
| `backoffLimit` | Number of retries before Job failure |
| `activeDeadlineSeconds` | Maximum time allowed for the Job |

Example:

```yaml
spec:
  completions: 5
  parallelism: 2
  backoffLimit: 3
```

This requests five successful completions, with up to two Pods running concurrently.

Commands:

```bash
kubectl get jobs
kubectl describe job hello-job
kubectl get pods -l job-name=hello-job
kubectl logs job/hello-job
```

## 12. CronJobs

CronJobs create Jobs on a schedule.

Example:

```yaml
apiVersion: batch/v1
kind: CronJob
metadata:
  name: backup
spec:
  schedule: "*/5 * * * *"
  jobTemplate:
    spec:
      template:
        spec:
          restartPolicy: OnFailure
          containers:
            - name: backup
              image: busybox
              command: ["sh", "-c", "date; echo Backup completed"]
```

Cron format:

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
| `0 2 * * *` | Every day at 2 AM |
| `0 0 * * 0` | Every Sunday at midnight |

Important CronJob fields:

- `schedule`
- `concurrencyPolicy`
- `startingDeadlineSeconds`
- `successfulJobsHistoryLimit`
- `failedJobsHistoryLimit`
- `suspend`

Concurrency policies:

| Policy | Meaning |
|---|---|
| Allow | Allow concurrent Jobs |
| Forbid | Do not start a new Job while the previous one is running |
| Replace | Replace the currently running Job with a new one |

Commands:

```bash
kubectl get cronjobs
kubectl describe cronjob backup
kubectl get jobs
```

## 13. Probes

Kubernetes uses probes to check container health.

### Liveness probe

Determines whether a container should be restarted.

### Readiness probe

Determines whether a Pod should receive traffic through Services.

### Startup probe

Allows slow-starting containers additional time before liveness and readiness checks begin.

Example:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: probe-example
spec:
  containers:
    - name: nginx
      image: nginx
      ports:
        - containerPort: 80
      startupProbe:
        httpGet:
          path: /
          port: 80
        failureThreshold: 30
        periodSeconds: 10
      livenessProbe:
        httpGet:
          path: /
          port: 80
        initialDelaySeconds: 10
        periodSeconds: 10
      readinessProbe:
        httpGet:
          path: /
          port: 80
        periodSeconds: 5
```

Probe comparison:

| Probe | Purpose | Failure behavior |
|---|---|---|
| Startup | Has application started? | Container is restarted after failure threshold |
| Liveness | Is application alive? | Container is restarted |
| Readiness | Can application receive traffic? | Pod is marked not ready |

Probe types:

- `httpGet`
- `tcpSocket`
- `exec`
- `grpc`

## 14. Resource requests and limits

Requests determine the resources Kubernetes uses for scheduling.

Limits define resource usage constraints enforced at runtime.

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

CPU:

```text
1000m = 1 CPU core
500m  = 0.5 CPU core
250m  = 0.25 CPU core
```

Memory:

```text
128Mi
256Mi
1Gi
```

Important:

- CPU limits can cause throttling.
- Exceeding a memory limit can cause an OOM kill.
- Scheduling decisions use resource requests, not current usage.

## 15. Lifecycle hooks

Container lifecycle hooks allow actions to run at specific lifecycle points.

### postStart

Runs after a container is created. It may execute concurrently with the container's entrypoint.

### preStop

Runs before a container is terminated.

Example:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: lifecycle-example
spec:
  containers:
    - name: nginx
      image: nginx
      lifecycle:
        postStart:
          exec:
            command: ["/bin/sh", "-c", "echo Started"]
        preStop:
          exec:
            command: ["/bin/sh", "-c", "sleep 10"]
```

## 16. Workload troubleshooting

### Pod Pending

```bash
kubectl get pods
kubectl describe pod <pod-name>
```

Possible causes:

- Insufficient CPU or memory.
- Node selector mismatch.
- Node affinity mismatch.
- Untolerated taint.
- PVC not bound.
- Resource quota exceeded.

### ImagePullBackOff

```bash
kubectl describe pod <pod-name>
```

Check:

- Image name.
- Image tag.
- Registry credentials.
- Network connectivity to registry.

### CrashLoopBackOff

```bash
kubectl describe pod <pod-name>
kubectl logs <pod-name>
kubectl logs <pod-name> --previous
```

Investigate application errors, incorrect commands, configuration, probes, and memory limits.

### OOMKilled

```bash
kubectl describe pod <pod-name>
kubectl get pod <pod-name> -o yaml
kubectl top pod <pod-name>
```

Check container memory limits and actual memory requirements.

### Deployment not progressing

```bash
kubectl get deployment
kubectl describe deployment <deployment-name>
kubectl rollout status deployment/<deployment-name>
kubectl get rs
kubectl get pods -o wide
```

Investigate:

- Invalid image.
- Failed readiness probes.
- Insufficient resources.
- Scheduling failures.
- Incorrect selectors or labels.

### Job failing

```bash
kubectl get jobs
kubectl describe job <job-name>
kubectl get pods -l job-name=<job-name>
kubectl logs <pod-name>
```

### StatefulSet Pod not starting

```bash
kubectl get statefulset
kubectl get pods -o wide
kubectl get pvc
kubectl describe pod <pod-name>
```

Investigate PVC binding, storage provisioning, scheduling, and ordered Pod creation.

## 17. Workload resource commands

```bash
# List workloads
kubectl get pods
kubectl get deployments
kubectl get replicasets
kubectl get statefulsets
kubectl get daemonsets
kubectl get jobs
kubectl get cronjobs

# Detailed inspection
kubectl describe pod <pod-name>
kubectl describe deployment <deployment-name>

# Container logs
kubectl logs <pod-name>
kubectl logs <pod-name> -c <container-name>
kubectl logs <pod-name> --previous

# Scaling
kubectl scale deployment nginx --replicas=3

# Rollout
kubectl rollout status deployment/nginx
kubectl rollout history deployment/nginx
kubectl rollout undo deployment/nginx

# Resource usage
kubectl top pods
kubectl top nodes

# YAML output
kubectl get deployment nginx -o yaml
kubectl get pod <pod-name> -o yaml
```

## 18. Workload comparison

| Feature | Deployment | StatefulSet | DaemonSet | Job | CronJob |
|---|---|---|---|---|---|
| Primary purpose | Stateless apps | Stateful apps | Node-level agents | One-time task | Scheduled task |
| Replica model | Desired replicas | Ordered identities | Per eligible node | Completions | Scheduled Jobs |
| Stable identity | No | Yes | Not its primary purpose | No | No |
| Persistent storage association | Possible | Commonly used | Possible | Possible | Possible |
| Typical example | Web server | Database | Log agent | Data migration | Scheduled backup |

## 19. CKA revision questions

1. What is the difference between a Pod and a Deployment?
2. What is the role of a ReplicaSet?
3. Why should Deployments normally be used instead of directly creating ReplicaSets?
4. What is the difference between Deployment and StatefulSet?
5. What is the purpose of a headless Service with a StatefulSet?
6. What is a DaemonSet?
7. How would you ensure a Pod runs on every eligible node?
8. What is the difference between a Job and a CronJob?
9. What is the difference between `completions` and `parallelism`?
10. What is the difference between readiness, liveness, and startup probes?
11. What happens when a liveness probe fails?
12. What happens when a readiness probe fails?
13. What is the difference between resource requests and limits?
14. What does OOMKilled mean?
15. How do you roll back a Deployment?
16. How do you inspect logs from a previously terminated container?

## 20. Official documentation

- [Pods](https://kubernetes.io/docs/concepts/workloads/pods/)
- [Deployments](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/)
- [ReplicaSets](https://kubernetes.io/docs/concepts/workloads/controllers/replicaset/)
- [StatefulSets](https://kubernetes.io/docs/concepts/workloads/controllers/statefulset/)
- [DaemonSets](https://kubernetes.io/docs/concepts/workloads/controllers/daemonset/)
- [Jobs](https://kubernetes.io/docs/concepts/workloads/controllers/job/)
- [CronJobs](https://kubernetes.io/docs/concepts/workloads/controllers/cron-jobs/)
- [Configure probes](https://kubernetes.io/docs/tasks/configure-pod-container/configure-liveness-readiness-startup-probes/)
- [Container resources](https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/)


# Kubernetes Storage

## Table of Contents

1. [Introduction](#1-introduction)
2. [Container Storage and Volumes](#2-container-storage-and-volumes)
3. [Volume Types](#3-volume-types)
4. [PersistentVolumes](#4-persistentvolumes)
5. [PersistentVolumeClaims](#5-persistentvolumeclaims)
6. [PersistentVolume Binding](#6-persistentvolume-binding)
7. [StorageClasses](#7-storageclasses)
8. [Dynamic Provisioning](#8-dynamic-provisioning)
9. [Access Modes](#9-access-modes)
10. [Reclaim Policies](#10-reclaim-policies)
11. [Volume Modes](#11-volume-modes)
12. [Volume Mounts and SubPath](#12-volume-mounts-and-subpath)
13. [Storage Topology and Binding](#13-storage-topology-and-binding)
14. [StatefulSets and Storage](#14-statefulsets-and-storage)
15. [Troubleshooting Storage](#15-troubleshooting-storage)
16. [Important Commands](#16-important-commands)
17. [CKA Revision Questions](#17-cka-revision-questions)
18. [Official Documentation](#18-official-documentation)

---

## 1. Introduction

Kubernetes provides storage abstractions that allow applications to use storage independently of their container lifecycle.

By default, data written inside a container's writable filesystem is tied to that container's lifecycle. If the container is replaced, that data may be lost.

Kubernetes storage solves this problem using Volumes and persistent storage resources.

### Main storage objects

| Object | Purpose |
|---|---|
| Volume | Storage available to containers in a Pod |
| PersistentVolume (PV) | Cluster-level representation of provisioned storage |
| PersistentVolumeClaim (PVC) | Request for storage by a workload |
| StorageClass | Defines how storage can be dynamically provisioned |
| CSI Driver | Integrates an external storage system with Kubernetes |

### Storage architecture

```text
             Application Pod
                   |
                   v
          PersistentVolumeClaim
                   |
                   v
            PersistentVolume
                   |
                   v
           Storage Infrastructure
                   |
          +--------+---------+
          |                  |
          v                  v
      Cloud Disk         Network Storage
      Azure Disk         NFS / Azure Files
      AWS EBS            Ceph / Other CSI
```

The application generally consumes a PVC. Kubernetes binds that claim to a suitable PV.

---

## 2. Container Storage and Volumes

### 2.1 Container filesystem

Each container has its own writable filesystem layer.

Data written into that layer is not a reliable persistent storage mechanism.

Example:

```text
Pod
 |
 +-- Container A
 |      /app/data
 |
 +-- Container B
        /app/data
```

Without a shared volume, the containers have separate filesystems.

### 2.2 Shared volume inside a Pod

Containers in the same Pod can mount the same volume.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: shared-volume-pod
spec:
  containers:
    - name: writer
      image: busybox:1.36
      command: ["sh", "-c", "while true; do date >> /data/log.txt; sleep 5; done"]
      volumeMounts:
        - name: shared-data
          mountPath: /data

    - name: reader
      image: busybox:1.36
      command: ["sh", "-c", "while true; do cat /data/log.txt; sleep 10; done"]
      volumeMounts:
        - name: shared-data
          mountPath: /data

  volumes:
    - name: shared-data
      emptyDir: {}
```

Both containers can access the same files through `/data`.

### 2.3 Volume lifecycle

A Pod volume exists for the lifetime of the Pod.

For an `emptyDir` volume:

- Data survives a container restart within the same Pod.
- Data is deleted when the Pod is removed from its node.

For persistent storage backed by a PV, the underlying storage can outlive the Pod.

---

## 3. Volume Types

Kubernetes supports several volume types.

### 3.1 emptyDir

An `emptyDir` volume is created when a Pod is assigned to a node.

It is useful for temporary data shared between containers.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: emptydir-pod
spec:
  containers:
    - name: nginx
      image: nginx
      volumeMounts:
        - name: cache
          mountPath: /cache

  volumes:
    - name: cache
      emptyDir: {}
```

Memory-backed emptyDir:

```yaml
volumes:
  - name: cache
    emptyDir:
      medium: Memory
      sizeLimit: 128Mi
```

This uses tmpfs. Its memory consumption counts against the memory limit of the container that writes the data.

Inspect:

```bash
kubectl describe pod emptydir-pod
```

### 3.2 hostPath

`hostPath` mounts a path from the node's filesystem into a Pod.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: hostpath-pod
spec:
  containers:
    - name: nginx
      image: nginx
      volumeMounts:
        - name: host-data
          mountPath: /data

  volumes:
    - name: host-data
      hostPath:
        path: /mnt/data
        type: DirectoryOrCreate
```

Common hostPath types:

| Type | Meaning |
|---|---|
| DirectoryOrCreate | Create directory if it does not exist |
| Directory | Directory must exist |
| FileOrCreate | Create file if it does not exist |
| File | File must exist |
| Socket | UNIX socket must exist |
| CharDevice | Character device must exist |
| BlockDevice | Block device must exist |

**Important:** hostPath data is node-local. If a Pod moves to another node, it may see a different path and different data.

It also has security implications because it exposes node filesystem paths to containers.

### 3.3 configMap volume

A ConfigMap can be mounted as files inside a container.

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: app-config
data:
  application.properties: |
    environment=production
    port=8080
---
apiVersion: v1
kind: Pod
metadata:
  name: config-volume-pod
spec:
  containers:
    - name: app
      image: busybox:1.36
      command: ["sh", "-c", "sleep 3600"]
      volumeMounts:
        - name: config
          mountPath: /etc/app

  volumes:
    - name: config
      configMap:
        name: app-config
```

The file is available at:

```text
/etc/app/application.properties
```

### 3.4 secret volume

A Secret can also be mounted as files.

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: app-secret
type: Opaque
stringData:
  username: admin
  password: password123
---
apiVersion: v1
kind: Pod
metadata:
  name: secret-volume-pod
spec:
  containers:
    - name: app
      image: busybox:1.36
      command: ["sh", "-c", "sleep 3600"]
      volumeMounts:
        - name: secret-data
          mountPath: /etc/secret
          readOnly: true

  volumes:
    - name: secret-data
      secret:
        secretName: app-secret
```

Files:

```text
/etc/secret/username
/etc/secret/password
```

### 3.5 PersistentVolume-backed volume

A Pod can use a PVC to mount persistent storage.

```yaml
volumes:
  - name: application-data
    persistentVolumeClaim:
      claimName: app-pvc
```

The PVC is created separately and referenced by the Pod.

---

## 4. PersistentVolumes

A PersistentVolume (PV) is a cluster-level storage resource.

It represents storage provisioned either manually by an administrator or dynamically through a StorageClass and provisioner.

### Static PV example

```yaml
apiVersion: v1
kind: PersistentVolume
metadata:
  name: pv-demo
spec:
  capacity:
    storage: 5Gi

  accessModes:
    - ReadWriteOnce

  persistentVolumeReclaimPolicy: Retain

  storageClassName: manual

  hostPath:
    path: /mnt/data
    type: DirectoryOrCreate
```

Apply:

```bash
kubectl apply -f pv.yaml
```

Check:

```bash
kubectl get pv
```

Example:

```text
NAME      CAPACITY   ACCESS MODES   RECLAIM POLICY   STATUS
pv-demo   5Gi        RWO            Retain           Available
```

### Important PV fields

| Field | Purpose |
|---|---|
| `capacity.storage` | Storage capacity |
| `accessModes` | Supported access modes |
| `persistentVolumeReclaimPolicy` | What happens after the claim is released |
| `storageClassName` | StorageClass associated with the PV |
| `volumeMode` | Filesystem or Block |
| `persistentVolumeSource` | Actual storage backend |

### Important

`hostPath` is useful for local labs and demonstrations. It is not a production replacement for a distributed or managed storage system.

---

## 5. PersistentVolumeClaims

A PersistentVolumeClaim (PVC) is a request for storage.

A Pod normally references the PVC rather than directly referencing the PV.

### PVC example

```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: app-pvc
spec:
  accessModes:
    - ReadWriteOnce

  storageClassName: manual

  resources:
    requests:
      storage: 2Gi
```

Apply:

```bash
kubectl apply -f pvc.yaml
```

Check:

```bash
kubectl get pvc
```

Example:

```text
NAME      STATUS   VOLUME    CAPACITY   ACCESS MODES
app-pvc   Bound    pv-demo   5Gi        RWO
```

### PVC to PV matching

Kubernetes considers factors including:

- Requested storage capacity.
- Access modes.
- StorageClass.
- Volume mode.
- Selector constraints, if specified.
- Volume topology and other binding constraints.

A PV must be suitable for the PVC before binding can occur.

### Use PVC in a Pod

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: storage-pod
spec:
  containers:
    - name: nginx
      image: nginx
      volumeMounts:
        - name: app-storage
          mountPath: /usr/share/nginx/html

  volumes:
    - name: app-storage
      persistentVolumeClaim:
        claimName: app-pvc
```

The container now accesses the PVC-backed storage at:

```text
/usr/share/nginx/html
```

---

## 6. PersistentVolume Binding

The lifecycle of a PV and PVC includes several states.

### PV states

| State | Meaning |
|---|---|
| Available | PV is available for binding |
| Bound | PV is bound to a PVC |
| Released | PVC was deleted, but the PV is not yet available for another claim |
| Failed | Automatic reclamation failed |

### PVC states

| State | Meaning |
|---|---|
| Pending | Not yet bound |
| Bound | Successfully bound to a PV |
| Lost | Previously bound PV is no longer available |

### Binding flow

```text
        PV created
            |
            v
         Available
            |
            v
        PVC created
            |
            v
     Matching PV found?
        /        \
      Yes         No
       |           |
       v           v
     Bound       Pending
       |
       v
    Pod uses PVC
```

### Inspect binding

```bash
kubectl get pv
kubectl get pvc
kubectl describe pvc app-pvc
```

### Common reasons for Pending PVC

- No suitable PV exists.
- Requested capacity is too large.
- Access modes do not match.
- StorageClass is incorrect.
- Dynamic provisioner is unavailable.
- Volume topology prevents binding.
- PVC selector does not match an available PV.

---

## 7. StorageClasses

A StorageClass describes how storage can be dynamically provisioned.

It connects PVC requests to a storage provisioner.

Examples of storage systems include:

- AWS EBS CSI.
- Azure Disk CSI.
- Azure File CSI.
- Google Persistent Disk CSI.
- Ceph CSI.

### Example StorageClass

The following is an illustrative StorageClass. The provisioner and parameters must match an installed CSI driver.

```yaml
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: example-storage
provisioner: example.csi.storage.k8s.io
parameters:
  type: fast
reclaimPolicy: Delete
volumeBindingMode: WaitForFirstConsumer
allowVolumeExpansion: true
```

### Important fields

| Field | Meaning |
|---|---|
| `provisioner` | Driver responsible for creating storage |
| `parameters` | Driver-specific configuration |
| `reclaimPolicy` | Reclaim behavior for dynamically created PVs |
| `volumeBindingMode` | When PV binding or provisioning happens |
| `allowVolumeExpansion` | Whether supported volumes can be expanded |

### Inspect StorageClasses

```bash
kubectl get storageclass
```

Short form:

```bash
kubectl get sc
```

Describe:

```bash
kubectl describe storageclass <storage-class-name>
```

### Default StorageClass

A StorageClass can be marked as the default.

Inspect:

```bash
kubectl get sc
```

Look for:

```text
(default)
```

A PVC without `storageClassName` may use the default StorageClass.

Important distinction:

- Omitting `storageClassName` can allow default StorageClass assignment.
- Setting `storageClassName: ""` explicitly requests no StorageClass.

---

## 8. Dynamic Provisioning

Dynamic provisioning automatically creates storage when a PVC requests it through a StorageClass.

### Static provisioning

```text
Administrator
     |
     v
Creates PV
     |
     v
User creates PVC
     |
     v
PVC binds to existing PV
```

### Dynamic provisioning

```text
User creates PVC
       |
       v
PVC references StorageClass
       |
       v
CSI Provisioner
       |
       v
Creates storage backend
       |
       v
Creates PV
       |
       v
PVC becomes Bound
```

### Dynamic PVC example

```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: dynamic-pvc
spec:
  accessModes:
    - ReadWriteOnce

  storageClassName: example-storage

  resources:
    requests:
      storage: 10Gi
```

Apply:

```bash
kubectl apply -f dynamic-pvc.yaml
```

Check:

```bash
kubectl get pvc
kubectl get pv
kubectl describe pvc dynamic-pvc
```

If the provisioner is configured correctly, it creates a backing volume and PV.

### Important

A StorageClass does not itself store data or provide a storage backend. The configured provisioner or CSI driver must be installed and functional.

---

## 9. Access Modes

Access modes describe how a volume can be mounted by nodes or workloads.

| Access mode | Meaning |
|---|---|
| ReadWriteOnce (RWO) | Read-write mounting by a single node |
| ReadOnlyMany (ROX) | Read-only mounting by many nodes |
| ReadWriteMany (RWX) | Read-write mounting by many nodes |
| ReadWriteOncePod (RWOP) | Read-write mounting by a single Pod |

### ReadWriteOnce

```yaml
accessModes:
  - ReadWriteOnce
```

This is a node-level access mode, not a guarantee that only one Pod can use the volume. Multiple Pods on the same node may be able to use an RWO volume, depending on the storage driver and configuration.

### ReadOnlyMany

```yaml
accessModes:
  - ReadOnlyMany
```

Multiple nodes can mount the volume read-only when supported by the storage backend.

### ReadWriteMany

```yaml
accessModes:
  - ReadWriteMany
```

Multiple nodes can mount the volume for read-write access when supported by the storage backend.

Typical examples include suitable NFS or shared file storage configurations.

### ReadWriteOncePod

```yaml
accessModes:
  - ReadWriteOncePod
```

Restricts read-write mounting to a single Pod cluster-wide. Support depends on the CSI driver and Kubernetes version.

### Important

Access modes describe the mount capability requested or supported. They do not necessarily enforce application-level file locking or data consistency.

---

## 10. Reclaim Policies

The reclaim policy determines what happens to a PV after its PVC is deleted and the PV is released.

Two important policies are:

### 10.1 Retain

The underlying storage is retained after the PVC is deleted.

```yaml
persistentVolumeReclaimPolicy: Retain
```

Typical lifecycle:

```text
PVC deleted
    |
    v
PV becomes Released
    |
    v
Underlying data retained
    |
    v
Administrator handles cleanup or recovery
```

The PV generally needs manual intervention before it can be reused.

### 10.2 Delete

The backing storage is deleted when the PV is released, according to the provisioner's behavior.

```yaml
persistentVolumeReclaimPolicy: Delete
```

Typical lifecycle:

```text
PVC deleted
    |
    v
PV released
    |
    v
Provisioner deletes backing storage
```

### Compare

| Policy | Behavior |
|---|---|
| Retain | Keep underlying storage for manual recovery or cleanup |
| Delete | Delete the backing storage when supported by the provisioner |

### Inspect reclaim policy

```bash
kubectl get pv
kubectl describe pv <pv-name>
```

### Change reclaim policy

```bash
kubectl patch pv <pv-name> \
  -p '{"spec":{"persistentVolumeReclaimPolicy":"Retain"}}'
```

For important data, inspect the reclaim policy before deleting PVCs.

---

## 11. Volume Modes

A PV can expose storage in two modes.

### Filesystem

The default mode.

```yaml
volumeMode: Filesystem
```

The storage is mounted as a filesystem into the container.

Example:

```text
/data
```

### Block

The volume is exposed as a raw block device.

```yaml
volumeMode: Block
```

Example:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: block-pod
spec:
  containers:
    - name: app
      image: busybox:1.36
      command: ["sh", "-c", "sleep 3600"]
      volumeDevices:
        - name: block-storage
          devicePath: /dev/xvda

  volumes:
    - name: block-storage
      persistentVolumeClaim:
        claimName: block-pvc
```

### Compare

| Filesystem | Block |
|---|---|
| Mounted as a filesystem | Exposed as a raw device |
| Uses `volumeMounts` | Uses `volumeDevices` |
| Common application storage | Specialized applications managing block devices |

---

## 12. Volume Mounts and SubPath

### 12.1 volumeMounts

Mount a volume into a container:

```yaml
volumeMounts:
  - name: app-data
    mountPath: /data
```

### 12.2 readOnly

Mount a volume read-only:

```yaml
volumeMounts:
  - name: app-data
    mountPath: /data
    readOnly: true
```

### 12.3 subPath

`subPath` mounts a specific directory or file from a volume instead of mounting the entire volume root.

Example:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: subpath-pod
spec:
  containers:
    - name: nginx
      image: nginx
      volumeMounts:
        - name: app-data
          mountPath: /usr/share/nginx/html
          subPath: website

  volumes:
    - name: app-data
      persistentVolumeClaim:
        claimName: app-pvc
```

The container sees the `website` directory from the volume at:

```text
/usr/share/nginx/html
```

### Important

A ConfigMap or Secret mounted using `subPath` does not receive the normal automatic update behavior of a full-volume mount.

---

## 13. Storage Topology and Binding

Storage may be tied to a particular node or availability zone.

For example, a cloud block disk may only attach to nodes in a particular zone.

Kubernetes must consider this topology when scheduling Pods that use the volume.

### 13.1 Immediate binding

With:

```yaml
volumeBindingMode: Immediate
```

The PV is provisioned or bound as soon as the PVC is created.

This may create a volume before Kubernetes knows which node the Pod will run on.

### 13.2 WaitForFirstConsumer

With:

```yaml
volumeBindingMode: WaitForFirstConsumer
```

Provisioning or binding is delayed until a Pod using the PVC is scheduled.

This allows Kubernetes to consider the Pod's scheduling constraints and storage topology together.

Example:

```yaml
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: zonal-storage
provisioner: example.csi.storage.k8s.io
volumeBindingMode: WaitForFirstConsumer
```

### Why it matters

```text
Pod requires storage
       |
       v
Scheduler evaluates Pod placement
       |
       v
Storage topology considered
       |
       v
Volume provisioned or bound
       |
       v
Pod scheduled
```

This is particularly useful for topology-constrained storage such as zonal block volumes.

---

## 14. StatefulSets and Storage

StatefulSets are commonly used for applications that need stable identities and persistent storage.

Examples:

- Databases.
- Message queues.
- Distributed storage systems.
- Stateful application clusters.

### VolumeClaimTemplates

A StatefulSet can automatically create one PVC per Pod using `volumeClaimTemplates`.

Example:

```yaml
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: database
spec:
  serviceName: database
  replicas: 2

  selector:
    matchLabels:
      app: database

  template:
    metadata:
      labels:
        app: database
    spec:
      containers:
        - name: database
          image: postgres:16
          volumeMounts:
            - name: database-storage
              mountPath: /var/lib/postgresql/data

  volumeClaimTemplates:
    - metadata:
        name: database-storage
      spec:
        accessModes:
          - ReadWriteOnce
        storageClassName: example-storage
        resources:
          requests:
            storage: 5Gi
```

This creates PVCs with names similar to:

```text
database-storage-database-0
database-storage-database-1
```

Each StatefulSet Pod gets its own claim.

### Important behavior

- Pod identities are stable.
- Each replica gets its own PVC from the claim template.
- Recreating a StatefulSet Pod normally allows it to reuse its existing PVC.
- Deleting a StatefulSet does not automatically mean its PVCs are deleted.
- PVC retention behavior can be configured through StatefulSet PVC retention policy in supported Kubernetes versions.

---

## 15. Troubleshooting Storage

### Step 1: Check PVC status

```bash
kubectl get pvc -A
```

Look for:

```text
STATUS
Pending
Bound
Lost
```

### Step 2: Describe the PVC

```bash
kubectl describe pvc <pvc-name>
```

Check:

- StorageClass.
- Requested capacity.
- Access modes.
- Volume mode.
- Events.
- Provisioning errors.

### Step 3: Check available PVs

```bash
kubectl get pv
```

Inspect a specific PV:

```bash
kubectl describe pv <pv-name>
```

### Step 4: Check StorageClass

```bash
kubectl get sc
kubectl describe sc <storage-class-name>
```

Verify:

- Provisioner name.
- Parameters.
- Reclaim policy.
- Volume binding mode.
- Expansion support.

### Step 5: Check CSI components

```bash
kubectl get pods -A | grep -i csi
kubectl get csidrivers
kubectl get csinodes
```

Inspect relevant CSI controller and node-plugin logs:

```bash
kubectl logs -n <namespace> <csi-controller-pod>
kubectl logs -n <namespace> <csi-node-pod>
```

The actual Pod names and containers depend on the CSI implementation.

### Step 6: Check the Pod

```bash
kubectl describe pod <pod-name>
```

Common events:

| Event | Possible cause |
|---|---|
| `persistentvolumeclaim not found` | PVC name is incorrect or claim does not exist |
| `pod has unbound immediate PersistentVolumeClaims` | PVC is not bound |
| `ProvisioningFailed` | CSI provisioner or storage backend failure |
| `FailedMount` | Mount operation failed |
| `FailedAttachVolume` | Volume attachment failed |
| `Multi-Attach error` | Volume cannot be attached to multiple nodes as requested |
| `Insufficient storage` | No suitable storage capacity is available |

### Step 7: Check node and volume attachment

```bash
kubectl get nodes
kubectl get volumeattachments
kubectl describe volumeattachment <volumeattachment-name>
```

`VolumeAttachment` objects are used by CSI drivers that implement attach/detach operations.

### Common scenarios

#### Scenario A: PVC remains Pending

Check:

```bash
kubectl describe pvc <pvc-name>
kubectl get pv
kubectl get sc
```

Possible fixes:

- Create a suitable PV.
- Correct the StorageClass.
- Install or repair the CSI provisioner.
- Correct access modes or capacity.
- Check volume topology.

#### Scenario B: Pod remains ContainerCreating

Check:

```bash
kubectl describe pod <pod-name>
```

If you see:

```text
FailedMount
```

Investigate the volume mount, CSI node plugin, filesystem, and storage backend.

#### Scenario C: Multi-Attach error

A common example is trying to attach a single-node read-write block volume to Pods on different nodes.

Investigate:

- Access mode.
- Storage driver capabilities.
- Whether another Pod still uses the volume.
- Whether the old node has released the volume.
- Whether the workload requires shared storage.

Do not assume that changing a PVC access mode alone makes the underlying storage support multi-node access.

---

## 16. Important Commands

### PV and PVC

```bash
kubectl get pv
kubectl get pvc
kubectl get pvc -A
kubectl describe pv <pv-name>
kubectl describe pvc <pvc-name>
kubectl delete pvc <pvc-name>
```

### StorageClass

```bash
kubectl get storageclass
kubectl get sc
kubectl describe sc <storage-class-name>
```

### CSI

```bash
kubectl get csidrivers
kubectl get csinodes
kubectl get volumeattachments
kubectl describe volumeattachment <name>
```

### Pod storage troubleshooting

```bash
kubectl describe pod <pod-name>
kubectl get pods -o wide
kubectl get events --sort-by=.lastTimestamp
```

### Inspect complete YAML

```bash
kubectl get pv <pv-name> -o yaml
kubectl get pvc <pvc-name> -o yaml
kubectl get sc <storage-class-name> -o yaml
```

---

## 17. CKA Revision Questions

### Question 1: Create a PersistentVolume

Create a PV named `pv-demo` with:

- Capacity: 5Gi
- Access mode: ReadWriteOnce
- StorageClass: manual
- Reclaim policy: Retain
- Host path: `/mnt/data`

**Expected concept:** PersistentVolume manifest.

### Question 2: Create a PVC

Create a PVC named `app-pvc` requesting:

- Storage: 2Gi
- Access mode: ReadWriteOnce
- StorageClass: manual

**Expected concept:** PersistentVolumeClaim.

### Question 3: Use PVC in a Pod

Create a Pod named `storage-pod` using image `nginx` and mount `app-pvc` at `/usr/share/nginx/html`.

**Expected concept:** `persistentVolumeClaim` under `volumes` and `volumeMounts` under the container.

### Question 4: Create emptyDir

Create a Pod with an `emptyDir` volume mounted at `/cache`.

**Expected concept:** Pod-level `volumes` and container-level `volumeMounts`.

### Question 5: Create a hostPath volume

Create a Pod mounting node directory `/mnt/data` at `/data` using `DirectoryOrCreate`.

**Expected concept:** `hostPath`.

### Question 6: PVC Pending

A PVC remains Pending.

What should you check?

**Answer:**

- PV availability.
- StorageClass.
- Requested capacity.
- Access modes.
- Volume mode.
- Provisioner health.
- PVC events.

### Question 7: Reclaim Policy

What happens when a PVC using a PV with `Retain` policy is deleted?

**Answer:** The PV is released, but the underlying storage is retained for manual recovery or cleanup.

### Question 8: Dynamic Provisioning

Create a PVC that requests 10Gi using StorageClass `fast-storage`.

**Expected concept:** PVC with `storageClassName: fast-storage`.

### Question 9: Access Modes

Explain the difference between:

- ReadWriteOnce.
- ReadOnlyMany.
- ReadWriteMany.
- ReadWriteOncePod.

**Expected concept:** Understand node-level versus single-Pod access semantics.

### Question 10: StatefulSet Storage

Create a StatefulSet with two replicas where each Pod gets a 5Gi PVC.

**Expected concept:** `volumeClaimTemplates`.

### Question 11: Storage Expansion

A PVC needs to grow from 5Gi to 10Gi.

What must you check?

**Answer:**

- StorageClass has `allowVolumeExpansion: true`.
- CSI driver supports expansion.
- Storage backend supports the requested change.

Example patch:

```bash
kubectl patch pvc app-pvc \
  -p '{"spec":{"resources":{"requests":{"storage":"10Gi"}}}}'
```

### Question 12: Volume Troubleshooting

A Pod is stuck in ContainerCreating and reports:

```text
FailedMount
```

What should you investigate?

**Answer:**

- PVC and PV status.
- VolumeAttachment, if applicable.
- CSI node plugin.
- Mount configuration.
- Node and storage backend health.
- Pod events.

---

## 18. Official Documentation

- [Volumes](https://kubernetes.io/docs/concepts/storage/volumes/)
- [Persistent Volumes](https://kubernetes.io/docs/concepts/storage/persistent-volumes/)
- [Storage Classes](https://kubernetes.io/docs/concepts/storage/storage-classes/)
- [Dynamic Volume Provisioning](https://kubernetes.io/docs/concepts/storage/dynamic-provisioning/)
- [Storage Capacity](https://kubernetes.io/docs/concepts/storage/storage-capacity/)
- [Volume Snapshots](https://kubernetes.io/docs/concepts/storage/volume-snapshots/)
- [CSI Drivers](https://kubernetes-csi.github.io/docs/)
- [StatefulSets](https://kubernetes.io/docs/concepts/workloads/controllers/statefulset/)

---

## Quick Revision

| Concept | Remember |
|---|---|
| emptyDir | Temporary Pod-scoped storage |
| hostPath | Node filesystem mounted into Pod |
| PV | Cluster-level persistent storage resource |
| PVC | Request for persistent storage |
| StorageClass | Defines dynamic provisioning |
| CSI | Storage integration interface |
| Static provisioning | Administrator creates PV |
| Dynamic provisioning | Storage provisioner creates PV |
| RWO | Read-write mounting by one node |
| ROX | Read-only mounting by many nodes |
| RWX | Read-write mounting by many nodes |
| RWOP | Read-write mounting by one Pod |
| Retain | Keep backing storage after claim release |
| Delete | Delete backing storage when supported |
| Filesystem | Mount as a filesystem |
| Block | Expose raw block device |
| WaitForFirstConsumer | Delay binding/provisioning until Pod scheduling |
| volumeClaimTemplates | Create per-Pod PVCs for StatefulSets |

**Most important CKA troubleshooting sequence:**

```text
Pod
 |
 v
kubectl describe pod
 |
 v
Check PVC
 |
 v
kubectl describe pvc
 |
 v
Check PV
 |
 v
Check StorageClass
 |
 v
Check CSI components
 |
 v
Check VolumeAttachment and storage backend
```


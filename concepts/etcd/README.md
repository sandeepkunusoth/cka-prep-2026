# etcd – Kubernetes Cluster Database

A practical guide to understanding etcd architecture, distributed consensus, cluster state management, certificates, backup and restore, and troubleshooting.

## Table of Contents

1. [Introduction](#1-introduction)
2. [What is etcd?](#2-what-is-etcd)
3. [etcd Architecture](#3-etcd-architecture)
4. [Raft Consensus Algorithm](#4-raft-consensus-algorithm)
5. [Leader Election and Quorum](#5-leader-election-and-quorum)
6. [How Kubernetes Uses etcd](#6-how-kubernetes-uses-etcd)
7. [etcd Deployment in Kubernetes](#7-etcd-deployment-in-kubernetes)
8. [Important Configuration Arguments](#8-important-configuration-arguments)
9. [Client URLs vs Peer URLs](#9-client-urls-vs-peer-urls)
10. [etcd Certificates and TLS](#10-etcd-certificates-and-tls)
11. [etcdctl Commands](#11-etcdctl-commands)
12. [etcd Health Checks](#12-etcd-health-checks)
13. [etcd Backup and Snapshot](#13-etcd-backup-and-snapshot)
14. [etcd Restore](#14-etcd-restore)
15. [etcd Maintenance](#15-etcd-maintenance)
16. [etcd Failure Scenarios](#16-etcd-failure-scenarios)
17. [Important Ports and Paths](#17-important-ports-and-paths)
18. [CKA Revision Questions](#18-cka-revision-questions)
19. [Official Documentation](#19-official-documentation)

---

# 1. Introduction

etcd is a distributed, consistent key-value store used by Kubernetes to persist cluster state.

It is one of the most critical components of the Kubernetes control plane.

Kubernetes uses etcd to store information about:

- Pods
- Deployments
- ReplicaSets
- Services
- ConfigMaps
- Secrets
- Nodes
- Namespaces
- PersistentVolumeClaims
- Other Kubernetes API objects

If etcd becomes unavailable, the API server may be unable to perform operations that require reading or writing persistent cluster state.

**Important:** etcd stores Kubernetes cluster state, not application container data or PersistentVolume contents.

# 2. What is etcd?

etcd is an open-source distributed key-value database.

It provides:

- Strong consistency.
- Distributed coordination.
- Reliable key-value storage.
- Leader-based consensus.
- Watch mechanisms.
- Atomic transactions.
- Snapshot and recovery capabilities.

## Example key-value storage

Conceptually, Kubernetes resource information is stored under keys such as:

```text
/registry/pods/default/nginx
/registry/namespaces/default
/registry/deployments/default/nginx
/registry/services/specs/default/nginx
/registry/secrets/default/app-secret
```

These are illustrative examples of Kubernetes storage keys.

Inspecting etcd directly is generally not necessary for normal Kubernetes administration. Prefer the Kubernetes API for accessing cluster resources.

# 3. etcd Architecture

An etcd cluster consists of multiple members that communicate with each other.

In a highly available Kubernetes control plane, etcd is commonly deployed with three or five members.

## 3.1 Architecture Diagram

```text
                  Kubernetes API
                        |
                        |
                  kube-apiserver
                        |
                        |
                  etcd client port
                       2379
                        |
            +-----------+-----------+
            |           |           |
            v           v           v
        +-------+   +-------+   +-------+
        | etcd 1|   | etcd 2|   | etcd 3|
        |Leader |   |Follower|  |Follower|
        +-------+   +-------+   +-------+
            ^           ^           ^
            |           |           |
            +-----------+-----------+
                 Peer communication
                      Port 2380
```

## 3.2 etcd Members

Each etcd member maintains a copy of the replicated data.

Members participate in the Raft consensus protocol.

There are two important roles:

**Leader**
- Coordinates cluster consensus.
- Receives and replicates proposed changes.
- Coordinates committing entries.

**Follower**
- Receives replicated entries.
- Participates in elections.
- Responds to leader heartbeats.

The leader can change when an election occurs.

## 3.3 Single-node vs Multi-node etcd

| Feature | Single-node | Multi-node |
|---|---|---|
| Members | 1 | 3 or 5 commonly |
| High availability | No | Yes, if quorum is maintained |
| Failure tolerance | None | Depends on cluster size |
| Production suitability | Limited | Preferred for HA |

# 4. Raft Consensus Algorithm

Raft is a consensus algorithm used by etcd to maintain consistency across distributed members.

It ensures that members agree on the order of committed changes.

## 4.1 Raft Roles

Raft has three states:

| Role | Responsibility |
|---|---|
| Leader | Coordinates log replication |
| Follower | Receives entries and follows leader |
| Candidate | Requests votes during elections |

## 4.2 How Raft Works

Example: A client wants to update a key.

1. Client sends a request to etcd.
2. The leader receives the request.
3. Leader appends the operation to its Raft log.
4. Leader replicates the entry to followers.
5. A majority of members acknowledge the entry.
6. The entry becomes committed.
7. The leader applies the committed entry.
8. The operation is acknowledged to the client.

```text
           Client Request
                 |
                 v
             Leader
                 |
          Append log entry
                 |
          +------+------+
          |             |
          v             v
       Follower 1    Follower 2
          |             |
          +------+------+
                 |
          Majority achieved
                 |
                 v
             Commit
                 |
                 v
           Apply change
```

## 4.3 Why Consensus Matters

Imagine a three-member etcd cluster.

If one member fails, the remaining two can still maintain quorum.

This allows the cluster to continue accepting writes.

Without consensus, different members could disagree about the committed cluster state.

# 5. Leader Election and Quorum

Quorum is the minimum number of members required to maintain consensus.

Formula:

\[
Quorum = \left\lfloor\frac{N}{2}\right\rfloor + 1
\]

Where N is the total number of voting members.

## 5.1 Quorum Examples

| Members | Quorum | Failure tolerance |
|---:|---:|---:|
| 1 | 1 | 0 |
| 2 | 2 | 0 |
| 3 | 2 | 1 |
| 4 | 3 | 1 |
| 5 | 3 | 2 |
| 6 | 4 | 2 |
| 7 | 4 | 3 |

**Important:** Adding more members does not always increase failure tolerance efficiently. Odd-sized clusters are generally preferred.

## 5.2 What Happens When the Leader Fails?

For a three-member cluster:

1. Leader becomes unavailable.
2. Followers stop receiving heartbeats.
3. An election is initiated.
4. A follower becomes a candidate.
5. Members vote.
6. A candidate receiving a majority becomes the new leader.
7. Cluster operations resume after election.

## 5.3 What Happens When Quorum Is Lost?

Example:

Three-member cluster:

- Member 1: Down
- Member 2: Down
- Member 3: Running

Only one member remains, but quorum requires two.

Consequences:

- New writes cannot be committed.
- API server operations requiring etcd writes fail.
- Cluster state cannot be safely updated.
- Existing workloads may continue running on worker nodes.

Remember: Existing containers do not automatically stop just because etcd loses quorum.

# 6. How Kubernetes Uses etcd

The API server is the primary interface between Kubernetes and etcd.

The general flow:

```text
             kubectl
                |
                v
           API Server
                |
          Authentication
                |
          Authorization
                |
          Admission
                |
                v
              etcd
                |
          Persist state
                |
                v
          API Response
```

Example:

Create a Deployment:

```bash
kubectl create deployment nginx --image=nginx
```

What happens?

1. kubectl sends a request to the API server.
2. API server validates the request.
3. API server processes admission and authorization.
4. Deployment information is persisted in etcd.
5. Deployment controller observes the new object.
6. ReplicaSet controller creates Pods.
7. Scheduler assigns Pods to nodes.
8. Kubelet starts the containers.

## Important

Controllers and schedulers interact with Kubernetes through the API server rather than directly modifying etcd.

# 7. etcd Deployment in Kubernetes

In kubeadm-based clusters, etcd is commonly deployed as a static Pod.

Manifest location:

```text
/etc/kubernetes/manifests/etcd.yaml
```

Check:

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

Check etcd Pod:

```bash
kubectl get pods -n kube-system | grep etcd
```

Check container:

```bash
crictl ps -a | grep etcd
```

Inspect logs:

```bash
crictl logs <etcd-container-id>
```

Inspect manifest:

```bash
cat /etc/kubernetes/manifests/etcd.yaml
```

# 8. Important Configuration Arguments

The etcd static Pod manifest contains important startup arguments.

Example:

```yaml
spec:
  containers:
  - name: etcd
    image: registry.k8s.io/etcd:<version>
    command:
    - etcd
    - --name=controlplane
    - --data-dir=/var/lib/etcd
    - --listen-client-urls=https://127.0.0.1:2379
    - --advertise-client-urls=https://127.0.0.1:2379
    - --listen-peer-urls=https://127.0.0.1:2380
    - --initial-advertise-peer-urls=https://127.0.0.1:2380
```

## Important Arguments Explained

| Argument | Meaning |
|---|---|
| `--name` | Name of the etcd member |
| `--data-dir` | Directory containing etcd data |
| `--listen-client-urls` | URLs on which etcd listens for client requests |
| `--advertise-client-urls` | URLs advertised to clients |
| `--listen-peer-urls` | URLs on which etcd listens for peer communication |
| `--initial-advertise-peer-urls` | Peer URLs advertised by the member |
| `--initial-cluster` | Initial cluster member configuration |
| `--initial-cluster-state` | Initial cluster state |
| `--cert-file` | Server certificate |
| `--key-file` | Server private key |
| `--trusted-ca-file` | Trusted CA certificate |
| `--client-cert-auth` | Enables client certificate authentication |

Always inspect the actual manifest because arguments vary between cluster configurations.

# 9. Client URLs vs Peer URLs

This is a particularly important CKA concept.

etcd uses two different communication channels.

## 9.1 Client URLs

Used by external clients such as kube-apiserver to communicate with etcd.

Default port:

```text
2379
```

Example:

```text
https://127.0.0.1:2379
```

Important arguments:

```text
--listen-client-urls
--advertise-client-urls
```

## 9.2 Peer URLs

Used for communication between etcd members.

Default port:

```text
2380
```

Example:

```text
https://192.168.1.10:2380
```

Important arguments:

```text
--listen-peer-urls
--initial-advertise-peer-urls
```

## Comparison

| Feature | Client URLs | Peer URLs |
|---|---|---|
| Purpose | Client communication | Member communication |
| Default port | 2379 | 2380 |
| Used by | API server, etcdctl | Other etcd members |
| Protocol | HTTP/HTTPS | HTTP/HTTPS |

**Memory trick:**

- 2379 = Client
- 2380 = Peer

# 10. etcd Certificates and TLS

etcd uses TLS to secure communication.

In kubeadm clusters, common certificates are stored under:

```text
/etc/kubernetes/pki/etcd/
```

Important certificate files:

| File | Purpose |
|---|---|
| ca.crt | etcd Certificate Authority |
| server.crt | etcd server certificate |
| server.key | etcd server private key |
| peer.crt | etcd peer certificate |
| peer.key | etcd peer private key |
| healthcheck-client.crt | Health check client certificate |
| healthcheck-client.key | Health check client private key |

The API server also uses an etcd client certificate, commonly located at:

```text
/etc/kubernetes/pki/apiserver-etcd-client.crt
/etc/kubernetes/pki/apiserver-etcd-client.key
```

## Inspect Certificate Expiration

```bash
openssl x509 \
  -in /etc/kubernetes/pki/etcd/server.crt \
  -noout -dates -subject
```

Inspect certificate details:

```bash
openssl x509 \
  -in /etc/kubernetes/pki/etcd/server.crt \
  -text -noout
```

Check kubeadm certificate expiration:

```bash
kubeadm certs check-expiration
```

## Common TLS Problems

- Expired server certificate.
- Incorrect CA certificate.
- Certificate hostname mismatch.
- Incorrect client certificate.
- Incorrect private key path.
- Peer certificate authentication failure.

# 11. etcdctl Commands

`etcdctl` is the command-line utility for interacting with etcd.

For modern etcd deployments, use API version 3.

```bash
export ETCDCTL_API=3
```

## 11.1 Set Common Variables

For a typical kubeadm etcd installation:

```bash
export ETCDCTL_API=3

export ETCDCTL_ENDPOINTS=https://127.0.0.1:2379

export ETCDCTL_CACERT=/etc/kubernetes/pki/etcd/ca.crt

export ETCDCTL_CERT=/etc/kubernetes/pki/etcd/healthcheck-client.crt

export ETCDCTL_KEY=/etc/kubernetes/pki/etcd/healthcheck-client.key
```

Check the certificate and endpoint configuration against the etcd manifest before using these values.

## 11.2 Check Endpoint Health

```bash
etcdctl endpoint health
```

## 11.3 Check Endpoint Status

```bash
etcdctl endpoint status --write-out=table
```

Displays:
- Endpoint
- Member ID
- Version
- Database size
- Is leader
- Raft term
- Raft index

## 11.4 List Members

```bash
etcdctl member list --write-out=table
```

## 11.5 Check Database Size

```bash
etcdctl endpoint status --write-out=table
```

Inspect the database size field.

## 11.6 Get a Key

```bash
etcdctl get <key>
```

## 11.7 Get All Keys

```bash
etcdctl get "" --prefix --keys-only
```

Use direct etcd key inspection carefully. Avoid exposing Secret values in terminal logs or shared output.

## 11.8 Check Cluster Health

```bash
etcdctl endpoint health --cluster
```

This checks the endpoints discovered from the member list, subject to network reachability and certificate configuration.

# 12. etcd Health Checks

etcd provides health and status commands.

## Endpoint Health

```bash
etcdctl endpoint health
```

Expected output resembles:

```text
127.0.0.1:2379 is healthy:
successfully committed proposal
```

## Endpoint Status

```bash
etcdctl endpoint status --write-out=table
```

## Member List

```bash
etcdctl member list --write-out=table
```

## Check etcd Pod

```bash
kubectl get pods -n kube-system | grep etcd
```

## Check etcd Container

```bash
crictl ps -a | grep etcd
```

## Check etcd Logs

```bash
crictl logs <etcd-container-id>
```

# 13. etcd Backup and Snapshot

etcd backup is one of the most important CKA topics.

A snapshot captures the etcd database at a particular point in time.

In a kubeadm cluster, take snapshots using `etcdctl`.

## 13.1 Take Snapshot

First, configure the variables from Section 11.

```bash
etcdctl snapshot save /opt/etcd-backup.db
```

## 13.2 Verify Snapshot

```bash
etcdutl snapshot status /opt/etcd-backup.db \
  --write-out=table
```

This displays information such as:
- Hash
- Revision
- Total keys
- Total size

## 13.3 Check Backup File

```bash
ls -lh /opt/etcd-backup.db
```

## 13.4 Important Backup Considerations

- Take snapshots regularly.
- Store backups outside the etcd data directory.
- Keep backups in a secure location.
- Verify that snapshots are valid.
- Test restore procedures.
- Protect backup files because they contain sensitive cluster state, including Secret data.

**Remember:** A successful snapshot command does not replace testing your recovery procedure.

# 14. etcd Restore

Restoring etcd is an important practical administration task.

The general process:

1. Take or locate a valid snapshot.
2. Stop the existing etcd static Pod.
3. Restore the snapshot into a new data directory.
4. Update the etcd manifest to use the restored directory.
5. Start etcd.
6. Verify endpoint health.
7. Verify Kubernetes API functionality.

## 14.1 Restore Snapshot

Example:

```bash
etcdutl snapshot restore /opt/etcd-backup.db \
  --data-dir=/var/lib/etcd-restored
```

The restored data directory is created from the snapshot.

For multi-member clusters, restore is a cluster recovery operation: use the correct member names, peer URLs and initial cluster configuration for the intended replacement cluster. Do not independently restore multiple old members as though they can simply rejoin their previous cluster.

## 14.2 Stop the Static Pod

In a kubeadm cluster, kubelet manages the static Pod.

Move the etcd manifest outside the watched directory:

```bash
mkdir -p /root/manifests-backup

mv /etc/kubernetes/manifests/etcd.yaml \
   /root/manifests-backup/
```

Wait until the etcd container has stopped:

```bash
crictl ps -a | grep etcd
```

Be careful: perform this only during an intentional maintenance or recovery procedure.

## 14.3 Update the etcd Manifest

Edit:

```bash
vi /root/manifests-backup/etcd.yaml
```

Update the data directory argument:

```yaml
- --data-dir=/var/lib/etcd-restored
```

Also update the hostPath volume and mount paths so that the restored directory is actually mounted into the container.

Example:

```yaml
volumeMounts:
- name: etcd-data
  mountPath: /var/lib/etcd-restored

volumes:
- name: etcd-data
  hostPath:
    path: /var/lib/etcd-restored
    type: DirectoryOrCreate
```

Preserve the rest of the original etcd configuration, including certificates, probes and networking.

Move the corrected manifest back:

```bash
mv /root/manifests-backup/etcd.yaml \
   /etc/kubernetes/manifests/
```

Kubelet will detect the manifest and recreate the static Pod.

## 14.4 Verify Restore

```bash
crictl ps -a | grep etcd
```

Check logs:

```bash
crictl logs <etcd-container-id>
```

Check endpoint health:

```bash
etcdctl endpoint health
```

Check Kubernetes:

```bash
kubectl get nodes

kubectl get pods -A
```

**Important:** For an actual restore, preserve the original manifest and data directory until recovery has been verified. Follow the etcd and Kubernetes version-specific recovery procedure, especially for multi-member clusters.

# 15. etcd Maintenance

## 15.1 Defragmentation

etcd can accumulate unused database space after deletions and updates.

Defragmentation reclaims backend database space.

Command:

```bash
etcdctl defrag
```

For a multi-member cluster, defragment members one at a time and monitor cluster health. Defragmentation can temporarily block database operations on the member being processed.

## 15.2 Compact Revision History

Compaction removes older revisions that are no longer needed.

Example:

```bash
etcdctl compact <revision>
```

Check the current revision:

```bash
etcdctl endpoint status --write-out=table
```

Use the correct revision and understand the impact on watchers before compacting.

## 15.3 Member List

```bash
etcdctl member list --write-out=table
```

Member addition and removal should only be performed as part of a planned membership change or recovery procedure.

# 16. etcd Failure Scenarios

| Scenario | Symptoms | Investigation |
|---|---|---|
| etcd container stopped | API operations fail | `crictl ps -a` |
| etcd endpoint unreachable | API server errors | `etcdctl endpoint health` |
| Leader unavailable | Election occurs | `etcdctl endpoint status` |
| Quorum lost | Writes cannot commit | `etcdctl member list` |
| Disk full | Database operations fail | `df -h` |
| Certificate expired | TLS errors | `openssl x509` |
| Incorrect peer URL | Members cannot communicate | Inspect etcd manifest |
| Data directory issue | etcd fails to start | etcd logs and data-dir |
| Database corruption | etcd startup or integrity errors | etcd logs and snapshot recovery |

## Scenario 1: etcd Pod is CrashLoopBackOff

Investigation:

```bash
kubectl get pods -n kube-system | grep etcd

crictl ps -a | grep etcd

crictl logs <container-id>

cat /etc/kubernetes/manifests/etcd.yaml
```

Possible causes:
- Incorrect data directory.
- Invalid certificate paths.
- Port conflict.
- Invalid startup arguments.
- Insufficient disk space.

## Scenario 2: API Server Cannot Connect to etcd

Symptoms:

```text
connection refused
```

Investigation:

```bash
ss -lntp | grep 2379

etcdctl endpoint health

crictl logs <apiserver-container-id>

crictl logs <etcd-container-id>
```

Inspect:

```text
--etcd-servers
```

in the API server manifest.

Compare it with the actual etcd client listening address.

## Scenario 3: etcd Certificate Expired

Investigation:

```bash
kubeadm certs check-expiration
```

Inspect:

```bash
openssl x509 \
  -in /etc/kubernetes/pki/etcd/server.crt \
  -noout -dates
```

Identify the expired certificate and follow the appropriate certificate renewal procedure.

## Scenario 4: Disk Space Exhaustion

Investigation:

```bash
df -h

df -i

du -sh /var/lib/etcd
```

Check etcd logs for disk or quota errors.

Do not manually delete files from the etcd data directory.

## Scenario 5: etcd Quorum Lost

Investigation:

```bash
etcdctl member list --write-out=table

etcdctl endpoint health --cluster
```

Identify:
- Healthy members.
- Unavailable members.
- Current leader.
- Whether a majority is available.

Recover using the appropriate member recovery or snapshot restore procedure.

---

# 17. Important Ports and Paths

## Ports

| Port | Purpose |
|---|---|
| 2379 | etcd client communication |
| 2380 | etcd peer communication |

## Paths

| Path | Purpose |
|---|---|
| `/etc/kubernetes/manifests/etcd.yaml` | etcd static Pod manifest |
| `/var/lib/etcd` | Default etcd data directory |
| `/etc/kubernetes/pki/etcd/` | etcd certificates |
| `/etc/kubernetes/pki/apiserver-etcd-client.crt` | API server etcd client certificate |
| `/etc/kubernetes/pki/apiserver-etcd-client.key` | API server etcd client private key |

---

# 18. CKA Revision Questions

These questions should be practised separately in `questions/cluster-administration/` and `questions/troubleshooting/`.

1. What is etcd?
2. Why does Kubernetes use etcd?
3. What information is stored in etcd?
4. What is the Raft consensus algorithm?
5. What is the difference between a leader and follower?
6. What is quorum?
7. How many members can fail in a five-member etcd cluster?
8. What happens when etcd loses quorum?
9. What is the difference between client URLs and peer URLs?
10. What are ports 2379 and 2380 used for?
11. How do you check etcd endpoint health?
12. How do you list etcd cluster members?
13. How do you take an etcd snapshot?
14. How do you verify an etcd snapshot?
15. How do you restore an etcd snapshot?
16. Where is the etcd manifest located in kubeadm?
17. Where are etcd certificates stored?
18. What happens when the etcd leader fails?
19. What is etcd defragmentation?
20. What happens if the etcd data directory becomes unavailable?

---

# 19. Official Documentation

- [etcd Official Documentation](https://etcd.io/docs/)
- [etcd Operations Guide](https://etcd.io/docs/v3.5/op-guide/)
- [etcd Backup and Restore](https://etcd.io/docs/v3.5/op-guide/recovery/)
- [etcdctl Reference](https://etcd.io/docs/v3.5/dev-guide/interacting_v3/)
- [Kubernetes Operating etcd Clusters](https://kubernetes.io/docs/tasks/administer-cluster/configure-upgrade-etcd/)
- [Kubernetes Certificate Management](https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/kubeadm-certs/)

---

## Key Takeaways

- etcd is Kubernetes' persistent key-value database.
- Raft maintains consensus across etcd members.
- Quorum is essential for committing changes.
- 2379 is used for client communication.
- 2380 is used for peer communication.
- Kubernetes API server communicates with etcd.
- etcd snapshots are essential for disaster recovery.
- Never manually modify or delete files inside the etcd data directory.

**Understand etcd deeply. A healthy etcd cluster is fundamental to a healthy Kubernetes control plane.**


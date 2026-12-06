
# Kubernetes CNI – Container Network Interface

## 1. What is CNI?

CNI stands for **Container Network Interface**. It is a specification that defines how container networking is configured.

In Kubernetes, CNI plugins provide network connectivity to Pods.

Kubernetes expects the container runtime to invoke CNI plugins when a Pod sandbox is created and removed.

CNI is responsible for tasks such as:

- Assigning IP addresses to Pods.
- Creating network interfaces inside Pod network namespaces.
- Connecting Pods to the node network.
- Configuring routes.
- Enabling communication between Pods across nodes.
- Cleaning up network resources when Pods are removed.

**Important:** Kubernetes does not implement the Pod network itself. A CNI plugin provides the networking implementation.

## 2. Kubernetes networking requirements

A Kubernetes cluster network should support these fundamental requirements:

1. Every Pod gets its own IP address.
2. Pods can communicate with other Pods without NAT in the normal Pod-to-Pod networking model.
3. Nodes can communicate with Pods.
4. Containers within the same Pod share the Pod network namespace and can communicate through localhost.

Example:

```text
                 Kubernetes Cluster
+--------------------------------------------------+
|                                                  |
|  Node 1                         Node 2           |
|                                                  |
|  Pod A                          Pod C            |
|  10.244.1.2                     10.244.2.2       |
|     |                              |             |
|  Pod B                          Pod D            |
|  10.244.1.3                     10.244.2.3       |
|     |                              |             |
|     +--------- Cluster Network ----+             |
|                                                  |
+--------------------------------------------------+
```

Pod A can communicate directly with Pod C using its Pod IP, assuming the cluster networking implementation and policies permit it.

## 3. How CNI works when a Pod is created

Typical sequence:

1. Kubernetes schedules a Pod to a node.
2. Kubelet asks the container runtime to create the Pod sandbox.
3. The runtime creates the Pod network namespace.
4. The runtime invokes the configured CNI plugin.
5. The CNI plugin creates/configures the network interface.
6. The plugin assigns an IP address.
7. Routes and other networking configuration are installed.
8. The runtime starts the containers in the Pod sandbox.

Simplified flow:

```text
kubectl apply
     |
     v
API Server
     |
     v
Scheduler
     |
     v
Kubelet on selected node
     |
     v
Container Runtime
     |
     v
Create Pod Sandbox
     |
     v
Invoke CNI Plugin
     |
     v
Create veth / interface
     |
     v
Assign Pod IP
     |
     v
Configure routes
     |
     v
Start containers
```

When the Pod is removed, the runtime invokes the CNI cleanup operation to remove the networking configuration.

## 4. CNI configuration files

On a typical Linux Kubernetes node, CNI configuration files are located at:

```bash
/etc/cni/net.d/
```

Inspect them:

```bash
ls -l /etc/cni/net.d/
```

Example configuration:

```json
{
  "cniVersion": "0.4.0",
  "name": "mynet",
  "type": "bridge",
  "bridge": "cni0",
  "isGateway": true,
  "ipMasq": true,
  "ipam": {
    "type": "host-local",
    "subnet": "10.244.1.0/24"
  }
}
```

Important fields:

| Field | Purpose |
|---|---|
| `cniVersion` | CNI specification version |
| `name` | Network name |
| `type` | CNI plugin type |
| `bridge` | Linux bridge interface |
| `ipam` | IP address management configuration |
| `subnet` | IP address range |

CNI plugin binaries are commonly installed under:

```bash
/opt/cni/bin/
```

Inspect:

```bash
ls -l /opt/cni/bin/
```

The exact paths and configuration depend on the Kubernetes distribution and container runtime configuration.

## 5. CNI and IPAM

IPAM means **IP Address Management**.

It manages the assignment of IP addresses to Pods.

Common IPAM approaches include:

- `host-local`: Allocates addresses from a locally configured range.
- DHCP-based IPAM: Uses DHCP to allocate addresses.
- Cloud or plugin-specific IPAM: Uses infrastructure-specific address allocation.

Example:

```json
{
  "type": "bridge",
  "bridge": "cni0",
  "ipam": {
    "type": "host-local",
    "subnet": "10.244.1.0/24"
  }
}
```

The IPAM plugin allocates an available IP address from the configured subnet.

## 6. Common CNI plugins

### Flannel

<escape> </escape>
<badge color="info">Overlay networking</badge>

<escape> </escape>
<AsyncImage query="Flannel Kubernetes networking architecture VXLAN diagram" aspectRatio="16:9" width="100%" />

Flannel provides a simple overlay network for Kubernetes.

It commonly uses VXLAN to transport traffic between nodes.

Typical components:

- Flannel DaemonSet.
- `flanneld` process.
- Node subnet allocation.
- VXLAN interfaces when using VXLAN backend.

Check Flannel:

```bash
kubectl get pods -n kube-flannel
kubectl get daemonsets -A
kubectl logs -n kube-flannel <flannel-pod>
```

Inspect interfaces:

```bash
ip link
ip addr
ip route
```

Common Flannel interfaces:

```text
flannel.1
cni0
```

The exact interfaces depend on the backend and configuration.

### Calico

<badge color="info">Routing and policy</badge>

<AsyncImage query="Calico Kubernetes networking architecture BGP IPIP VXLAN diagram" aspectRatio="16:9" width="100%" />

Calico provides:

- Pod networking.
- NetworkPolicy enforcement.
- IP address management.
- Routing between nodes.
- Optional BGP-based routing.
- Overlay networking options such as IP-in-IP and VXLAN.

Check Calico:

```bash
kubectl get pods -n calico-system
kubectl get pods -n kube-system
kubectl get daemonsets -A
```

Depending on the installation, inspect:

```bash
kubectl logs -n calico-system <calico-node-pod>
```

Calico installations may use different namespaces and resource names.

### Cilium

<badge color="info">eBPF-based networking</badge>

<AsyncImage query="Cilium Kubernetes eBPF networking architecture diagram" aspectRatio="16:9" width="100%" />

Cilium uses eBPF to provide networking, security, and observability.

Features include:

- Pod networking.
- NetworkPolicy enforcement.
- eBPF-based packet processing.
- Network observability.
- Optional kube-proxy replacement.

Useful commands:

```bash
kubectl get pods -n kube-system
cilium status
cilium connectivity test
```

The Cilium CLI must be installed to use the `cilium` commands.

### Comparison

| Feature | Flannel | Calico | Cilium |
|---|---|---|---|
| Pod networking | Yes | Yes | Yes |
| NetworkPolicy | Not by itself | Yes | Yes |
| Overlay networking | Yes | Optional | Optional |
| BGP routing | No | Yes | Supported |
| eBPF | No | Optional | Core technology |

## 7. Pod networking: veth pairs

Linux network namespaces isolate networking resources.

Each Pod has a network namespace.

A common networking implementation uses a virtual Ethernet pair:

- One interface exists inside the Pod network namespace.
- The other interface exists on the host.
- The host-side interface connects to a bridge or another networking datapath.

Example:

```text
Pod Network Namespace                  Host Network Namespace

+--------------------+                 +----------------------+
|                    |                 |                      |
| eth0 --------------|-----------------| vethXXXX             |
|                    |     veth pair   |       |              |
+--------------------+                 |       v              |
                                       |      cni0            |
                                       |       |              |
                                       |   Node networking    |
                                       +----------------------+
```

Inspect interfaces:

```bash
ip link
ip addr
```

Inside a Pod:

```bash
kubectl exec -it <pod-name> -- ip addr
kubectl exec -it <pod-name> -- ip route
```

## 8. Pod-to-Pod communication

### Same node

Two Pods on the same node communicate through the node's networking implementation.

### Different nodes

Pods on different nodes communicate through the cluster networking implementation.

For an overlay network, traffic may be encapsulated between nodes.

For a routed network, the underlying network may route Pod CIDRs directly.

Example:

```text
Node 1                                  Node 2

Pod A                                   Pod B
10.244.1.2                              10.244.2.2
   |                                       |
   v                                       v
Node networking                         Node networking
   |                                       |
   +----------- Node-to-node --------------+
```

The precise packet path depends on the CNI plugin and its configuration.

## 9. Pod CIDR and node subnet

A Pod CIDR is the address range used for Pod IP allocation.

Example:

```text
Cluster Pod CIDR: 10.244.0.0/16

Node 1 Pod CIDR: 10.244.1.0/24
Node 2 Pod CIDR: 10.244.2.0/24
Node 3 Pod CIDR: 10.244.3.0/24
```

Check node Pod CIDRs:

```bash
kubectl get nodes -o wide
kubectl get nodes -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.spec.podCIDR}{"\n"}{end}'
```

Check Pod IPs:

```bash
kubectl get pods -A -o wide
```

## 10. kube-proxy and CNI are different

Do not confuse CNI with kube-proxy.

| CNI | kube-proxy |
|---|---|
| Provides Pod networking | Implements Service virtual IP forwarding |
| Assigns Pod IPs through its IPAM integration | Routes Service traffic to backend endpoints |
| Configures interfaces and routes | Commonly uses iptables or IPVS |
| Supports Pod connectivity | Supports ClusterIP and NodePort traffic |

Some CNI solutions, such as Cilium, can replace kube-proxy.

Check whether kube-proxy exists:

```bash
kubectl get pods -n kube-system -o wide
kubectl get daemonset -n kube-system
```

## 11. CNI troubleshooting

### Scenario 1: Pods stuck in ContainerCreating

Check:

```bash
kubectl get pods -A -o wide
kubectl describe pod <pod-name>
```

Look for events such as:

```text
FailedCreatePodSandBox
Failed to setup network for sandbox
CNI plugin not initialized
```

Check CNI configuration:

```bash
ls -l /etc/cni/net.d/
ls -l /opt/cni/bin/
```

Check CNI Pods:

```bash
kubectl get pods -A -o wide
kubectl get daemonsets -A
```

Check kubelet:

```bash
systemctl status kubelet
journalctl -u kubelet -n 100 --no-pager
```

### Scenario 2: CNI DaemonSet Pods are failing

Check:

```bash
kubectl get pods -A
kubectl describe pod <cni-pod> -n <namespace>
kubectl logs <cni-pod> -n <namespace>
```

Investigate:

- Image pull failures.
- Incorrect CNI configuration.
- Missing privileges or mounts.
- Kernel compatibility.
- IP address exhaustion.
- Routing or firewall issues.

### Scenario 3: Pod IP is not assigned

Check:

```bash
kubectl describe pod <pod-name>
kubectl get pod <pod-name> -o wide
```

On the node:

```bash
ls -l /etc/cni/net.d/
ls -l /opt/cni/bin/
ip addr
ip route
```

Check the CNI plugin logs and IPAM configuration.

### Scenario 4: Pods on the same node communicate, but cross-node communication fails

Investigate:

```bash
kubectl get nodes -o wide
kubectl get pods -A -o wide
```

On both nodes:

```bash
ip addr
ip route
ip link
```

Check:

- Overlay tunnel interfaces.
- Node routes.
- Firewall rules.
- Cloud network security rules.
- MTU configuration.
- CNI agent health.

### Scenario 5: Flannel is CrashLoopBackOff

```bash
kubectl get pods -n kube-flannel -o wide
kubectl describe pod <flannel-pod> -n kube-flannel
kubectl logs <flannel-pod> -n kube-flannel
```

Inspect node networking:

```bash
ip link
ip route
ip addr
```

Check whether the Flannel configuration and backend are correct.

## 12. CKA practical commands

```bash
# Check CNI Pods
kubectl get pods -A -o wide

# Check all DaemonSets
kubectl get daemonsets -A

# Check Pod IPs
kubectl get pods -A -o wide

# Check node Pod CIDRs
kubectl get nodes -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.spec.podCIDR}{"\n"}{end}'

# Inspect node networking
ip addr
ip route
ip link

# Inspect CNI configuration
ls -l /etc/cni/net.d/

# Inspect CNI binaries
ls -l /opt/cni/bin/

# Check kubelet logs
journalctl -u kubelet -n 100 --no-pager
```

## 13. CKA revision questions

1. What is CNI?
2. What is the responsibility of a CNI plugin?
3. What happens when a Pod sandbox is created?
4. What is IPAM?
5. Where are CNI configuration files commonly stored?
6. Where are CNI plugin binaries commonly stored?
7. What is the difference between CNI and kube-proxy?
8. What is a veth pair?
9. What is a Pod CIDR?
10. How would you troubleshoot `FailedCreatePodSandBox`?
11. How would you investigate cross-node Pod connectivity failure?
12. Can a cluster use Cilium without kube-proxy?

## 14. Official documentation

- [Kubernetes cluster networking](https://kubernetes.io/docs/concepts/cluster-administration/networking/)
- [CNI specification](https://github.com/containernetworking/cni)
- [Calico documentation](https://docs.tigera.io/calico/latest/about/)
- [Flannel documentation](https://github.com/flannel-io/flannel)
- [Cilium documentation](https://docs.cilium.io/)


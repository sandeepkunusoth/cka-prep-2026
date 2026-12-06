# Kubernetes Services and Networking

## Table of Contents

1. [Introduction](#1-introduction)
2. [Kubernetes Pod Networking](#2-kubernetes-pod-networking)
3. [Kubernetes Services](#3-kubernetes-services)
4. [ClusterIP Service](#4-clusterip-service)
5. [NodePort Service](#5-nodeport-service)
6. [LoadBalancer Service](#6-loadbalancer-service)
7. [Headless Services](#7-headless-services)
8. [Service Selectors and EndpointSlices](#8-service-selectors-and-endpointslices)
9. [Service DNS](#9-service-dns)
10. [kube-proxy and Service Routing](#10-kube-proxy-and-service-routing)
11. [Network Policies](#11-network-policies)
12. [Ingress and Gateway API](#12-ingress-and-gateway-api)
13. [Troubleshooting Service Connectivity](#13-troubleshooting-service-connectivity)
14. [Important Commands](#14-important-commands)
15. [CKA Revision Questions](#15-cka-revision-questions)
16. [Official Documentation](#16-official-documentation)

---

## 1. Introduction

Kubernetes networking enables communication between:

- Containers within the same Pod.
- Different Pods on the same node.
- Pods on different nodes.
- Pods and Services.
- Applications inside the cluster and external clients.

Kubernetes networking follows a few fundamental principles:

1. Every Pod gets its own IP address.
2. Containers within the same Pod share the Pod network namespace and can communicate through `localhost`.
3. Pods should be able to communicate with other Pods without NAT in a correctly configured cluster network.
4. Services provide stable virtual IP addresses and DNS names for accessing a group of Pods.

### Basic architecture

```text
                 External Client
                       |
                       v
                 NodePort / LB
                       |
                       v
                 Kubernetes Service
                       |
                +------+------+
                |             |
                v             v
             Pod-1          Pod-2
           10.244.1.5     10.244.2.7
                |             |
                +------+------+
                       |
                 Pod Network
```

A Pod IP is not a stable application endpoint. Pods can be recreated and receive different IP addresses.

A Service provides a stable endpoint for accessing matching Pods.

---

## 2. Kubernetes Pod Networking

### 2.1 Pod IP address

Every Pod receives an IP address from the cluster's Pod network.

Check Pod IPs:

```bash
kubectl get pods -o wide
```

Example:

```text
NAME       READY   STATUS    IP
nginx-1    1/1     Running   10.244.1.5
nginx-2    1/1     Running   10.244.2.7
```

The IP addresses are assigned by the cluster networking implementation.

### 2.2 Container communication inside a Pod

Containers inside the same Pod share:

- Network namespace.
- Pod IP address.
- Port space.

They can communicate using `localhost`.

Example:

```text
Pod
 |
 +-- Container A: application
 |      listens on localhost:8080
 |
 +-- Container B: sidecar
        connects to localhost:8080
```

Two containers in the same Pod cannot independently bind to the same IP and port combination.

### 2.3 Pod-to-Pod communication

Pods should be able to communicate directly using Pod IP addresses, including across nodes, without requiring application-level NAT.

Example:

```bash
kubectl exec -it nginx-1 -- curl http://10.244.2.7
```

This assumes the destination Pod listens on the requested port and network policies permit the connection.

### 2.4 CNI – Container Network Interface

Kubernetes uses a container networking implementation to configure Pod networking.

Examples:

- Calico
- Cilium
- Flannel
- Weave Net

The CNI implementation is responsible for configuring networking for Pods.

Depending on the implementation, it may provide:

- Pod IP allocation.
- Network interfaces.
- Routes.
- Overlay networking.
- Network policy enforcement.

Inspect networking Pods:

```bash
kubectl get pods -n kube-system -o wide
```

For example, Calico components may run as a DaemonSet:

```bash
kubectl get daemonsets -n kube-system
```

### 2.5 Important distinction

| Component | Responsibility |
|---|---|
| CNI plugin | Configures Pod networking |
| kube-proxy | Implements Service virtual IP routing in clusters using kube-proxy |
| CoreDNS | Provides DNS-based service discovery |
| NetworkPolicy | Defines permitted Pod traffic, enforced by a supporting network plugin |

Not every cluster uses kube-proxy. Some networking implementations, such as Cilium, can replace kube-proxy functionality.

---

## 3. Kubernetes Services

A Service provides a stable network endpoint for accessing a group of Pods.

Without a Service, clients would need to track individual Pod IP addresses.

### Why Services are needed

Suppose a Deployment has three replicas:

```text
                 Application
                      |
                      v
                 Pod IP changes
                      |
          +-----------+-----------+
          |           |           |
          v           v           v
        Pod-1       Pod-2       Pod-3
      10.244.1.5  10.244.1.6  10.244.1.7
```

If a Pod is deleted and recreated, its IP may change.

A Service provides a stable virtual IP and DNS name:

```text
              nginx-service
                10.96.0.10
                     |
          +----------+----------+
          |          |          |
          v          v          v
        Pod-1      Pod-2      Pod-3
```

The Service selects Pods using labels and routes traffic to eligible endpoints.

### Service types

| Type | Purpose |
|---|---|
| ClusterIP | Internal cluster access |
| NodePort | Exposes a Service on a port on each eligible node |
| LoadBalancer | Requests an external load balancer through the configured environment |
| ExternalName | Maps a Service name to an external DNS name |

---

## 4. ClusterIP Service

ClusterIP is the default Service type.

It exposes the Service on an internal virtual IP address that is normally reachable from within the cluster.

### Create a Deployment

```bash
kubectl create deployment nginx --image=nginx --replicas=3
```

Check Pods:

```bash
kubectl get pods -o wide
```

### Expose the Deployment

```bash
kubectl expose deployment nginx \
  --name=nginx-service \
  --port=80 \
  --target-port=80 \
  --type=ClusterIP
```

Check Service:

```bash
kubectl get svc
```

Example:

```text
NAME            TYPE        CLUSTER-IP     PORT(S)
nginx-service   ClusterIP   10.96.0.10     80/TCP
```

### ClusterIP YAML

```yaml
apiVersion: v1
kind: Service
metadata:
  name: nginx-service
spec:
  type: ClusterIP
  selector:
    app: nginx
  ports:
    - name: http
      protocol: TCP
      port: 80
      targetPort: 80
```

### Important fields

| Field | Meaning |
|---|---|
| `port` | Port exposed by the Service |
| `targetPort` | Port on the backend Pod |
| `protocol` | TCP, UDP or SCTP |
| `selector` | Labels used to select backend Pods |
| `type` | Service exposure type |

### Port vs targetPort

Consider:

```yaml
ports:
  - port: 8080
    targetPort: 80
```

A client connects to:

```text
Service-IP:8080
```

The traffic is forwarded to a backend Pod on:

```text
Pod-IP:80
```

---

## 5. NodePort Service

NodePort exposes a Service on a port on each eligible node.

The usual default NodePort range is:

```text
30000-32767
```

The range is configurable in the API server.

### NodePort YAML

```yaml
apiVersion: v1
kind: Service
metadata:
  name: nginx-nodeport
spec:
  type: NodePort
  selector:
    app: nginx
  ports:
    - port: 80
      targetPort: 80
      nodePort: 30080
```

Apply:

```bash
kubectl apply -f nodeport.yaml
```

Access the application using:

```text
http://<NodeIP>:30080
```

Traffic flow:

```text
External Client
      |
      v
Node IP:30080
      |
      v
Service
      |
      v
Backend Pod:80
```

### Generate NodePort using kubectl

```bash
kubectl expose deployment nginx \
  --name=nginx-nodeport \
  --type=NodePort \
  --port=80 \
  --target-port=80
```

Inspect:

```bash
kubectl get svc nginx-nodeport
```

### Important

A NodePort Service also has a ClusterIP.

NodePort does not mean the Service loses its internal ClusterIP.

---

## 6. LoadBalancer Service

LoadBalancer exposes a Service externally using an external load balancer provided by the cluster environment or an integrated load-balancer implementation.

Example:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: nginx-lb
spec:
  type: LoadBalancer
  selector:
    app: nginx
  ports:
    - port: 80
      targetPort: 80
```

Apply:

```bash
kubectl apply -f loadbalancer.yaml
```

Check:

```bash
kubectl get svc nginx-lb
```

Example:

```text
NAME       TYPE           CLUSTER-IP    EXTERNAL-IP
nginx-lb   LoadBalancer   10.96.0.20    203.0.113.10
```

The external IP depends on the environment and may remain pending if no load-balancer implementation is available.

### Traffic flow

```text
External Client
      |
      v
External Load Balancer
      |
      v
Kubernetes Service
      |
      v
Backend Pods
```

### Important

Creating a LoadBalancer Service does not itself install or provide a load balancer. The cluster environment needs an implementation that can provision or advertise the external endpoint.

---

## 7. Headless Services

A headless Service does not allocate a ClusterIP.

Set:

```yaml
clusterIP: None
```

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
      targetPort: 80
```

Create:

```bash
kubectl apply -f headless.yaml
```

Check:

```bash
kubectl get svc nginx-headless
```

Example:

```text
NAME             TYPE        CLUSTER-IP
nginx-headless   ClusterIP   None
```

### Normal vs headless Service

| Normal Service | Headless Service |
|---|---|
| Has a ClusterIP | No ClusterIP |
| DNS generally returns Service virtual IP | DNS can return endpoint Pod IPs |
| Service-level virtual IP routing | Client can discover individual endpoints |
| Common for ordinary application access | Common with StatefulSets and direct endpoint discovery |

Headless Services are commonly used with StatefulSets.

### StatefulSet example

```yaml
apiVersion: v1
kind: Service
metadata:
  name: database
spec:
  clusterIP: None
  selector:
    app: database
  ports:
    - port: 5432
      targetPort: 5432
---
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
          ports:
            - containerPort: 5432
```

StatefulSet Pods can have stable DNS identities such as:

```text
database-0.database.default.svc.cluster.local
database-1.database.default.svc.cluster.local
```

The actual readiness and DNS publication behavior depends on the Service configuration, including `publishNotReadyAddresses`.

---

## 8. Service Selectors and EndpointSlices

A Service uses a selector to identify the Pods that should receive traffic.

### Example

Pod labels:

```yaml
metadata:
  labels:
    app: nginx
```

Service selector:

```yaml
spec:
  selector:
    app: nginx
```

The labels must match.

### Inspect Service endpoints

```bash
kubectl get endpoints nginx-service
```

EndpointSlices are the scalable API representation of Service backends.

```bash
kubectl get endpointslices
```

Inspect:

```bash
kubectl describe endpointslice <endpoint-slice-name>
```

### Common issue: Service has no endpoints

Suppose the Service selector is:

```yaml
selector:
  app: nginx
```

But the Pods have:

```yaml
labels:
  app: web
```

The Service does not select those Pods.

Check:

```bash
kubectl get pods --show-labels
kubectl describe svc nginx-service
kubectl get endpoints nginx-service
kubectl get endpointslices
```

Fix the Service selector or the Pod labels so they match.

### Services without selectors

A Service can be created without a selector.

This is useful when the backend endpoints are managed externally or manually.

In such cases, EndpointSlices or other supported endpoint mechanisms can be managed separately.

---

## 9. Service DNS

Kubernetes provides service discovery through DNS.

CoreDNS is commonly used as the cluster DNS provider.

### Service DNS format

```text
<service-name>.<namespace>.svc.cluster.local
```

Example:

```text
nginx-service.default.svc.cluster.local
```

From a Pod in the same namespace, the short name often works:

```bash
curl http://nginx-service
```

From another namespace, use:

```bash
curl http://nginx-service.default
```

Fully qualified name:

```bash
curl http://nginx-service.default.svc.cluster.local
```

### DNS examples

| Service | DNS name |
|---|---|
| nginx in default | `nginx.default.svc.cluster.local` |
| database in production | `database.production.svc.cluster.local` |
| redis in cache | `redis.cache.svc.cluster.local` |

### Check CoreDNS

```bash
kubectl get pods -n kube-system
kubectl get svc -n kube-system
```

Inspect CoreDNS:

```bash
kubectl get deployment coredns -n kube-system
kubectl logs -n kube-system deployment/coredns
```

### Test DNS from a temporary Pod

```bash
kubectl run dns-test \
  --image=busybox:1.36 \
  --restart=Never \
  --command -- sleep 3600
```

Run DNS lookup:

```bash
kubectl exec dns-test -- nslookup nginx-service
```

Check a fully qualified name:

```bash
kubectl exec dns-test -- nslookup nginx-service.default.svc.cluster.local
```

Delete the test Pod:

```bash
kubectl delete pod dns-test
```

### Inspect Pod DNS configuration

```bash
kubectl exec <pod-name> -- cat /etc/resolv.conf
```

Typical configuration contains:

```text
nameserver <cluster-dns-service-ip>
search default.svc.cluster.local svc.cluster.local cluster.local
options ndots:5
```

The exact values depend on cluster configuration.

---

## 10. kube-proxy and Service Routing

In clusters using kube-proxy, kube-proxy watches Services and EndpointSlices and programs the node's networking rules.

It can use different modes:

- iptables
- IPVS
- nftables in supported versions and configurations

The exact supported modes depend on the Kubernetes version and configuration.

### Basic traffic flow

```text
Client Pod
    |
    v
Service ClusterIP:80
    |
    v
Node networking rules
    |
    v
Selected backend Pod IP:80
```

### Check kube-proxy

```bash
kubectl get pods -n kube-system -o wide | grep kube-proxy
```

Check DaemonSet:

```bash
kubectl get daemonset kube-proxy -n kube-system
```

Inspect logs:

```bash
kubectl logs -n kube-system <kube-proxy-pod>
```

### Inspect kube-proxy configuration

```bash
kubectl get configmap kube-proxy -n kube-system -o yaml
```

Depending on the mode and host configuration, inspect rules with:

```bash
sudo iptables-save
```

Or:

```bash
sudo ipvsadm -Ln
```

For nftables-based configurations:

```bash
sudo nft list ruleset
```

### Important

Do not assume that every Kubernetes cluster has kube-proxy. Some CNI implementations provide Service routing themselves.

---

## 11. Network Policies

NetworkPolicy controls network traffic to and from Pods.

A NetworkPolicy is enforced only if the cluster's networking implementation supports NetworkPolicy.

Creating a NetworkPolicy in a cluster without an enforcing implementation does not automatically provide traffic isolation.

### 11.1 Default deny ingress

This policy selects all Pods in the namespace and denies ingress traffic unless another applicable policy allows it.

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-ingress
spec:
  podSelector: {}
  policyTypes:
    - Ingress
```

### 11.2 Allow ingress from a specific Pod

Allow traffic from Pods labeled `role=frontend` to Pods labeled `role=backend`.

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-frontend
spec:
  podSelector:
    matchLabels:
      role: backend
  policyTypes:
    - Ingress
  ingress:
    - from:
        - podSelector:
            matchLabels:
              role: frontend
      ports:
        - protocol: TCP
          port: 8080
```

### 11.3 Allow traffic from a namespace

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-monitoring
spec:
  podSelector:
    matchLabels:
      app: backend
  policyTypes:
    - Ingress
  ingress:
    - from:
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: monitoring
```

### 11.4 Default deny egress

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-egress
spec:
  podSelector: {}
  policyTypes:
    - Egress
```

### 11.5 Allow DNS egress

When egress is restricted, Pods may need an explicit rule to reach cluster DNS.

Example for CoreDNS running in `kube-system` on UDP and TCP port 53:

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-dns
spec:
  podSelector: {}
  policyTypes:
    - Egress
  egress:
    - to:
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: kube-system
          podSelector:
            matchLabels:
              k8s-app: kube-dns
      ports:
        - protocol: UDP
          port: 53
        - protocol: TCP
          port: 53
```

Verify the actual labels and DNS Pods in your cluster before applying this example.

### Important NetworkPolicy rules

- Policies are namespace-scoped.
- `podSelector` identifies the Pods affected by the policy.
- Ingress controls incoming traffic.
- Egress controls outgoing traffic.
- Multiple policies selecting a Pod are additive for allowed traffic.
- A Pod is isolated for a direction when at least one policy selects it for that direction.
- A policy with an empty `podSelector: {}` selects all Pods in its namespace.
- NetworkPolicy does not replace a firewall or automatically configure routing.

---

## 12. Ingress and Gateway API

### 12.1 Ingress

Ingress manages HTTP and HTTPS routing from outside the cluster to Services.

An Ingress resource requires an Ingress controller to implement its rules.

Example:

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: app-ingress
spec:
  ingressClassName: nginx
  rules:
    - host: app.example.com
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: nginx-service
                port:
                  number: 80
```

Check:

```bash
kubectl get ingress
kubectl describe ingress app-ingress
kubectl get ingressclass
```

### 12.2 Ingress path types

| Path type | Meaning |
|---|---|
| Exact | Exact path match |
| Prefix | Path prefix match |
| ImplementationSpecific | Matching behavior defined by the controller |

### 12.3 Gateway API

Gateway API is a newer, more expressive API for managing traffic into Kubernetes.

Important resources include:

- GatewayClass
- Gateway
- HTTPRoute
- GRPCRoute
- TCPRoute
- TLSRoute

Example relationship:

```text
GatewayClass
     |
     v
  Gateway
     |
     v
 HTTPRoute
     |
     v
  Service
     |
     v
 Backend Pods
```

Gateway API requires a compatible controller or implementation.

---

## 13. Troubleshooting Service Connectivity

When a client cannot connect to an application through a Service, troubleshoot layer by layer.

### Step 1: Check the Service

```bash
kubectl get svc
kubectl describe svc <service-name>
```

Verify:

- Service type.
- ClusterIP.
- Port.
- TargetPort.
- Selector.

### Step 2: Check backend Pods

```bash
kubectl get pods -o wide --show-labels
```

Verify:

- Pods are Running.
- Pods are Ready.
- Labels match the Service selector.

### Step 3: Check EndpointSlices

```bash
kubectl get endpointslices
kubectl get endpoints <service-name>
```

If no endpoints exist, investigate the selector, Pod labels, readiness and endpoint configuration.

### Step 4: Test the backend Pod directly

From a test Pod:

```bash
kubectl run test-client \
  --image=busybox:1.36 \
  --restart=Never \
  --command -- sleep 3600
```

Test Pod IP:

```bash
kubectl exec test-client -- wget -qO- http://<pod-ip>:80
```

This helps distinguish backend application issues from Service routing issues.

### Step 5: Test the Service IP

```bash
kubectl exec test-client -- wget -qO- http://<cluster-ip>:80
```

If direct Pod access works but Service access fails, investigate Service configuration and Service routing.

### Step 6: Test DNS

```bash
kubectl exec test-client -- nslookup <service-name>
```

Test fully qualified DNS:

```bash
kubectl exec test-client -- nslookup <service-name>.<namespace>.svc.cluster.local
```

If Service IP access works but DNS lookup fails, investigate CoreDNS and the Pod DNS configuration.

### Step 7: Check NetworkPolicies

```bash
kubectl get networkpolicies -A
kubectl describe networkpolicy <policy-name>
```

Verify ingress and egress rules.

### Step 8: Check CNI and kube-proxy

```bash
kubectl get pods -n kube-system -o wide
kubectl get daemonsets -n kube-system
```

Inspect relevant component logs.

### Troubleshooting decision table

| Symptom | Likely area to investigate |
|---|---|
| Service has no endpoints | Selector, labels, Pod readiness |
| Pod IP works, ClusterIP fails | Service configuration or Service routing |
| ClusterIP works, DNS fails | CoreDNS or Pod DNS configuration |
| Pod-to-Pod communication fails | CNI, routes, NetworkPolicy |
| NodePort is unreachable | Node networking, firewall, Service configuration |
| LoadBalancer external IP is pending | Cloud integration or load-balancer implementation |
| Only some backends work | Pod readiness, application health, endpoint selection |
| Connection refused | Application not listening on target port or wrong targetPort |
| Connection timeout | Network path, policy, firewall, routing, or unavailable endpoint |

---

## 14. Important Commands

### Services

```bash
kubectl get svc
kubectl get svc -A
kubectl describe svc <service-name>
kubectl expose deployment nginx --port=80 --target-port=80
```

### Endpoints and EndpointSlices

```bash
kubectl get endpoints
kubectl get endpoints <service-name>
kubectl get endpointslices
kubectl describe endpointslice <name>
```

### Pods and labels

```bash
kubectl get pods -o wide
kubectl get pods --show-labels
kubectl get pods -l app=nginx
```

### DNS

```bash
kubectl get pods -n kube-system
kubectl get svc -n kube-system
kubectl logs -n kube-system deployment/coredns
```

### NetworkPolicy

```bash
kubectl get networkpolicies
kubectl get networkpolicies -A
kubectl describe networkpolicy <name>
```

### Ingress

```bash
kubectl get ingress
kubectl describe ingress <name>
kubectl get ingressclass
```

### Networking components

```bash
kubectl get pods -n kube-system -o wide
kubectl get daemonsets -n kube-system
```

---

## 15. CKA Revision Questions

### Question 1: ClusterIP

Create a Deployment named `nginx` with three replicas using image `nginx`.

Expose it internally using a Service named `nginx-service` on port 80.

**Expected concept:** ClusterIP Service.

### Question 2: NodePort

Expose the Deployment `nginx` using a NodePort Service with nodePort `30080`.

**Expected concept:** NodePort Service.

### Question 3: Service port mapping

Create a Service that exposes port `8080` and forwards traffic to backend Pod port `80`.

**Expected concept:**

```yaml
ports:
  - port: 8080
    targetPort: 80
```

### Question 4: Service selector

A Service has:

```yaml
selector:
  app: nginx
```

But the Pods have:

```yaml
labels:
  app: web
```

Why does the Service have no endpoints?

**Answer:** The selector does not match the Pod labels.

### Question 5: Headless Service

Create a Service named `database` without a ClusterIP.

**Expected concept:**

```yaml
clusterIP: None
```

### Question 6: DNS

What is the fully qualified DNS name for a Service named `redis` in namespace `cache`?

**Answer:**

```text
redis.cache.svc.cluster.local
```

### Question 7: NetworkPolicy

Create a NetworkPolicy that denies all ingress traffic to Pods in a namespace.

**Expected concept:**

```yaml
podSelector: {}
policyTypes:
  - Ingress
```

### Question 8: Allow frontend to backend

Allow Pods labeled `role=frontend` to access Pods labeled `role=backend` on TCP port 8080.

**Expected concept:** NetworkPolicy with `podSelector`, `podSelector` under `from`, and port 8080.

### Question 9: Service troubleshooting

A Service exists but has no endpoints.

What should you inspect?

**Answer:**
- Service selector.
- Pod labels.
- Pod readiness.
- EndpointSlices.

### Question 10: DNS troubleshooting

A Pod can access a backend using its Pod IP but cannot resolve the Service name.

What should you inspect?

**Answer:**
- CoreDNS Pods and logs.
- DNS Service.
- Pod `/etc/resolv.conf`.
- NetworkPolicies affecting DNS traffic.

### Question 11: Ingress

Create an Ingress that routes:

```text
app.example.com/
```

to Service `nginx-service` on port 80.

**Expected concept:** Ingress with `ingressClassName`, host rule and Service backend.

### Question 12: Identify networking components

Explain the role of:

- CNI.
- kube-proxy.
- CoreDNS.
- NetworkPolicy.

**Answer:**
- CNI configures Pod networking.
- kube-proxy implements Service routing in clusters using kube-proxy.
- CoreDNS provides DNS-based service discovery.
- NetworkPolicy defines permitted Pod traffic when enforced by a supporting network implementation.

---

## 16. Official Documentation

- [Kubernetes Services](https://kubernetes.io/docs/concepts/services-networking/service/)
- [Virtual IPs and Service Proxies](https://kubernetes.io/docs/reference/networking/virtual-ips/)
- [DNS for Services and Pods](https://kubernetes.io/docs/concepts/services-networking/dns-pod-service/)
- [Network Policies](https://kubernetes.io/docs/concepts/services-networking/network-policies/)
- [Ingress](https://kubernetes.io/docs/concepts/services-networking/ingress/)
- [Gateway API](https://gateway-api.sigs.k8s.io/)
- [Cluster Networking](https://kubernetes.io/docs/concepts/cluster-administration/networking/)

---

## Quick Revision

| Concept | Remember |
|---|---|
| Pod IP | Address assigned to a Pod |
| CNI | Configures Pod networking |
| ClusterIP | Internal Service endpoint |
| NodePort | Exposes a Service on a node port |
| LoadBalancer | Requests an external load balancer |
| ExternalName | Maps a Service to an external DNS name |
| Headless Service | `clusterIP: None` |
| Service selector | Matches backend Pod labels |
| EndpointSlice | Represents Service backend endpoints |
| CoreDNS | Resolves Service and Pod DNS names |
| kube-proxy | Implements Service routing when used |
| NetworkPolicy | Controls Pod ingress and egress |
| Ingress | HTTP/HTTPS routing into the cluster |
| Gateway API | More expressive traffic-management API |

**Most important CKA troubleshooting sequence:**

```text
Service
  |
  v
Check selector
  |
  v
Check Pod labels and readiness
  |
  v
Check EndpointSlices
  |
  v
Test Pod IP
  |
  v
Test ClusterIP
  |
  v
Test DNS
  |
  v
Check NetworkPolicy, CNI and routing
```


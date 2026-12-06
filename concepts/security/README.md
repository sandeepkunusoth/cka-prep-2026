# Kubernetes Security

## Table of Contents

1. [Introduction](#1-introduction)
2. [Kubernetes Security Architecture](#2-kubernetes-security-architecture)
3. [Authentication](#3-authentication)
4. [Authorization](#4-authorization)
5. [RBAC](#5-rbac)
6. [Roles and RoleBindings](#6-roles-and-rolebindings)
7. [ClusterRoles and ClusterRoleBindings](#7-clusterroles-and-clusterrolebindings)
8. [ServiceAccounts](#8-serviceaccounts)
9. [RBAC for ServiceAccounts](#9-rbac-for-serviceaccounts)
10. [Security Contexts](#10-security-contexts)
11. [Linux Capabilities](#11-linux-capabilities)
12. [Pod Security Standards](#12-pod-security-standards)
13. [Secrets and Configuration Security](#13-secrets-and-configuration-security)
14. [Admission Controllers](#14-admission-controllers)
15. [Troubleshooting Security Issues](#15-troubleshooting-security-issues)
16. [Important Commands](#16-important-commands)
17. [CKA Revision Questions](#17-cka-revision-questions)
18. [Official Documentation](#18-official-documentation)

---

## 1. Introduction

Kubernetes security controls who can access the cluster, what they can do, and how workloads are allowed to run.

Important security areas include:

- Authentication: Who are you?
- Authorization: What are you allowed to do?
- Admission control: Is this API request allowed to proceed?
- ServiceAccounts: How workloads identify themselves to the API server.
- RBAC: Permissions assigned to users, groups, and ServiceAccounts.
- Security contexts: Runtime security settings for containers and Pods.
- Pod Security Standards: Security requirements for workloads.
- Secrets: Storage and distribution of sensitive configuration.

### Security request flow

```text
             kubectl / Application
                     |
                     v
                API Server
                     |
                     v
              Authentication
                     |
                     v
               Authorization
                     |
                     v
             Admission Control
                     |
                     v
             Persist API Object
                     |
                     v
               Controllers
```

---

## 2. Kubernetes Security Architecture

Kubernetes API requests generally pass through three important security stages.

| Stage | Question | Example |
|---|---|---|
| Authentication | Who are you? | Certificate, token, external identity |
| Authorization | Can you perform this action? | RBAC permission |
| Admission control | Should this request be accepted? | Pod security policy enforcement |

### Example

A user runs:

```bash
kubectl create pod nginx --image=nginx
```

Kubernetes checks:

1. Is the user authenticated?
2. Does the user have permission to create Pods in the namespace?
3. Do admission policies allow the Pod specification?

A request can be authenticated but still rejected by authorization or admission control.

---

## 3. Authentication

Authentication verifies the identity of a user or workload making an API request.

Kubernetes does not provide a built-in user database for ordinary human users. User identities are commonly supplied through external identity systems, client certificates, or authentication mechanisms configured on the API server.

Common authentication mechanisms include:

- Client certificates.
- Bearer tokens.
- ServiceAccount tokens.
- OIDC authentication.
- Authentication webhooks.

### 3.1 Client certificate authentication

A kubeconfig can contain certificate-based credentials.

Example:

```yaml
apiVersion: v1
kind: Config

clusters:
  - cluster:
      certificate-authority: /path/ca.crt
      server: https://control-plane:6443
    name: kubernetes

users:
  - name: developer
    user:
      client-certificate: /path/developer.crt
      client-key: /path/developer.key

contexts:
  - context:
      cluster: kubernetes
      user: developer
      namespace: development
    name: developer-context

current-context: developer-context
```

The API server validates the client certificate using its configured client CA.

### 3.2 Bearer token authentication

A client can authenticate using a bearer token.

```bash
kubectl --token=<token> get pods
```

Tokens may be provided by ServiceAccounts or external authentication systems.

### 3.3 OIDC authentication

OpenID Connect (OIDC) can integrate Kubernetes authentication with an external identity provider.

This is commonly used for human user authentication in enterprise environments.

### 3.4 Authentication vs authorization

Authentication establishes identity.

Authorization determines what that identity can do.

A successful login does not imply permission to list Pods, create Deployments, or modify cluster resources.

---

## 4. Authorization

Authorization determines whether an authenticated identity can perform a requested action.

Kubernetes supports several authorization modes, including:

- Node.
- ABAC.
- RBAC.
- Webhook.

RBAC is the commonly used authorization model.

### Check authorization

```bash
kubectl auth can-i get pods
```

Check whether the current identity can create Deployments:

```bash
kubectl auth can-i create deployments
```

Check permission in a namespace:

```bash
kubectl auth can-i get pods -n development
```

Check permissions for another identity:

```bash
kubectl auth can-i get pods \
  --as=developer \
  -n development
```

This impersonation requires the current identity to have permission to impersonate the specified user.

### List permissions

```bash
kubectl auth can-i --list
```

For a namespace:

```bash
kubectl auth can-i --list -n development
```

---

## 5. RBAC

RBAC stands for Role-Based Access Control.

It controls permissions through roles and bindings.

### Four main RBAC resources

| Resource | Scope | Purpose |
|---|---|---|
| Role | Namespace | Defines permissions within a namespace |
| RoleBinding | Namespace | Grants a Role or ClusterRole to subjects |
| ClusterRole | Cluster or reusable namespace permissions | Defines permissions |
| ClusterRoleBinding | Cluster | Grants a ClusterRole across the cluster |

### RBAC relationship

```text
             Subject
        User / Group / ServiceAccount
                    |
                    v
               RoleBinding
                    |
                    v
                  Role
                    |
                    v
              API Resources
              pods, services
```

A Role defines permissions but does not grant them by itself.

A binding connects the role to one or more subjects.

### RBAC rule structure

A rule contains fields such as:

```yaml
rules:
  - apiGroups: [""]
    resources: ["pods"]
    verbs: ["get", "list", "watch"]
```

| Field | Meaning |
|---|---|
| `apiGroups` | API group containing the resource |
| `resources` | Resource names |
| `verbs` | Allowed actions |
| `resourceNames` | Optional restriction to named resources |
| `nonResourceURLs` | Non-resource URL permissions, for example API paths |

### Common verbs

| Verb | Meaning |
|---|---|
| get | Read one resource |
| list | List resources |
| watch | Watch for changes |
| create | Create resources |
| update | Replace/update resources |
| patch | Partially modify resources |
| delete | Delete resources |
| deletecollection | Delete a collection |

### API groups

Core API resources such as Pods, Services, and ConfigMaps use an empty API group:

```yaml
apiGroups: [""]
```

Deployments belong to:

```yaml
apiGroups: ["apps"]
```

NetworkPolicies belong to:

```yaml
apiGroups: ["networking.k8s.io"]
```

Check API resources and their groups:

```bash
kubectl api-resources
```

---

## 6. Roles and RoleBindings

### 6.1 Create a Role

Create a Role named `pod-reader` in namespace `development`.

It should allow users to get, list, and watch Pods.

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: pod-reader
  namespace: development
rules:
  - apiGroups: [""]
    resources: ["pods"]
    verbs: ["get", "list", "watch"]
```

Apply:

```bash
kubectl apply -f role.yaml
```

### 6.2 Create a RoleBinding

Bind the Role to a user named `developer`.

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: pod-reader-binding
  namespace: development
subjects:
  - kind: User
    name: developer
    apiGroup: rbac.authorization.k8s.io

roleRef:
  kind: Role
  name: pod-reader
  apiGroup: rbac.authorization.k8s.io
```

Apply:

```bash
kubectl apply -f rolebinding.yaml
```

### 6.3 Verify permissions

```bash
kubectl auth can-i get pods \
  --as=developer \
  -n development
```

Expected:

```text
yes
```

Check a denied action:

```bash
kubectl auth can-i delete pods \
  --as=developer \
  -n development
```

Expected:

```text
no
```

### 6.4 Important RoleBinding behavior

A RoleBinding grants permissions within its namespace.

It can reference either:

- A Role in the same namespace.
- A ClusterRole, with the permissions limited to the RoleBinding's namespace for namespaced resources.

---

## 7. ClusterRoles and ClusterRoleBindings

### 7.1 ClusterRole

A ClusterRole defines permissions that can be used at cluster scope or reused through namespace-scoped RoleBindings.

Example:

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: pod-reader-cluster
rules:
  - apiGroups: [""]
    resources: ["pods"]
    verbs: ["get", "list", "watch"]
```

### 7.2 ClusterRoleBinding

Grant the ClusterRole to a user across the cluster.

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: pod-reader-cluster-binding
subjects:
  - kind: User
    name: developer
    apiGroup: rbac.authorization.k8s.io

roleRef:
  kind: ClusterRole
  name: pod-reader-cluster
  apiGroup: rbac.authorization.k8s.io
```

### 7.3 Verify

```bash
kubectl auth can-i get pods --as=developer -A
```

### 7.4 Cluster-scoped resources

Some resources are cluster-scoped rather than namespaced.

Examples:

- Nodes.
- PersistentVolumes.
- Namespaces.
- StorageClasses.
- ClusterRoles.
- ClusterRoleBindings.

A ClusterRole is required to define permissions for cluster-scoped resources.

Example:

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: node-reader
rules:
  - apiGroups: [""]
    resources: ["nodes"]
    verbs: ["get", "list", "watch"]
```

### Role vs ClusterRole

| Role | ClusterRole |
|---|---|
| Namespace-scoped object | Cluster-scoped object |
| Defines namespaced permissions | Can define namespaced and cluster-scoped permissions |
| Commonly used with RoleBinding | Can be used with RoleBinding or ClusterRoleBinding |

### RoleBinding vs ClusterRoleBinding

| RoleBinding | ClusterRoleBinding |
|---|---|
| Grants access in one namespace | Grants access cluster-wide |
| Can reference Role or ClusterRole | References ClusterRole |
| Useful for namespace-specific access | Useful for cluster-wide access |

---

## 8. ServiceAccounts

A ServiceAccount provides an identity for a process running inside a Pod.

Applications can use this identity when communicating with the Kubernetes API server.

Every namespace has a default ServiceAccount.

### List ServiceAccounts

```bash
kubectl get serviceaccounts
```

Or:

```bash
kubectl get sa
```

### Create a ServiceAccount

```bash
kubectl create serviceaccount app-sa
```

Specify a namespace:

```bash
kubectl create serviceaccount app-sa -n development
```

### Use a ServiceAccount in a Pod

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: app-pod
spec:
  serviceAccountName: app-sa
  containers:
    - name: app
      image: nginx
```

### Disable automatic token mounting

If the application does not need to access the Kubernetes API, disable automatic ServiceAccount token mounting.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: no-api-access
spec:
  automountServiceAccountToken: false
  containers:
    - name: app
      image: nginx
```

This can also be configured on the ServiceAccount.

### ServiceAccount tokens

Modern Kubernetes uses short-lived, rotating ServiceAccount tokens through the TokenRequest API and projected volumes.

Inspect a Pod:

```bash
kubectl get pod app-pod -o yaml
```

A projected token volume may be mounted at:

```text
/var/run/secrets/kubernetes.io/serviceaccount
```

Do not assume that every ServiceAccount has a permanent token Secret automatically created. That behavior changed in modern Kubernetes versions.

### Request a token

```bash
kubectl create token app-sa
```

Specify namespace:

```bash
kubectl create token app-sa -n development
```

---

## 9. RBAC for ServiceAccounts

A workload should receive only the permissions it needs.

### Step 1: Create a namespace

```bash
kubectl create namespace development
```

### Step 2: Create a ServiceAccount

```bash
kubectl create serviceaccount pod-reader-sa -n development
```

### Step 3: Create a Role

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: pod-reader
  namespace: development
rules:
  - apiGroups: [""]
    resources: ["pods"]
    verbs: ["get", "list", "watch"]
```

### Step 4: Create a RoleBinding

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: pod-reader-binding
  namespace: development
subjects:
  - kind: ServiceAccount
    name: pod-reader-sa
    namespace: development
roleRef:
  kind: Role
  name: pod-reader
  apiGroup: rbac.authorization.k8s.io
```

### Step 5: Verify permissions

```bash
kubectl auth can-i list pods \
  --as=system:serviceaccount:development:pod-reader-sa \
  -n development
```

Expected:

```text
yes
```

Check delete permission:

```bash
kubectl auth can-i delete pods \
  --as=system:serviceaccount:development:pod-reader-sa \
  -n development
```

Expected:

```text
no
```

The `--as` option uses impersonation, so the current user must be allowed to impersonate that ServiceAccount.

---

## 10. Security Contexts

A security context defines privilege and access-control settings for a Pod or container.

You can configure it at two levels:

- Pod-level `spec.securityContext`.
- Container-level `securityContext`.

### 10.1 Run as non-root

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: non-root-pod
spec:
  securityContext:
    runAsNonRoot: true
    runAsUser: 1000
    runAsGroup: 3000
    fsGroup: 2000

  containers:
    - name: app
      image: busybox:1.36
      command: ["sh", "-c", "sleep 3600"]
```

Important fields:

| Field | Meaning |
|---|---|
| `runAsUser` | UID for the container process |
| `runAsGroup` | Primary GID |
| `runAsNonRoot` | Require a non-root process |
| `fsGroup` | Supplemental group applied for supported volume ownership behavior |
| `supplementalGroups` | Additional groups for container processes |

### 10.2 Read-only root filesystem

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: readonly-pod
spec:
  containers:
    - name: app
      image: nginx
      securityContext:
        readOnlyRootFilesystem: true
```

The container cannot write to its root filesystem.

Applications that need writable directories may require explicitly mounted writable volumes.

### 10.3 Privileged container

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: privileged-pod
spec:
  containers:
    - name: app
      image: busybox:1.36
      command: ["sh", "-c", "sleep 3600"]
      securityContext:
        privileged: true
```

Privileged containers have significantly elevated access to the host and should be avoided unless strictly necessary.

### 10.4 Allow privilege escalation

```yaml
securityContext:
  allowPrivilegeEscalation: false
```

This prevents a process from gaining more privileges than its parent through mechanisms such as setuid binaries.

### 10.5 Drop capabilities

```yaml
securityContext:
  capabilities:
    drop:
      - ALL
```

This removes Linux capabilities from the container process, subject to the runtime and security configuration.

### 10.6 Complete security context example

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: secure-pod
spec:
  securityContext:
    runAsNonRoot: true
    runAsUser: 1000
    runAsGroup: 3000
    fsGroup: 2000
    seccompProfile:
      type: RuntimeDefault

  containers:
    - name: app
      image: busybox:1.36
      command: ["sh", "-c", "sleep 3600"]
      securityContext:
        allowPrivilegeEscalation: false
        readOnlyRootFilesystem: true
        capabilities:
          drop:
            - ALL
```

---

## 11. Linux Capabilities

Linux capabilities divide root privileges into smaller units.

Instead of granting a container unrestricted root privileges, you can grant only the capabilities it requires.

Examples:

| Capability | Purpose |
|---|---|
| NET_ADMIN | Network administration operations |
| NET_RAW | Raw and packet socket access |
| SYS_ADMIN | Broad system administration privileges |
| CHOWN | Change file ownership |
| DAC_OVERRIDE | Bypass certain file permission checks |

### Add a capability

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: capability-pod
spec:
  containers:
    - name: app
      image: busybox:1.36
      command: ["sh", "-c", "sleep 3600"]
      securityContext:
        capabilities:
          add:
            - NET_ADMIN
```

### Drop all capabilities

```yaml
securityContext:
  capabilities:
    drop:
      - ALL
```

### Important distinction

- `privileged: true` grants extensive privileges.
- `capabilities.add` grants selected capabilities.
- `capabilities.drop` removes selected capabilities.
- `allowPrivilegeEscalation: false` restricts privilege escalation.

Prefer least privilege.

---

## 12. Pod Security Standards

Pod Security Standards define security requirements for Pods.

There are three policy levels:

| Level | Purpose |
|---|---|
| Privileged | Unrestricted policy |
| Baseline | Prevents known privilege escalations |
| Restricted | Strong security restrictions and least privilege |

Pod Security Admission can enforce these standards at the namespace level.

### 12.1 Enforce restricted policy

Label a namespace:

```bash
kubectl label namespace development \
  pod-security.kubernetes.io/enforce=restricted
```

New Pods that violate the Restricted standard are rejected.

### 12.2 Audit and warn modes

```bash
kubectl label namespace development \
  pod-security.kubernetes.io/audit=restricted \
  pod-security.kubernetes.io/warn=restricted
```

Modes:

| Mode | Behavior |
|---|---|
| enforce | Reject violating Pod requests |
| audit | Record policy violations in audit annotations |
| warn | Return warnings to the API client |

### 12.3 Version pinning

You can pin a policy version:

```bash
kubectl label namespace development \
  pod-security.kubernetes.io/enforce-version=v1.XX
```

Replace `v1.XX` with a supported Kubernetes minor version.

This avoids policy behavior changing unexpectedly when the cluster is upgraded.

### 12.4 Verify namespace labels

```bash
kubectl get namespace development --show-labels
```

### Important

Pod Security Standards replace the deprecated PodSecurityPolicy API, which was removed in Kubernetes 1.25.

---

## 13. Secrets and Configuration Security

Kubernetes Secrets store sensitive information such as credentials and tokens.

### Create a Secret

```bash
kubectl create secret generic db-secret \
  --from-literal=username=admin \
  --from-literal=password='example-password'
```

Inspect:

```bash
kubectl get secrets
kubectl describe secret db-secret
```

View YAML:

```bash
kubectl get secret db-secret -o yaml
```

Secret data is base64-encoded in the API representation. Base64 is encoding, not encryption.

### Mount Secret into a Pod

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: secret-pod
spec:
  containers:
    - name: app
      image: nginx
      volumeMounts:
        - name: secret-volume
          mountPath: /etc/secrets
          readOnly: true

  volumes:
    - name: secret-volume
      secret:
        secretName: db-secret
```

### Use Secret as environment variables

```yaml
env:
  - name: DB_PASSWORD
    valueFrom:
      secretKeyRef:
        name: db-secret
        key: password
```

### Security considerations

- Restrict Secret access using RBAC.
- Enable encryption at rest for Kubernetes Secrets.
- Avoid putting credentials directly in manifests or source control.
- Avoid printing Secret values in logs.
- Use external secret-management systems when appropriate.

---

## 14. Admission Controllers

Admission controllers intercept API requests after authentication and authorization, before persistence.

They can validate, mutate, or reject API objects.

### Two major types

| Type | Purpose |
|---|---|
| Mutating admission | Modifies an API object |
| Validating admission | Accepts or rejects an API object |

Examples of admission functionality include:

- Pod Security Admission.
- ResourceQuota.
- LimitRanger.
- ServiceAccount.
- DefaultStorageClass.

### Inspect API server configuration

In kubeadm clusters, the API server runs as a static Pod.

```bash
sudo cat /etc/kubernetes/manifests/kube-apiserver.yaml
```

Look for:

```text
--enable-admission-plugins
--disable-admission-plugins
```

The actual enabled plugins depend on the Kubernetes distribution and configuration.

### Important

Authentication, authorization, and admission control are separate stages.

A user may have RBAC permission to create a Pod, but admission control can still reject the Pod.

---

## 15. Troubleshooting Security Issues

### Scenario 1: Forbidden error

Example:

```text
Error from server (Forbidden):
pods is forbidden: User "developer" cannot list resource "pods"
in API group "" in the namespace "development"
```

Check:

```bash
kubectl auth can-i list pods \
  --as=developer \
  -n development
```

Inspect Roles:

```bash
kubectl get roles -n development
kubectl describe role pod-reader -n development
```

Inspect bindings:

```bash
kubectl get rolebindings -n development
kubectl describe rolebinding pod-reader-binding -n development
```

Check:

- Correct subject name.
- Correct subject kind.
- Correct namespace.
- Correct roleRef.
- Correct API group.
- Correct resource name.
- Required verb.

### Scenario 2: ServiceAccount cannot list Pods

Check:

```bash
kubectl get sa -n development
kubectl get roles -n development
kubectl get rolebindings -n development
```

Test:

```bash
kubectl auth can-i list pods \
  --as=system:serviceaccount:development:pod-reader-sa \
  -n development
```

Ensure the RoleBinding subject references the correct ServiceAccount and namespace.

### Scenario 3: Pod rejected by Pod Security Admission

Example:

```text
violates PodSecurity "restricted"
```

Inspect namespace labels:

```bash
kubectl get namespace development --show-labels
```

Check the Pod security context.

Common Restricted-level requirements include:

- Running as non-root.
- Disallowing privilege escalation.
- Dropping capabilities.
- Using an approved seccomp profile.
- Restricting host namespaces and privileged settings.

### Scenario 4: Container cannot write to filesystem

Possible error:

```text
Read-only file system
```

Inspect:

```bash
kubectl get pod <pod-name> -o yaml
kubectl describe pod <pod-name>
```

Check:

- `readOnlyRootFilesystem`.
- Volume mounts.
- Filesystem ownership.
- `runAsUser`.
- `runAsGroup`.
- `fsGroup`.

### Scenario 5: Permission denied on mounted volume

Check:

```bash
kubectl exec <pod-name> -- id
kubectl exec <pod-name> -- ls -ld <mount-path>
```

Investigate:

- File ownership.
- UID/GID.
- `fsGroup`.
- Storage driver behavior.
- Read-only mount settings.

### Scenario 6: API access from a Pod fails

Check:

```bash
kubectl get pod <pod-name> -o yaml
kubectl get serviceaccount <service-account> -n <namespace>
```

Inspect:

- `serviceAccountName`.
- `automountServiceAccountToken`.
- Projected token mount.
- RBAC permissions.
- API server connectivity.
- NetworkPolicies.

---

## 16. Important Commands

### RBAC

```bash
kubectl get roles -A
kubectl get rolebindings -A
kubectl get clusterroles
kubectl get clusterrolebindings

kubectl describe role <role-name> -n <namespace>
kubectl describe rolebinding <binding-name> -n <namespace>
```

### Authorization checks

```bash
kubectl auth can-i get pods
kubectl auth can-i create deployments -n development
kubectl auth can-i --list -n development

kubectl auth can-i list pods \
  --as=developer \
  -n development
```

### ServiceAccounts

```bash
kubectl get sa -A
kubectl describe sa <service-account> -n <namespace>
kubectl create sa <service-account>
kubectl create token <service-account>
```

### Security contexts

```bash
kubectl get pod <pod-name> -o yaml
kubectl describe pod <pod-name>
kubectl exec <pod-name> -- id
```

### Pod Security Admission

```bash
kubectl get namespaces --show-labels
kubectl label namespace development pod-security.kubernetes.io/enforce=restricted
```

### Secrets

```bash
kubectl get secrets
kubectl describe secret <secret-name>
kubectl get secret <secret-name> -o yaml
```

---

## 17. CKA Revision Questions

### Question 1: Create a Role

Create a Role named `pod-reader` in namespace `development`.

Allow:

- get
- list
- watch

Resources:

- pods

**Expected concept:** Role with core API group.

### Question 2: Create a RoleBinding

Bind `pod-reader` to user `developer` in namespace `development`.

**Expected concept:** RoleBinding with a User subject.

### Question 3: Create a ClusterRole

Create a ClusterRole named `node-reader` allowing get, list, and watch on Nodes.

**Expected concept:**

```yaml
apiGroups: [""]
resources: ["nodes"]
verbs: ["get", "list", "watch"]
```

### Question 4: Create a ServiceAccount

Create a ServiceAccount named `app-sa` in namespace `development`.

**Command:**

```bash
kubectl create serviceaccount app-sa -n development
```

### Question 5: Bind a ServiceAccount

Bind the Role `pod-reader` to ServiceAccount `app-sa` in namespace `development`.

**Expected concept:** RoleBinding with a ServiceAccount subject.

### Question 6: Verify permissions

Check whether `app-sa` can list Pods in namespace `development`.

**Command:**

```bash
kubectl auth can-i list pods \
  --as=system:serviceaccount:development:app-sa \
  -n development
```

### Question 7: Run a Pod as non-root

Create a Pod that runs as UID 1000 and does not run as root.

**Expected concept:**

```yaml
securityContext:
  runAsNonRoot: true
  runAsUser: 1000
```

### Question 8: Read-only filesystem

Create a Pod whose container has a read-only root filesystem.

**Expected concept:**

```yaml
securityContext:
  readOnlyRootFilesystem: true
```

### Question 9: Drop capabilities

Create a Pod that drops all Linux capabilities.

**Expected concept:**

```yaml
securityContext:
  capabilities:
    drop:
      - ALL
```

### Question 10: Disable ServiceAccount token mounting

Create a Pod that does not automatically mount its ServiceAccount token.

**Expected concept:**

```yaml
automountServiceAccountToken: false
```

### Question 11: Enforce Restricted Pod Security

Apply Restricted Pod Security enforcement to namespace `development`.

**Command:**

```bash
kubectl label namespace development \
  pod-security.kubernetes.io/enforce=restricted
```

### Question 12: Troubleshoot Forbidden

A user receives:

```text
Error from server (Forbidden)
```

What should you inspect?

**Answer:**

- User identity.
- Role or ClusterRole.
- RoleBinding or ClusterRoleBinding.
- Namespace.
- API group.
- Resource.
- Verb.

### Question 13: Authentication vs Authorization

Explain the difference.

**Answer:**

- Authentication verifies identity.
- Authorization checks whether that identity has permission to perform an action.

### Question 14: Role vs ClusterRole

Explain the difference.

**Answer:**

- Role is namespace-scoped.
- ClusterRole is cluster-scoped and can define permissions for cluster-scoped resources or reusable namespaced permissions.

---

## 18. Official Documentation

- [Authentication](https://kubernetes.io/docs/reference/access-authn-authz/authentication/)
- [Authorization](https://kubernetes.io/docs/reference/access-authn-authz/authorization/)
- [RBAC](https://kubernetes.io/docs/reference/access-authn-authz/rbac/)
- [ServiceAccounts](https://kubernetes.io/docs/concepts/security/service-accounts/)
- [Configure a Security Context](https://kubernetes.io/docs/tasks/configure-pod-container/security-context/)
- [Linux Kernel Security Constraints](https://kubernetes.io/docs/concepts/security/linux-kernel-security-constraints/)
- [Pod Security Standards](https://kubernetes.io/docs/concepts/security/pod-security-standards/)
- [Pod Security Admission](https://kubernetes.io/docs/concepts/security/pod-security-admission/)
- [Secrets](https://kubernetes.io/docs/concepts/configuration/secret/)

---

## Quick Revision

| Concept | Remember |
|---|---|
| Authentication | Verifies identity |
| Authorization | Checks permissions |
| Admission control | Validates or mutates API requests |
| RBAC | Role-based permissions |
| Role | Namespace-scoped permissions |
| RoleBinding | Grants permissions in a namespace |
| ClusterRole | Cluster-scoped role definition |
| ClusterRoleBinding | Grants ClusterRole cluster-wide |
| ServiceAccount | Identity for workloads |
| runAsUser | Container process UID |
| runAsNonRoot | Prevents running as root |
| readOnlyRootFilesystem | Makes root filesystem read-only |
| capabilities | Fine-grained Linux privileges |
| Pod Security Standards | Privileged, Baseline, Restricted |
| Pod Security Admission | Enforces Pod Security Standards |
| Secret | Stores sensitive configuration |
| kubectl auth can-i | Checks authorization |

**Most important CKA troubleshooting habit:** For a `Forbidden` error, start with `kubectl auth can-i`, then inspect the Role/ClusterRole and its binding. For a Pod rejected by security policy, inspect the namespace Pod Security labels and the Pod's security context.


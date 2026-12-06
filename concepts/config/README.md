# Kubernetes Configuration Management

## Table of Contents

1. [Introduction](#1-introduction)
2. [ConfigMaps](#2-configmaps)
3. [Using ConfigMaps as Environment Variables](#3-using-configmaps-as-environment-variables)
4. [Mounting ConfigMaps as Volumes](#4-mounting-configmaps-as-volumes)
5. [Secrets](#5-secrets)
6. [Using Secrets in Pods](#6-using-secrets-in-pods)
7. [Environment Variables vs Volume Mounts](#7-environment-variables-vs-volume-mounts)
8. [Projected Volumes](#8-projected-volumes)
9. [Updating Configuration](#9-updating-configuration)
10. [Container Environment Variables](#10-container-environment-variables)
11. [Downward API](#11-downward-api)
12. [Immutable ConfigMaps and Secrets](#12-immutable-configmaps-and-secrets)
13. [Troubleshooting Configuration](#13-troubleshooting-configuration)
14. [Important Commands](#14-important-commands)
15. [CKA Revision Questions](#15-cka-revision-questions)
16. [Official Documentation](#16-official-documentation)

---

## 1. Introduction

Applications need configuration such as:

- Database connection details.
- Application environment.
- Service URLs.
- Feature flags.
- Credentials.
- TLS certificates.
- Runtime parameters.

Kubernetes provides separate resources for application configuration and sensitive data.

| Resource | Purpose |
|---|---|
| ConfigMap | Stores non-confidential configuration |
| Secret | Stores sensitive configuration |
| Environment variables | Pass configuration to containers |
| Volume mounts | Expose configuration as files |
| Projected volume | Combines multiple volume sources |
| Downward API | Exposes Pod and container metadata |

### Configuration architecture

```text
              Kubernetes API
                    |
          +---------+---------+
          |                   |
          v                   v
      ConfigMap             Secret
          |                   |
          +---------+---------+
                    |
                    v
                Application Pod
                    |
             +------+------+
             |             |
             v             v
       Environment      Volume Mount
        Variables          Files
             |             |
             +------+------+
                    |
                    v
              Application
```

### Important distinction

- ConfigMaps are intended for non-sensitive configuration.
- Secrets are intended for sensitive data.
- Base64 encoding in a Secret manifest is not encryption.

---

## 2. ConfigMaps

A ConfigMap stores non-confidential configuration as key-value pairs.

### 2.1 Create a ConfigMap using kubectl

```bash
kubectl create configmap app-config \
  --from-literal=APP_ENV=production \
  --from-literal=APP_PORT=8080
```

Check:

```bash
kubectl get configmaps
kubectl describe configmap app-config
```

Display YAML:

```bash
kubectl get configmap app-config -o yaml
```

### 2.2 Create ConfigMap from a file

Create a configuration file:

```bash
cat <<EOF > application.properties
environment=production
port=8080
database=postgres
EOF
```

Create ConfigMap:

```bash
kubectl create configmap app-config \
  --from-file=application.properties
```

Inspect:

```bash
kubectl describe configmap app-config
```

### 2.3 Create ConfigMap from a directory

```bash
mkdir config
echo "production" > config/environment
echo "8080" > config/port

kubectl create configmap app-config \
  --from-file=config/
```

Each eligible file becomes a ConfigMap key.

### 2.4 Create ConfigMap using YAML

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: app-config
data:
  APP_ENV: production
  APP_PORT: "8080"
  DATABASE: postgres
```

Apply:

```bash
kubectl apply -f configmap.yaml
```

### 2.5 ConfigMap with multiline configuration

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: nginx-config
data:
  nginx.conf: |
    server {
      listen 8080;
      location / {
        root /usr/share/nginx/html;
      }
    }
```

The `|` YAML syntax preserves the multiline content as a string.

---

## 3. Using ConfigMaps as Environment Variables

ConfigMap values can be exposed as container environment variables.

### 3.1 envFrom

Expose all keys from a ConfigMap:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: config-env-pod
spec:
  containers:
    - name: app
      image: busybox:1.36
      command: ["sh", "-c", "env; sleep 3600"]
      envFrom:
        - configMapRef:
            name: app-config
```

All eligible ConfigMap keys become environment variables.

### 3.2 Individual environment variables

Use `configMapKeyRef` to select one key.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: config-key-pod
spec:
  containers:
    - name: app
      image: busybox:1.36
      command: ["sh", "-c", "echo $APP_ENV; sleep 3600"]
      env:
        - name: APP_ENV
          valueFrom:
            configMapKeyRef:
              name: app-config
              key: APP_ENV
```

### 3.3 Optional ConfigMap reference

If a ConfigMap or key is optional:

```yaml
env:
  - name: APP_ENV
    valueFrom:
      configMapKeyRef:
        name: app-config
        key: APP_ENV
        optional: true
```

Without `optional: true`, a missing required ConfigMap or key can prevent the container from starting.

### Verify environment variables

```bash
kubectl exec config-env-pod -- env
```

Or:

```bash
kubectl exec config-env-pod -- printenv APP_ENV
```

---

## 4. Mounting ConfigMaps as Volumes

A ConfigMap can be mounted into a container as files.

### Example ConfigMap

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: app-config
data:
  application.properties: |
    environment=production
    port=8080

  log-level: INFO
```

### Pod manifest

```yaml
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
        - name: config-volume
          mountPath: /etc/app

  volumes:
    - name: config-volume
      configMap:
        name: app-config
```

Files appear inside the container:

```text
/etc/app/application.properties
/etc/app/log-level
```

Check:

```bash
kubectl exec config-volume-pod -- ls -l /etc/app
kubectl exec config-volume-pod -- cat /etc/app/application.properties
```

### Mount only selected keys

Use `items` to select specific ConfigMap keys and filenames.

```yaml
volumes:
  - name: config-volume
    configMap:
      name: app-config
      items:
        - key: application.properties
          path: app.properties
```

The resulting file is:

```text
/etc/app/app.properties
```

### Set file permissions

```yaml
volumes:
  - name: config-volume
    configMap:
      name: app-config
      defaultMode: 0444
```

`defaultMode` specifies the default file permission bits for the projected files.

---

## 5. Secrets

A Secret stores sensitive configuration such as:

- Passwords.
- API tokens.
- Database credentials.
- TLS certificates.
- SSH keys.

Secrets are namespaced resources.

### 5.1 Create a generic Secret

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

### 5.2 Create Secret from a file

```bash
echo -n 'admin' > username.txt
echo -n 'example-password' > password.txt

kubectl create secret generic db-secret \
  --from-file=username=username.txt \
  --from-file=password=password.txt
```

### 5.3 Create Secret using YAML

The `data` field expects base64-encoded values.

Encode:

```bash
echo -n 'admin' | base64
echo -n 'example-password' | base64
```

Example:

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: db-secret
type: Opaque
data:
  username: YWRtaW4=
  password: ZXhhbXBsZS1wYXNzd29yZA==
```

Apply:

```bash
kubectl apply -f secret.yaml
```

### 5.4 Use stringData

Instead of manually encoding values, use `stringData`.

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: db-secret
type: Opaque
stringData:
  username: admin
  password: example-password
```

The API server converts `stringData` into the Secret's stored data representation.

`stringData` is a write-only convenience field and is not returned when reading the Secret.

### 5.5 Decode Secret values

```bash
kubectl get secret db-secret \
  -o jsonpath='{.data.username}' | base64 -d
```

Decode password:

```bash
kubectl get secret db-secret \
  -o jsonpath='{.data.password}' | base64 -d
```

**Security warning:** Base64 is encoding, not encryption. Protect access to Secret resources with RBAC and configure encryption at rest for sensitive cluster data.

### 5.6 Secret types

| Type | Purpose |
|---|---|
| Opaque | Arbitrary user-defined data |
| kubernetes.io/tls | TLS certificate and private key |
| kubernetes.io/dockerconfigjson | Docker registry authentication |
| kubernetes.io/basic-auth | Basic authentication credentials |
| kubernetes.io/ssh-auth | SSH authentication data |

### Create TLS Secret

```bash
kubectl create secret tls my-tls-secret \
  --cert=tls.crt \
  --key=tls.key
```

Inspect:

```bash
kubectl describe secret my-tls-secret
```

### Create Docker registry Secret

```bash
kubectl create secret docker-registry regcred \
  --docker-server=https://index.docker.io/v1/ \
  --docker-username=<username> \
  --docker-password=<password> \
  --docker-email=<email>
```

Use it in a Pod:

```yaml
spec:
  imagePullSecrets:
    - name: regcred
  containers:
    - name: app
      image: private-image:latest
```

---

## 6. Using Secrets in Pods

Secrets can be exposed as environment variables or mounted as files.

### 6.1 Secret as environment variable

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: secret-env-pod
spec:
  containers:
    - name: app
      image: busybox:1.36
      command: ["sh", "-c", "echo $DB_PASSWORD; sleep 3600"]
      env:
        - name: DB_PASSWORD
          valueFrom:
            secretKeyRef:
              name: db-secret
              key: password
```

Verify:

```bash
kubectl exec secret-env-pod -- printenv DB_PASSWORD
```

Avoid printing real credentials in production logs or terminals.

### 6.2 Secret using envFrom

```yaml
envFrom:
  - secretRef:
      name: db-secret
```

All eligible keys from the Secret become environment variables.

### 6.3 Secret as volume

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: secret-volume-pod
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

Files appear at:

```text
/etc/secrets/username
/etc/secrets/password
```

Check:

```bash
kubectl exec secret-volume-pod -- ls /etc/secrets
```

### 6.4 Optional Secret

```yaml
env:
  - name: DB_PASSWORD
    valueFrom:
      secretKeyRef:
        name: db-secret
        key: password
        optional: true
```

---

## 7. Environment Variables vs Volume Mounts

| Feature | Environment variable | Volume mount |
|---|---|---|
| ConfigMap support | Yes | Yes |
| Secret support | Yes | Yes |
| Application reads | Process environment | Filesystem |
| Updates after source change | Not automatically reflected | Eventually reflected for normal projected volume mounts |
| Application restart needed | Usually needed to consume changed values | Depends on application behavior |
| Good for | Simple configuration values | Configuration files and certificates |

### Important update behavior

- Environment variables populated from ConfigMaps or Secrets do not update automatically in a running container.
- Normal ConfigMap and Secret volume mounts are updated eventually when the source changes.
- Applications may need to reload the file themselves.
- A volume mounted using `subPath` does not receive automatic updates.

---

## 8. Projected Volumes

A projected volume combines multiple volume sources into a single directory.

Supported sources include:

- Secret.
- ConfigMap.
- Downward API.
- ServiceAccount token.

### Example

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: projected-pod
spec:
  containers:
    - name: app
      image: busybox:1.36
      command: ["sh", "-c", "sleep 3600"]
      volumeMounts:
        - name: projected-data
          mountPath: /projected

  volumes:
    - name: projected-data
      projected:
        sources:
          - configMap:
              name: app-config

          - secret:
              name: db-secret
```

The container sees files from both sources under:

```text
/projected
```

### Projected ServiceAccount token

A projected token can be configured with an audience and expiration.

```yaml
volumes:
  - name: token-volume
    projected:
      sources:
        - serviceAccountToken:
            path: token
            expirationSeconds: 3600
            audience: api
```

This is useful when an application needs a token for a specific audience.

---

## 9. Updating Configuration

ConfigMaps and Secrets can be updated after creation.

### 9.1 Update ConfigMap imperatively

```bash
kubectl create configmap app-config \
  --from-literal=APP_ENV=staging \
  --dry-run=client -o yaml | kubectl apply -f -
```

### 9.2 Edit ConfigMap

```bash
kubectl edit configmap app-config
```

### 9.3 Apply updated YAML

```bash
kubectl apply -f configmap.yaml
```

### 9.4 Check updated values

```bash
kubectl get configmap app-config -o yaml
```

### 9.5 Restart a Deployment

If the application reads configuration only during startup, restart the workload:

```bash
kubectl rollout restart deployment nginx
```

Check rollout:

```bash
kubectl rollout status deployment nginx
```

### Important

Updating a ConfigMap does not automatically restart a Deployment.

For reliable rollout behavior, applications and deployment pipelines often use a checksum annotation or another explicit rollout mechanism when configuration changes.

---

## 10. Container Environment Variables

Kubernetes supports several ways to define container environment variables.

### 10.1 Direct value

```yaml
env:
  - name: APP_ENV
    value: production
```

### 10.2 ConfigMap reference

```yaml
env:
  - name: APP_ENV
    valueFrom:
      configMapKeyRef:
        name: app-config
        key: APP_ENV
```

### 10.3 Secret reference

```yaml
env:
  - name: DB_PASSWORD
    valueFrom:
      secretKeyRef:
        name: db-secret
        key: password
```

### 10.4 Import all ConfigMap values

```yaml
envFrom:
  - configMapRef:
      name: app-config
```

### 10.5 Import all Secret values

```yaml
envFrom:
  - secretRef:
      name: db-secret
```

### Compare env and envFrom

| env | envFrom |
|---|---|
| Defines individual variables | Imports multiple keys |
| Can set direct values | References an entire ConfigMap or Secret |
| Supports key-level references | Supports prefix configuration |

Example with prefix:

```yaml
envFrom:
  - configMapRef:
      name: app-config
    prefix: APP_
```

---

## 11. Downward API

The Downward API exposes information about the Pod and container to the application.

It can provide:

- Pod name.
- Namespace.
- Pod IP.
- Node name.
- Pod labels.
- Pod annotations.
- Resource requests and limits.

### 11.1 Downward API using environment variables

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: downward-api-pod
  labels:
    app: nginx
spec:
  containers:
    - name: app
      image: busybox:1.36
      command: ["sh", "-c", "env; sleep 3600"]
      env:
        - name: POD_NAME
          valueFrom:
            fieldRef:
              fieldPath: metadata.name

        - name: POD_NAMESPACE
          valueFrom:
            fieldRef:
              fieldPath: metadata.namespace

        - name: POD_IP
          valueFrom:
            fieldRef:
              fieldPath: status.podIP

        - name: NODE_NAME
          valueFrom:
            fieldRef:
              fieldPath: spec.nodeName
```

Verify:

```bash
kubectl exec downward-api-pod -- env
```

### 11.2 Downward API using a volume

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: downward-volume-pod
  labels:
    app: nginx
spec:
  containers:
    - name: app
      image: busybox:1.36
      command: ["sh", "-c", "sleep 3600"]
      volumeMounts:
        - name: pod-info
          mountPath: /etc/pod-info

  volumes:
    - name: pod-info
      downwardAPI:
        items:
          - path: pod-name
            fieldRef:
              fieldPath: metadata.name

          - path: pod-namespace
            fieldRef:
              fieldPath: metadata.namespace

          - path: labels
            fieldRef:
              fieldPath: metadata.labels
```

Check:

```bash
kubectl exec downward-volume-pod -- ls /etc/pod-info
kubectl exec downward-volume-pod -- cat /etc/pod-info/pod-name
```

### Important

The Downward API exposes selected metadata and resource information. It is not a mechanism for exposing arbitrary Kubernetes objects or arbitrary API queries.

---

## 12. Immutable ConfigMaps and Secrets

ConfigMaps and Secrets can be marked immutable.

Once immutable, their data cannot be changed through an update.

### Immutable ConfigMap

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: immutable-config
immutable: true
data:
  APP_ENV: production
```

### Immutable Secret

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: immutable-secret
type: Opaque
immutable: true
stringData:
  password: example-password
```

### Benefits

- Prevent accidental configuration changes.
- Reduce API server watch load for immutable objects.
- Encourage versioned configuration management.

To change immutable data, create a replacement ConfigMap or Secret with a new name and update the workload reference.

---

## 13. Troubleshooting Configuration

### Scenario 1: ConfigMap not found

Example:

```text
Error: configmap "app-config" not found
```

Check:

```bash
kubectl get configmaps -A
kubectl get configmap app-config -n default
```

Verify:

- ConfigMap name.
- Namespace.
- Pod reference.
- Key name.

ConfigMaps and Pods must be in the same namespace when referenced this way.

### Scenario 2: Missing ConfigMap key

Check:

```bash
kubectl describe configmap app-config
```

Verify that the key referenced in `configMapKeyRef` exists.

### Scenario 3: Secret not found

```bash
kubectl get secrets -A
kubectl describe secret db-secret
```

Verify:

- Secret exists.
- Namespace matches.
- Secret name is correct.
- Referenced key exists.

### Scenario 4: Environment variable is not updated

Environment variables populated from ConfigMaps or Secrets are fixed when the container starts.

Restart the workload if the application needs the new value:

```bash
kubectl rollout restart deployment <deployment-name>
```

### Scenario 5: Mounted ConfigMap is not updated

Check:

- Is the ConfigMap volume mounted normally?
- Is the mount using `subPath`?
- Is the application reading the correct file?
- Does the application need to reload configuration?

A `subPath` mount does not receive normal automatic ConfigMap updates.

### Scenario 6: Secret value is incorrect

Inspect Secret keys:

```bash
kubectl get secret db-secret -o yaml
```

Decode a key:

```bash
kubectl get secret db-secret \
  -o jsonpath='{.data.password}' | base64 -d
```

Be careful not to expose real Secret values in terminal recordings, logs, or shared screenshots.

### Scenario 7: Pod cannot pull a private image

Check:

```bash
kubectl describe pod <pod-name>
```

Look for:

```text
ImagePullBackOff
ErrImagePull
```

Inspect the image pull Secret:

```bash
kubectl get secret regcred
```

Verify that the Pod or ServiceAccount references the correct `imagePullSecrets`.

---

## 14. Important Commands

### ConfigMaps

```bash
kubectl get configmaps
kubectl describe configmap app-config
kubectl create configmap app-config --from-literal=key=value
kubectl create configmap app-config --from-file=config.txt
kubectl edit configmap app-config
kubectl delete configmap app-config
```

### Secrets

```bash
kubectl get secrets
kubectl describe secret db-secret
kubectl create secret generic db-secret --from-literal=password=value
kubectl create secret tls tls-secret --cert=tls.crt --key=tls.key
kubectl get secret db-secret -o yaml
```

### Decode Secret

```bash
kubectl get secret db-secret \
  -o jsonpath='{.data.password}' | base64 -d
```

### Inspect Pod configuration

```bash
kubectl get pod <pod-name> -o yaml
kubectl describe pod <pod-name>
kubectl exec <pod-name> -- env
```

### Restart Deployment

```bash
kubectl rollout restart deployment <deployment-name>
kubectl rollout status deployment <deployment-name>
```

### Inspect configuration resources

```bash
kubectl get configmaps,secrets
kubectl get configmaps,secrets -n <namespace>
```

---

## 15. CKA Revision Questions

### Question 1: Create a ConfigMap

Create a ConfigMap named `app-config` with:

- `APP_ENV=production`
- `APP_PORT=8080`

**Command:**

```bash
kubectl create configmap app-config \
  --from-literal=APP_ENV=production \
  --from-literal=APP_PORT=8080
```

### Question 2: Create ConfigMap from a file

Create a ConfigMap named `nginx-config` from `nginx.conf`.

**Command:**

```bash
kubectl create configmap nginx-config --from-file=nginx.conf
```

### Question 3: Use ConfigMap as environment variables

Create a Pod that imports all keys from ConfigMap `app-config`.

**Expected concept:**

```yaml
envFrom:
  - configMapRef:
      name: app-config
```

### Question 4: Use one ConfigMap key

Expose only `APP_ENV` as an environment variable.

**Expected concept:** `configMapKeyRef`.

### Question 5: Mount ConfigMap as a volume

Mount ConfigMap `app-config` at `/etc/app`.

**Expected concept:** ConfigMap volume and `volumeMounts`.

### Question 6: Create a Secret

Create Secret `db-secret` with username and password.

**Command:**

```bash
kubectl create secret generic db-secret \
  --from-literal=username=admin \
  --from-literal=password='example-password'
```

### Question 7: Decode a Secret

Decode the password stored in `db-secret`.

**Command:**

```bash
kubectl get secret db-secret \
  -o jsonpath='{.data.password}' | base64 -d
```

### Question 8: Use Secret as environment variable

Expose the Secret key `password` as `DB_PASSWORD`.

**Expected concept:** `secretKeyRef`.

### Question 9: Mount Secret as a volume

Mount Secret `db-secret` at `/etc/secrets`.

**Expected concept:** Secret volume.

### Question 10: Create TLS Secret

Create a TLS Secret named `web-tls` using `tls.crt` and `tls.key`.

**Command:**

```bash
kubectl create secret tls web-tls \
  --cert=tls.crt \
  --key=tls.key
```

### Question 11: Downward API

Expose the Pod name and namespace as environment variables.

**Expected concept:** `fieldRef` with `metadata.name` and `metadata.namespace`.

### Question 12: Immutable ConfigMap

Create an immutable ConfigMap named `app-config`.

**Expected concept:**

```yaml
immutable: true
```

### Question 13: Troubleshooting

A Pod fails to start because ConfigMap `app-config` cannot be found.

What should you check?

**Answer:**

- ConfigMap exists.
- ConfigMap is in the same namespace.
- Name is correct.
- Referenced keys exist.

### Question 14: Configuration update

A ConfigMap is updated, but the application still uses the old environment variable.

Why?

**Answer:** Environment variables are not dynamically refreshed in an already running container. Restart the workload or use a configuration-reload mechanism.

---

## 16. Official Documentation

- [ConfigMaps](https://kubernetes.io/docs/concepts/configuration/configmap/)
- [Secrets](https://kubernetes.io/docs/concepts/configuration/secret/)
- [Configure a Pod to Use a ConfigMap](https://kubernetes.io/docs/tasks/configure-pod-container/configure-pod-configmap/)
- [Distribute Credentials Securely](https://kubernetes.io/docs/tasks/inject-data-application/distribute-credentials-secure/)
- [Projected Volumes](https://kubernetes.io/docs/concepts/storage/projected-volumes/)
- [Downward API](https://kubernetes.io/docs/concepts/workloads/pods/downward-api/)
- [Environment Variables](https://kubernetes.io/docs/tasks/inject-data-application/define-environment-variable-container/)

---

## Quick Revision

| Concept | Remember |
|---|---|
| ConfigMap | Non-sensitive configuration |
| Secret | Sensitive configuration |
| `env` | Define individual environment variables |
| `envFrom` | Import multiple ConfigMap or Secret keys |
| `configMapKeyRef` | Reference one ConfigMap key |
| `secretKeyRef` | Reference one Secret key |
| ConfigMap volume | Mount configuration as files |
| Secret volume | Mount sensitive data as files |
| Projected volume | Combine multiple volume sources |
| Downward API | Expose Pod metadata and resource information |
| `immutable: true` | Prevent data updates |
| `stringData` | Provide unencoded Secret values in a manifest |
| Base64 | Encoding, not encryption |
| `kubectl rollout restart` | Restart a Deployment to reload startup configuration |

**Most important CKA distinction:**

- Use `envFrom` to import all keys.
- Use `configMapKeyRef` or `secretKeyRef` to import one key.
- Use `volumes` and `volumeMounts` to expose configuration as files.
- Remember that environment variables do not automatically update in running containers.

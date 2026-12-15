# Day 59 – Helm: The Kubernetes Package Manager

Over the last few days I wrote Deployments, Services, ConfigMaps and more as separate YAML files. Today I used **Helm** to install, customize, upgrade, roll back and even build my own package of Kubernetes manifests.

---

## What is Helm?

Helm is the **package manager for Kubernetes**, just like `apt` is for Ubuntu. Instead of writing many YAML files by hand, I install one *chart* and Helm creates the Deployment, Service, ConfigMap and everything else for me.

### The three core concepts

| Concept | Simple meaning |
|---|---|
| **Chart** | A package of Kubernetes manifest templates plus default settings |
| **Release** | One installation of a chart in my cluster (I can install the same chart many times with different names) |
| **Repository** | A place where charts are stored, like an app store (e.g. Bitnami) |

---

## Task 1: Install Helm

```bash
curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
helm version
helm env
```

![Helm install, version and env](images/img1.png)

**Verify: What version of Helm is installed?**
> Helm **v3.22.1** (it was already the latest).

---

## Task 2: Add a repository and search

```bash
helm repo add bitnami https://charts.bitnami.com/bitnami
helm repo update
helm search repo nginx
helm search repo bitnami | wc -l
```

![Add repo, update and search nginx](images/img2.png)

![Count of Bitnami charts](images/img3.png)

**Verify: How many charts does Bitnami have?**
> `wc -l` printed **145**. One of those lines is the table header, so Bitnami has about **144 charts**.

---

## Task 3: Install a chart

```bash
helm install my-nginx bitnami/nginx
kubectl get all
helm list
helm status my-nginx
helm get manifest my-nginx
```

![helm install my-nginx](images/img4.png)

![kubectl get all](images/img5.png)

One command created the Deployment, ReplicaSet, Pod and Service. I did not have to write any YAML.

**Verify: How many Pods are running? What Service type was created?**
- **1 Pod** (`my-nginx-6d6768596d-h79h5`), status `Running`. It showed `0/1` ready only because it was 6 seconds old.
- Service type: **LoadBalancer**. The external IP stayed `<pending>` because my cluster has no cloud load balancer.

---

## Task 4: Customize with values

### Step 1: Look at the defaults

```bash
helm show values bitnami/nginx
```

This lists every setting I can change and its default value.

### Step 2: Override values with `--set`

```bash
helm install nginx-set bitnami/nginx --set replicaCount=3 --set service.type=NodePort
```

![helm install nginx-set](images/img6.png)

### Step 3 and 4: Use a values file

I created `custom-values.yml` and installed another release with it:

```bash
helm install nginx-values bitnami/nginx -f custom-values.yml
```

![helm install nginx-values](images/img7.png)

### Step 5: Check the overrides

```bash
helm get values nginx-set
helm get values nginx-values
kubectl get deploy,svc
```

![helm get values and kubectl get deploy,svc](images/img8.png)

**Verify: Does the values file release have the correct replicas and service type?**
> Yes. `nginx-values` shows **3/3 replicas** and its Service type is **NodePort**. `nginx-set` shows the same result, so both ways of customizing work.

### My `custom-values.yml` explained

```yaml
replicaCount: 3
service:
  type: NodePort
resources:
  requests:
    cpu: 50m
    memory: 64Mi
  limits:
    cpu: 100m
    memory: 128Mi
```

| Setting | What it does |
|---|---|
| `replicaCount: 3` | Run 3 nginx Pods instead of 1 |
| `service.type: NodePort` | Open the Service on a port of each node (instead of a LoadBalancer that needs a cloud) |
| `resources.requests` | The minimum CPU and memory Kubernetes reserves for each Pod (50 millicores, 64 MiB) |
| `resources.limits` | The maximum each Pod may use (100 millicores, 128 MiB), so one Pod cannot use up the whole node |

`--set` is quick for one or two changes. A values file is better for many changes because it can be saved in git and reused.

---

## Task 5: Upgrade and rollback

```bash
helm upgrade my-nginx bitnami/nginx --set replicaCount=5
helm history my-nginx
helm rollback my-nginx 1
helm history my-nginx
```

![helm upgrade my-nginx](images/img9.png)

![helm history, rollback, history again](images/img10.png)

- Before the rollback there were 2 revisions: 1 (install) and 2 (upgrade to 5 replicas).
- After `helm rollback my-nginx 1` Helm created a **new revision 3** described as "Rollback to 1". It did not erase revision 2, so the full history is kept.

**Verify: How many revisions after the rollback?**
> **3 revisions.**

This is the same idea as Deployment rollouts from Day 52, but for the whole application stack.

---

## Task 6: Create my own chart

### Scaffold and explore

```bash
helm create my-app
cd my-app
ls
cat templates/deployment.yaml
```

![helm create and viewing the deployment template](images/img11.png)

### Edit values.yaml

I edited `values.yaml` and set `replicaCount` to 3 and the image to `nginx:1.25`.

### Validate

```bash
helm lint my-app
```

![helm lint](images/img12.png)

Result: `1 chart(s) linted, 0 chart(s) failed`.

### Preview

```bash
helm template my-release ./my-app
```

I ran this to preview the rendered YAML without installing anything.

### Install and upgrade

```bash
helm install my-release ./my-app
kubectl get deploy
helm upgrade my-release ./my-app --set replicaCount=5
kubectl get deploy
```

![Install and upgrade my-release](images/img13.png)

**Verify: After installing, 3 replicas? After upgrading, 5?**
> Yes. After the install `my-release-my-app` showed **3/3**. After the upgrade it showed **5/5**.

## Structure of a Helm chart

```
my-app/
├── Chart.yaml      # chart name, version and description
├── values.yaml     # default settings (replicaCount, image, service...)
├── charts/         # other charts this chart depends on
└── templates/      # manifest templates (deployment.yaml, service.yaml, ...)
    ├── _helpers.tpl  # reusable template snippets (names, labels)
    └── NOTES.txt     # message shown after install
```

## How Go templating works

Files in `templates/` are normal Kubernetes YAML with placeholders written as `{{ ... }}`. When I install, Helm replaces the placeholders with real values and sends the final YAML to Kubernetes.

| Placeholder | Where the value comes from |
|---|---|
| `{{ .Values.replicaCount }}` | `values.yaml`, or my `--set` / `-f` override |
| `{{ .Chart.Name }}` | `Chart.yaml` |
| `{{ .Release.Name }}` | The name I give in `helm install` |
| `{{ include "my-app.fullname" . }}` | A reusable snippet from `_helpers.tpl` |
| `{{- if not .Values.autoscaling.enabled }} ... {{- end }}` | A condition: only add that part if the value says so |

From my own `deployment.yaml`:

```yaml
spec:
  {{- if not .Values.autoscaling.enabled }}
  replicas: {{ .Values.replicaCount }}
  {{- end }}
```

So `replicaCount: 3` in `values.yaml` becomes `replicas: 3`. Running `helm upgrade ... --set replicaCount=5` changes it to `replicas: 5`.

---

## Task 7: Clean up

```bash
helm uninstall my-nginx
helm uninstall my-release
helm uninstall nginx-set
helm uninstall nginx-values
helm list
```

![Uninstall all releases](images/img14.png)

**Verify: Does `helm list` show zero releases?**
Yes. `helm list` shows only the table header, so there are **zero releases**.

Tip: adding `--keep-history` to `helm uninstall` keeps the release history for auditing.

---

## How to use Helm: quick summary

| Action | Command |
|---|---|
| Install | `helm install <release> <chart>` |
| Customize | `--set key=value` or `-f values.yaml` |
| See overrides | `helm get values <release>` (`--all` shows defaults too) |
| Upgrade | `helm upgrade <release> <chart> --set ...` |
| History | `helm history <release>` |
| Rollback | `helm rollback <release> <revision>` |
| Validate a chart | `helm lint <chart>` |
| Preview without installing | `helm template <release> <chart>` |
| Remove | `helm uninstall <release>` |

## Key takeaways

- One Helm command replaces many hand-written YAML files.
- Values let me change a deployment without touching the templates.
- Every upgrade and rollback is saved as a revision, so changes are safe and reversible.
- `helm lint` and `helm template` help catch mistakes before anything reaches the cluster.

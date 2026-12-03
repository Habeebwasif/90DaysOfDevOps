# Day 60 – Capstone: Deploy WordPress + MySQL on Kubernetes

## Architecture

### Task 1: Create the Namespace (Day 52)
1. Create a `capstone` namespace
2. Set it as your default: `kubectl config set-context --current --namespace=capstone`

[Namespace.yml](Wordpress/manifests/01-namespace.yml)

[snapshot](images/img1.png)

---

### Task 2: Deploy MySQL (Days 54-56)
1. Create a Secret with `MYSQL_ROOT_PASSWORD`, `MYSQL_DATABASE`, `MYSQL_USER`, and `MYSQL_PASSWORD` using `stringData`
2. Create a Headless Service (`clusterIP: None`) for MySQL on port 3306
3. Create a StatefulSet for MySQL with:
   - Image: `mysql:8.0`
   - `envFrom` referencing the Secret
   - Resource requests (cpu: 250m, memory: 512Mi) and limits (cpu: 500m, memory: 1Gi)
   - A `volumeClaimTemplates` section requesting 1Gi of storage, mounted at `/var/lib/mysql`
4. Verify MySQL works: `kubectl exec -it mysql-0 -- mysql -u <user> -p<password> -e "SHOW DATABASES;"`

[Secrets.yml](Wordpress/manifests/02-secrets.yml)

[Headless-Service.yml](Wordpress/manifests/03-headless-svc.yml)

[Stateful-set.yml](Wordpress/manifests/04-stateful-set.yml)

**Verify:** Can you see the `wordpress` database?

> Yes, there is a `wordpress` database.

[snapshot](images/img2.png)

[snapshot](images/img3.png)

---

### Task 3: Deploy WordPress (Days 52, 54, 57)
1. Create a ConfigMap with `WORDPRESS_DB_HOST` set to `mysql-0.mysql.capstone.svc.cluster.local:3306` and `WORDPRESS_DB_NAME`
2. Create a Deployment with 2 replicas using `wordpress:latest` that:
   - Uses `envFrom` for the ConfigMap
   - Uses `secretKeyRef` for `WORDPRESS_DB_USER` and `WORDPRESS_DB_PASSWORD` from the MySQL Secret
   - Has resource requests and limits
   - Has a liveness probe and readiness probe on `/wp-login.php` port 80
3. Wait until both pods show `1/1 Running`

[Configmap.yml](Wordpress/manifests/05-configmap.yml)

[Deployment.yml](Wordpress/manifests/06-deployment.yml)

**Verify:** Are both WordPress pods running and ready?

> Both `WordPress` pods are ready and running.

[snapshot](images/img4.png)

---

### Task 4: Expose WordPress (Day 53)
1. Create a NodePort Service on port 30080 targeting the WordPress pods
2. Access WordPress in your browser:
   - Minikube: `minikube service wordpress -n capstone`
   - Kind: `kubectl port-forward svc/wordpress 8080:80 -n capstone`
3. Complete the setup wizard and create a blog post

[NodePort.yml](Wordpress/manifests/07-service.yml)

**Verify:** Can you see the WordPress setup page?

[snapshot](images/img5.png)

---

### Task 5: Test Self-Healing and Persistence
1. Delete a WordPress pod — watch the Deployment recreate it within seconds. Refresh the site.
2. Delete the MySQL pod: `kubectl delete pod mysql-0 -n capstone` — watch the StatefulSet recreate it
3. After MySQL recovers, refresh WordPress — your blog post should still be there

**Verify:** After deleting both pods, is your blog post still there?

> Yes, blog post was still there after deleting both pods.

[snapshot](images/img6.png)

[snapshot](images/img7.png)

---

### Task 6: Set Up HPA (Day 58)
1. Write an HPA manifest targeting the WordPress Deployment with CPU at 50%, min 2, max 10 replicas
2. Apply and check: `kubectl get hpa -n capstone`
3. Run `kubectl get all -n capstone` for the complete picture

[HPA.yml](Wordpress/manifests/08-hpa.yml)

**Verify:** Does the HPA show correct min/max and target?

> Yes.

[snapshot](images/img8.png)

---

### Task 7: (Bonus) Compare with Helm (Day 59)
1. Install WordPress using `helm install wp-helm bitnami/wordpress` in a separate namespace

[snapshot](images/img9.png)

2. Compare: how many resources did each approach create? Which gives more control?

[snapshot](images/img10.png)

> Both approaches created 8 objects in kubectl get all: my manual stack had 3 pods, 2 services, 1 deployment, 1 replicaset and 1 statefulset, and Helm had 2 pods, 3 services, 1 deployment, 1 replicaset and 1 statefulset. Helm added extra resources I did not define, such as a LoadBalancer service and a separate MariaDB service. Writing manifests by hand gives more control because I decided every setting, while Helm gives more speed but requires knowing the chart's values to customize it.

---

### Task 8: Clean Up and Reflect
1. Take a final look: `kubectl get all -n capstone`
2. Count the concepts you used: Namespace, Secret, ConfigMap, PVC, StatefulSet, Headless Service, Deployment, NodePort Service, Resource Limits, Probes, HPA, Helm — twelve concepts in one deployment
3. Delete the namespace: `kubectl delete namespace capstone`
4. Reset default: `kubectl config set-context --current --namespace=default`

[snapshot](images/img11.png)

**Verify:** Did deleting the namespace remove everything?

> Yes, resources no more found.

[snapshot](images/img12.png)


---


## Test results

| Test | Action | Result |
|---|---|---|
| Self-healing (WordPress) | Deleted a WordPress pod | Recreated in __ seconds |
| Self-healing (MySQL) | Deleted `mysql-0` | StatefulSet recreated it in __ seconds, same name and PVC |
| Persistence | Refreshed the site after both deletions | Blog post still present |
| HPA | `kubectl get hpa` | min 2, max 10, target 50% |

## Concepts and days

| Concept | Day |
|---|---|
| Namespace | 52 |
| ConfigMap, Secret | 54 |
| Deployment | 52 |
| NodePort Service | 53 |
| PVC / storage | 55 |
| StatefulSet, Headless Service | 56 |
| Resource limits, probes | 57 |
| HPA | 58 |
| Helm | 59 |

(Check the day numbers against your own course notes.)

## Helm comparison

| | Manifests | Helm (Bitnami) |
|---|---|---|
| Effort | 8 files | 1 command |
| Database | MySQL 8.0 | MariaDB |
| Control | Full | Through values |

Default chart requests did not fit on my 2-CPU node, so I used `resourcesPreset=none`.

## Reflection

- **What clicked:** the DNS pattern `<pod>.<service>.<namespace>.svc.cluster.local`, and why the data survives pod deletion (it lives on the PVC).
- **For production:** Ingress with HTTPS, a secrets manager, shared storage for uploads, pinned image versions, and monitoring.

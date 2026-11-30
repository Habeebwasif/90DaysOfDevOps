# Day 58 – Metrics Server and Horizontal Pod Autoscaler (HPA)

I installed the **Metrics Server** so Kubernetes can see real resource usage, then created a **Horizontal Pod Autoscaler (HPA)** that adds pods under load and removes them when things calm down.

**Setup:** a Kind-style local cluster (`devops-cluster-control-plane`).

---

## Concepts

### Q. What the Metrics Server is and why HPA needs it

The Metrics Server is a small add-on that runs in the `kube-system` namespace. About every 15 seconds it asks each node's kubelet "how much CPU and memory are you using right now?" and makes the answer available through the Kubernetes API (`metrics.k8s.io`).

Two things read from it:
- `kubectl top` (to show usage to me)
- the HPA (to decide whether to scale)

An HPA can only make decisions from numbers. Without the Metrics Server there are no numbers, so `kubectl top` fails with `Metrics API not available` and the HPA's TARGETS stays `<unknown>`.

### Q. How HPA calculates desired replicas

```
desiredReplicas = ceil( currentReplicas × currentUsage / targetUsage )
```

- **currentUsage** = average CPU of all pods, as a % of their CPU *request*
- **targetUsage** = the percentage I set (50%)

Example from my test: 1 pod at 250% CPU with a 50% target gives `ceil(1 × 250 / 50) = 5` pods. If 5 pods are then at 60%, `ceil(5 × 60 / 50) = 6` pods. If usage is below target, the result is smaller and the HPA scales down.

The result is always kept between `minReplicas` and `maxReplicas`, and the `behavior` rules (Task 6) limit how fast it can change.

> This is why **CPU requests are required**: "50%" means 50% *of the request*. No request means nothing to take a percentage of.

### Q. Difference between `autoscaling/v1` and `autoscaling/v2`

| | `autoscaling/v1` | `autoscaling/v2` |
|---|---|---|
| Metrics supported | CPU only | CPU, memory, custom and external metrics |
| Multiple metrics at once | No | Yes (HPA uses whichever asks for the most pods) |
| `behavior` (scale speed tuning) | No | Yes |
| How CPU target is written | `targetCPUUtilizationPercentage: 50` | a `metrics:` list with `type: Resource` |

The imperative command `kubectl autoscale` can only do the simple CPU case. For anything finer, use `autoscaling/v2` YAML.

---

## Task 1: Install the Metrics Server

```bash
kubectl get pods -n kube-system | grep metrics-server
```

The Metrics Server pod was `Running` but `0/1` Ready, and `kubectl top nodes` gave `error: Metrics API not available`. On local clusters the kubelet uses a self-signed certificate that the Metrics Server doesn't trust, so I added the `--kubelet-insecure-tls` flag (**never do this in production**):

```bash
kubectl patch -n kube-system deployment metrics-server --type=json \
  -p '[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'
```

After the new pod started, it showed `1/1 Running` and `kubectl top` worked:

![Metrics server running and kubectl top output](images/img1.png)

**Verify – current CPU and memory usage of the node?**
> Node `devops-cluster-control-plane` was using **108m CPU (5%)** and **1149Mi memory (14%)**.

---

## Task 2: Explore `kubectl top`

```bash
kubectl top nodes
kubectl top pods -A
kubectl top pods -A --sort-by=cpu
```

![kubectl top pods sorted by CPU](images/img2.png)

`kubectl top` shows **actual usage right now**. It is not the same as requests/limits, which are only what I *configured* (seen with `kubectl describe pod`). A pod can request 200m and use 1m.

**Verify – which pod uses the most CPU?**
> **`kube-apiserver-devops-cluster-control-plane`** at 21m CPU (286Mi memory), followed by `etcd`.

---

## Task 3: Deployment with CPU requests

I created `php-apache.yml` using the `registry.k8s.io/hpa-example` image (a CPU-heavy PHP server) with `resources.requests.cpu: 200m`, then exposed it:

```bash
kubectl apply -f php-apache.yml
kubectl expose deployment php-apache --port=80
kubectl get pods
kubectl get svc
kubectl top pods
```

![Deployment, service and top pods](images/img3.png)

The Service gives the pods a stable name (`php-apache`) that the load generator can call. The CPU request of 200m is what the HPA uses as its 100% baseline.

**Verify – current CPU usage of the pod?**
> **1m CPU** and 8Mi memory (basically idle).

---

## Task 4: Create an HPA (imperative)

```bash
kubectl autoscale deployment php-apache --cpu=50% --min=1 --max=10
kubectl get hpa
kubectl describe hpa php-apache
```

(Older guides use `--cpu-percent=50`. It is deprecated in newer kubectl, and `--cpu=50%` replaces it.)

![HPA created, get hpa and describe hpa](images/img4.png)

This means: keep average CPU around 50% of the request (about 100m per pod), with between 1 and 10 pods.

**Verify – what does TARGETS show?**
> **`cpu: 0%/50%`**, which reads as *current usage / target*. The pod uses 0% (1m) and the target is 50%. That also tells me the Metrics Server and the CPU request are working. If it had shown `<unknown>`, one of those would be missing.

---

## Task 5: Generate load and watch autoscaling

```bash
# Terminal 1
kubectl get hpa php-apache --watch

# Terminal 2
kubectl get pods -w

# Terminal 3 – the load generator
kubectl run load-generator --image=busybox:1.36 --restart=Never -- \
  /bin/sh -c "while true; do wget -q -O- http://php-apache; done"
```

The load generator hits the service in an endless loop. What I saw:

1. CPU jumped from 0% to **250%** of target.
2. The HPA added pods: replicas went **1 → 4 → 5 → 9**.
3. CPU per pod dropped but stayed around 85–100%.

![HPA watch and pods during load](images/img5.png)

Then I stopped the load:

```bash
kubectl delete pod load-generator
```

> CPU dropped to 0%, but replicas stayed at **9** for a while. This is the 5-minute scale-down stabilization window, which stops the HPA from shrinking too early if load comes back.

![Load generator deleted, CPU back to 0%](images/img6.png)

(The `Error` status on the load-generator pod is normal. The shell loop was killed mid-run when I deleted it.)

**Verify – how many replicas did HPA scale to?**
> **9 replicas** (the max was 10). Some pods showed `Pending` in the pod watch, so my single-node cluster most likely ran out of free CPU to schedule a 10th pod.

---

## Task 6: Create an HPA from YAML (declarative)

I deleted the imperative HPA and applied `autoscaling/v2` manifest:

```bash
kubectl delete hpa php-apache
kubectl apply -f hpa.yml
kubectl describe hpa php-apache
```

![Declarative HPA with behavior and scale-down events](images/img7.png)

The events at the bottom show the new scale-down rule working: the HPA went **9 → 8 → 7 → 6 → 5 pods, one pod per minute**, with the reason "All metrics below target". The condition `ScaleDownLimit` confirms it *wanted* to drop faster but the policy slowed it down.

**Verify – what does the `behavior` section control?**
- It controls **how fast and how carefully the HPA scales** in each direction:

- **`stabilizationWindowSeconds`**: how long the HPA looks back before acting, to avoid flapping (rapidly scaling up and down).
- **`policies`**: the maximum change allowed per time period (a number of pods or a percentage).

In my config:
- **Scale up** is immediate (0s window) and can double the pods every 15s.
- **Scale down** waits 300s, then removes at most 1 pod per 60s. This is slow and safe.

---

## Task 7: Clean up

```bash
kubectl delete hpa php-apache
kubectl delete svc php-apache
kubectl delete deployment php-apache
kubectl delete pod load-generator --ignore-not-found
kubectl get pods
```

![Cleanup](images/img8.png)

Everything was removed (`No resources found in default namespace`). The Metrics Server was left installed.

---

## Key Takeaways

- Metrics Server → provides live usage → HPA reads it → HPA changes the replica count.
- No CPU `requests` means HPA can't work (TARGETS `<unknown>`).
- Scale-up is fast, scale-down is deliberately slow (5-minute window).
- `autoscaling/v2` gives multiple metrics and `behavior` control. The imperative command and v1 can't.
- `--kubelet-insecure-tls` is fine for a lab and never for production.

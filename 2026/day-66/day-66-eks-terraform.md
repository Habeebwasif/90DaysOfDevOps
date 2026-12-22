# Day 66 -- Provision an EKS Cluster with Terraform Modules

I provisioned an AWS EKS cluster with Terraform registry modules, deployed Nginx on it and destroyed everything afterwards. Region: `us-west-1`.

### File structure

```
terraform-eks/
  providers.tf
  vpc.tf
  eks.tf
  variables.tf
  outputs.tf
  terraform.tfvars
  k8s/nginx-deployment.yml
```

### [Key config files](terraform-eks)

**Changes from the task sheet:** Kubernetes 1.36 instead of 1.31 (no longer supported on EKS), the AL2023 AMI instead of AL2, and `t3.small` nodes because of AWS free tier limits.

### Why does EKS need both public and private subnets? What do the subnet tags do?

> Worker nodes run in private subnets, so the internet cannot reach them directly. Public subnets hold the internet-facing load balancer and the NAT gateway, which gives the nodes outbound access.

> The subnet tags tell Kubernetes where to place load balancers: `role/elb` for internet-facing and `role/internal-elb` for internal ones.

### Init and plan

![snapshot](images/img1.png)

![snapshot](images/img2.png)

![snapshot](images/img3.png)

### Apply

Terraform created **60 resources**.

![snapshot](images/img4.png)

### Connect kubectl

```hcl
aws eks update-kubeconfig --name terraweek-eks --region us-west-1
```

![snapshot](images/img6.png)

### Deploy Nginx

![snapshot](images/img7.png)

![snapshot](images/img8.png)

### Final state: 2 nodes, 3/3 pods

![snapshot](images/img9.png)

### Problems I solved

### 1. Disk full during `terraform init`

**Error:** `no space left on device`. The 19 GB root disk was 100% full.

**Cause:** each earlier day had its own `.terraform` folder of about 675 MB, plus Docker images and build cache.

**Fix:**
```bash
find ~/90DaysOfDevOps -type d -name .terraform -prune -exec rm -rf {} +
docker builder prune -a
docker image prune -a
```
Usage dropped to 54% with 8.5 GB free.

**Lesson:** use a shared Terraform plugin cache (`plugin_cache_dir`) and clean Docker regularly.

### 2. Third Nginx pod stuck in `Pending`

**Error:** `0/2 nodes are available: 2 Too many pods`.

**Cause:** the nodes had reached their pod limit of 4 each. On EKS the limit depends on the instance type, because of how many IP addresses its network interfaces can hold.

**Fix:** I changed `node_instance_type` to `t3.small` (about 11 pods per node) and ran `terraform apply`. The deployment reached 3/3.

**Lesson:** check `kubectl describe pod` first. Pod limits matter when choosing a node size, not only CPU and memory.

### Destroy and verification

1. `kubectl delete -f k8s/nginx-deployment.yml` to remove the load balancer.
2. `terraform destroy`, which destroyed **60 resources**.
3. Verified with the AWS CLI: no EKS cluster, project nodes, NAT gateway or TerraWeek VPC left.

![snapshot](images/img10.png)

### Reflection: EKS with Terraform vs kind/minikube

| | kind / minikube | EKS with Terraform |
|---|---|---|
| Setup | One command, ready in minutes | More code, 10-20 minutes to apply |
| Runs on | A single machine | AWS managed control plane and worker nodes |
| Networking | Mostly handled locally | VPC, subnets, NAT gateway, security groups |
| LoadBalancer service | Needs extra tooling | Creates a real AWS load balancer |
| Cost | No extra cloud service charges | Control plane, nodes, NAT and load balancer |
| Best for | Learning and testing | Production-style environments |

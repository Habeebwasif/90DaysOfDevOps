# Day 67: TerraWeek Capstone: Multi-Environment Infrastructure with Workspaces and Modules

### Goal: One codebase, three environments (dev, staging, prod) using Terraform workspaces and custom modules. Region: `us-west-1`.

[**`Root main.tf`**](terraform-capstone/main.tf)

---

### Task 1: Learn Terraform Workspaces
Before building the project, understand workspaces:

```bash
mkdir terraweek-capstone && cd terraweek-capstone
terraform init

# See current workspace
terraform workspace show                    # default

# Create new workspaces
terraform workspace new dev
terraform workspace new staging
terraform workspace new prod

# List all workspaces
terraform workspace list

# Switch between them
terraform workspace select dev
terraform workspace select staging
terraform workspace select prod
```

![snapshot](images/img1.png)

---

**1. What does `terraform.workspace` return?** 

> The current workspace name as a string, e.g. `dev`.

**2. Where is each workspace's state?**

> Local: `terraform.tfstate.d/<workspace>/terraform.tfstate` (`default` uses `terraform.tfstate`). S3: `env:/<workspace>/<key>`.

**3. Workspaces vs separate directories?**

> Workspaces share one code folder and backend, with separate state. Directories give each environment its own root config and can use separate backends and accounts.

---

### Task 2: Set Up the Project Structure
Create this layout:

### Project structure

![snapshot](images/img2.png)

**Why this is good practice:** 

> each file and module has one job, code is reused across environments, and changes are easy to review.

### Task 3: Build the Custom Modules
Create three focused modules:

**Module 1: [`modules/vpc/`](terraform-capstone/modules/vpc)**
- Input: `cidr`, `public_subnet_cidr`, `environment`, `project_name`
- Resources: VPC, public subnet, internet gateway, route table, route table association
- Output: `vpc_id`, `subnet_id`
- All resources tagged with environment and project name

**Module 2: [`modules/security-group/`](terraform-capstone/modules/security-group)**
- Input: `vpc_id`, `ingress_ports`, `environment`, `project_name`
- Resources: Security group with dynamic ingress rules, allow all egress
- Output: `sg_id`

**Module 3: [`modules/ec2-instance/`](terraform-capstone/modules/ec2-instance)**
- Input: `ami_id`, `instance_type`, `subnet_id`, `security_group_ids`, `environment`, `project_name`
- Resources: EC2 instance with tags
- Output: `instance_id`, `public_ip`

Write and validate each module:
```bash
terraform validate
```

![snapshot](images/img3.png)

![snapshot](images/img4.png)

![snapshot](images/img5.png)

---

### Task 4: Wire It All Together with Workspace-Aware Config
In the root module, use `terraform.workspace` to drive environment-specific behavior.

**`locals.tf`:**
```hcl
locals {
  environment = terraform.workspace
  name_prefix = "${var.project_name}-${local.environment}"

  common_tags = {
    Project     = var.project_name
    Environment = local.environment
    ManagedBy   = "Terraform"
    Workspace   = terraform.workspace
  }
}
```

**`variables.tf`:**
```hcl
variable "project_name" {
  type    = string
  default = "terraweek"
}

variable "vpc_cidr" {
  type = string
}

variable "subnet_cidr" {
  type = string
}

variable "instance_type" {
  type = string
}

variable "ingress_ports" {
  type    = list(number)
  default = [22, 80]
}
```

**`main.tf`** -- call all three modules, passing workspace-aware names and variables.

**Environment-specific tfvars:**

`dev.tfvars`:
```hcl
vpc_cidr      = "10.0.0.0/16"
subnet_cidr   = "10.0.1.0/24"
instance_type = "t2.micro"
ingress_ports = [22, 80]
```

`staging.tfvars`:
```hcl
vpc_cidr      = "10.1.0.0/16"
subnet_cidr   = "10.1.1.0/24"
instance_type = "t2.small"
ingress_ports = [22, 80, 443]
```

`prod.tfvars`:
```hcl
vpc_cidr      = "10.2.0.0/16"
subnet_cidr   = "10.2.1.0/24"
instance_type = "t3.small"
ingress_ports = [80, 443]
```

Notice: dev allows SSH, prod does not. Different CIDRs prevent overlap. Instance types scale up per environment.

## tfvars differences

| Setting | dev | staging | prod |
|---|---|---|---|
| `vpc_cidr` | `10.0.0.0/16` | `10.1.0.0/16` | `10.2.0.0/16` |
| `subnet_cidr` | `10.0.1.0/24` | `10.1.1.0/24` | `10.2.1.0/24` |
| `instance_type` | `t3.micro` | `t3.small` | `t3.small` |
| `ingress_ports` | 22, 80 | 22, 80, 443 | 80, 443 |

---

### Task 5: Deploy All Three Environments
Deploy each environment using its workspace and tfvars file:

**Dev:**
```bash
terraform workspace select dev
terraform plan -var-file="dev.tfvars"
terraform apply -var-file="dev.tfvars"
```

![snapshot](images/img6.png)

**Staging:**
```bash
terraform workspace select staging
terraform plan -var-file="staging.tfvars"
terraform apply -var-file="staging.tfvars"
```

![snapshot](images/img7.png)

**Prod:**
```bash
terraform workspace select prod
terraform plan -var-file="prod.tfvars"
terraform apply -var-file="prod.tfvars"
```

![snapshot](images/img8.png)

After all three are deployed, verify:
```bash
# Check each workspace's resources
terraform workspace select dev && terraform output
terraform workspace select staging && terraform output
terraform workspace select prod && terraform output
```

![snapshot](images/img9.png)

Go to the AWS console and verify:
- Three separate VPCs with different CIDR ranges

![snapshot](images/img10.png)

- Three EC2 instances with different instance types

![snapshot](images/img11.png)

- Different Name tags per environment: `terraweek-dev-server`, `terraweek-staging-server`, `terraweek-prod-server`

**Verify:** Are all three environments completely isolated from each other?

> yes. they're all isolated from each other.

---

### Task 6: Document Best Practices

Write down everything you have learned this week as a Terraform best practices guide:

1. **Files:** separate providers, variables, outputs, main and locals.
2. **State:** use a remote backend with encryption, versioning and S3 locking (`use_lockfile = true`).
3. **Variables:** don't hardcode; use per-environment tfvars and `validation` blocks.
4. **Modules:** one concern each, clear inputs and outputs, pinned registry versions.
5. **Workspaces:** good for similar environments; use separate backends or accounts for strong isolation.
6. **Security:** keep state and secrets out of Git, restrict backend access and SSH.
7. **Commands:** `fmt` and `validate` before commit, `plan` before `apply`. Commit the lock file.
8. **Tagging:** project, environment and managed-by.
9. **Naming:** `<project>-<environment>-<resource>`.
10. **Cleanup:** destroy unused non-production environments.

---

### Task 7: Destroy All Environments
Clean up all three environments in reverse order:

```bash
terraform workspace select prod
terraform destroy -var-file="prod.tfvars"
```

![snapshot](images/img12.png)

```
terraform workspace select staging
terraform destroy -var-file="staging.tfvars"
```
![snapshot](images/img13.png)

```
terraform workspace select dev
terraform destroy -var-file="dev.tfvars"
```

![snapshot](images/img14.png)

Verify in the AWS console -- all VPCs, instances, security groups, and gateways should be gone.

> Verified and everything is gone.

Delete the workspaces:
```bash
terraform workspace select default
terraform workspace delete dev
terraform workspace delete staging
terraform workspace delete prod
```

![snapshot](images/img15.png)

**Verify:** Is your AWS account completely clean?

> Yes!

---

## TerraWeek summary

| Day | Concepts |
|-----|----------|
| 61 | IaC, HCL, init/plan/apply/destroy, state basics |
| 62 | Providers, resources, dependencies, lifecycle |
| 63 | Variables, outputs, data sources, locals, functions |
| 64 | Remote backend, locking, import, drift |
| 65 | Custom modules, registry modules, versioning |
| 66 | EKS with modules, real-world provisioning |
| 67 | Workspaces, multi-env, capstone project |

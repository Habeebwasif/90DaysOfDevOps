# Day 65 - Terraform Modules

Today I wrote my own EC2 and security group modules, called the EC2 module twice, and then replaced my hand-written VPC with the official registry VPC module.

---

## Task 1: Module structure

```
terraform-modules/
├── main.tf
├── variables.tf
├── outputs.tf
├── providers.tf
└── modules/
    ├── ec2-instance/
    │   ├── main.tf
    │   ├── variables.tf
    │   └── outputs.tf
    └── security-group/
        ├── main.tf
        ├── variables.tf
        └── outputs.tf
```

![snapshot](images/img1.png)

**Q: What is the difference between a root module and a child module?**

> The root module is the folder where I run `terraform apply`. A child module is a module that the root calls with a `module` block, like a function.

---

## Task 2: EC2 module

`modules/ec2-instance/variables.tf`
```hcl
variable "ami_id" {
  type = string
}

variable "instance_type" {
  type    = string
  default = "t2.micro"
}

variable "subnet_id" {
  type = string
}

variable "security_group_ids" {
  type = list(string)
}

variable "instance_name" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}
```

`modules/ec2-instance/main.tf`
```hcl
resource "aws_instance" "my-aws-ec2" {
  ami                    = var.ami_id
  instance_type          = var.instance_type
  subnet_id              = var.subnet_id
  vpc_security_group_ids = var.security_group_ids

  tags = merge(
    { Name = var.instance_name },
    var.tags
  )
}
```

`modules/ec2-instance/outputs.tf`
```hcl
output "instance_id" {
  value = aws_instance.my-aws-ec2.id
}

output "public_ip" {
  value = aws_instance.my-aws-ec2.public_ip
}

output "private_ip" {
  value = aws_instance.my-aws-ec2.private_ip
}
```

---

## Task 3: Security group module

`modules/security-group/main.tf`
```hcl
resource "aws_security_group" "my-aws-sg" {
  name   = var.sg_name
  vpc_id = var.vpc_id

  dynamic "ingress" {
    for_each = var.ingress_ports
    content {
      from_port   = ingress.value
      to_port     = ingress.value
      protocol    = "tcp"
      cidr_blocks = ["0.0.0.0/0"]
    }
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(
    { Name = var.sg_name },
    var.tags
  )
}
```

The `dynamic "ingress"` block loops over `ingress_ports` and creates one rule per port.

---

## Task 4: Call modules from root

Root `main.tf` (the active part):

```hcl
locals {
  common_tags = {
    Project = "TerraWeek"
  }
}

data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

# Registry module (Task 5)
module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "5.21.0"

  name = "terraweek-vpc"
  cidr = "10.0.0.0/16"

  azs             = slice(data.aws_availability_zones.available.names, 0, 2)
  public_subnets  = ["10.0.1.0/24", "10.0.2.0/24"]
  private_subnets = ["10.0.3.0/24", "10.0.4.0/24"]

  enable_nat_gateway   = false
  enable_dns_hostnames = true

  tags = local.common_tags
}

# Custom modules
module "web_sg" {
  source        = "./modules/security-group"
  vpc_id        = module.vpc.vpc_id
  sg_name       = "terraweek-web-sg"
  ingress_ports = [22, 80, 443]
  tags          = local.common_tags
}

module "web_server" {
  source             = "./modules/ec2-instance"
  ami_id             = data.aws_ami.amazon_linux.id
  instance_type      = "t3.micro"
  subnet_id          = module.vpc.public_subnets[0]
  security_group_ids = [module.web_sg.sg_id]
  instance_name      = "terraweek-web"
  tags               = local.common_tags
}

module "api_server" {
  source             = "./modules/ec2-instance"
  ami_id             = data.aws_ami.amazon_linux.id
  instance_type      = "t3.micro"
  subnet_id          = module.vpc.public_subnets[0]
  security_group_ids = [module.web_sg.sg_id]
  instance_name      = "terraweek-api"
  tags               = local.common_tags
}
```

Root `outputs.tf`
```hcl
output "web_server_ip" {
  value = module.web_server.public_ip
}

output "api_server_ip" {
  value = module.api_server.public_ip
}
```

First apply (with my hand-written VPC from Day 62): 8 resources created.

![snapshot](images/img2.png)
![snapshot](images/img3.png)
![snapshot](images/img4.png)

**Two instances running, same module, different names:**

![snapshot](images/img5.png)

---

## Task 5: Registry VPC module

After swapping my VPC for the registry module:

![snapshot](images/img6.png)
![snapshot](images/img7.png)

Both instances now use `terraweek-web-sg`:

![snapshot](images/img8.png)

**Q: How many resources did the VPC module create vs my hand-written VPC?**

> The registry module created **17** resources. My hand-written VPC from Day 62 had **5** (VPC, subnet, internet gateway, route table, association).

> The module also gives me 2 public and 2 private subnets, route tables for each, and manages the default network ACL, route table and security group.

**Q: Where does Terraform download registry modules?**

> Into `.terraform/modules/`. The `vpc` folder holds the module code, and `modules.json` records each module's source and version (mine resolved to `5.21.0`).

![snapshot](images/img9.png)

---

## Task 6: Versioning and best practices

**Version formats for a registry module:**

| Format | Meaning |
|---|---|
| `"5.21.0"` | exactly this version |
| `"~> 5.0"` | any 5.x, never 6.0 |
| `">= 5.0, < 6.0"` | any version in this range |

I ran `terraform init -upgrade` and then `terraform plan`. The result was **No changes**, because 5.21.0 is still the newest 5.x release. I kept the exact version `5.21.0` as the final value.

**`terraform state list`** shows each resource with its module prefix: `module.vpc.`, `module.web_sg.`, `module.web_server.`, `module.api_server.`. The two servers have the same resource name, and only the prefix tells them apart.

![snapshot](images/img10.png)

![snapshot](images/img11.png)

**Destroy:**
```bash
terraform destroy
```

![snapshot](images/img12.png)

### Five module best practices

1. **Pin versions** of registry modules, so an update can't break my setup.
2. **One job per module.** A security group module only makes a security group.
3. **Use variables, hardcode nothing.** That's why I could call the EC2 module twice with different names.
4. **Always add outputs**, because callers can only use what the module exposes (`module.web_sg.sg_id`).
5. **Add a README.md** to every custom module with its inputs and outputs.

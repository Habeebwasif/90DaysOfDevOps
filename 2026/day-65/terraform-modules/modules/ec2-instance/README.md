# EC2 Instance Module

A reusable Terraform module that creates one AWS EC2 instance. It takes a subnet and security groups as inputs and merges a Name tag with any extra tags.

---

## Module Structure

```
modules/ec2-instance/
├── main.tf        # EC2 instance resource definition
├── variables.tf   # Input variable declarations
├── outputs.tf     # Output value declarations
└── README.md
```

---

## Resources Created

| Resource | Type | Description |
|---|---|---|
| `aws_instance.my-aws-ec2` | `aws_instance` | A single EC2 instance |

The instance gets a public IP only if its subnet assigns one on launch (the registry VPC module's public subnets do).

---

## Usage

Call this module from the root `main.tf`:

```hcl
module "web_server" {
  source = "./modules/ec2-instance"

  ami_id             = data.aws_ami.amazon_linux.id
  instance_type      = "t3.micro"
  subnet_id          = module.vpc.public_subnets[0]
  security_group_ids = [module.web_sg.sg_id]
  instance_name      = "terraweek-web"
  tags               = local.common_tags
}
```

Call it again with a different `instance_name` to get a second instance.

---

## Variables (variables.tf)

| Name | Type | Default | Required | Description |
|---|---|---|---|---|
| `ami_id` | `string` | none | Yes | AMI ID for the instance |
| `instance_type` | `string` | `"t2.micro"` | No | EC2 instance type |
| `subnet_id` | `string` | none | Yes | Subnet where the instance is placed |
| `security_group_ids` | `list(string)` | none | Yes | Security group IDs to attach |
| `instance_name` | `string` | none | Yes | Value for the Name tag |
| `tags` | `map(string)` | `{}` | No | Extra tags merged with the Name tag |

---

## Outputs (outputs.tf)

| Name | Description |
|---|---|
| `instance_id` | ID of the EC2 instance |
| `public_ip` | Public IP address |
| `private_ip` | Private IP address |

Use them from the root like this:

```hcl
module.web_server.public_ip
module.web_server.instance_id
```

---

## How It Works (main.tf)

- Uses the given `ami_id` and `instance_type`.
- Places the instance in `subnet_id`.
- Attaches `security_group_ids` as VPC security groups.
- Merges the `Name` tag (from `instance_name`) with any `tags` passed in.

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

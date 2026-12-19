# Security Group Module

A reusable Terraform module that creates an AWS security group in a given VPC. Ingress rules are generated from a list of ports using a `dynamic` block, and all outbound traffic is allowed.

---

## Module Structure

```
modules/security-group/
├── main.tf        # Security group resource definition
├── variables.tf   # Input variable declarations
├── outputs.tf     # Output value declarations
└── README.md
```

---

## Resources Created

| Resource | Type | Description |
|---|---|---|
| `aws_security_group.my-aws-sg` | `aws_security_group` | A security group with one TCP ingress rule per port and allow-all egress |

---

## Usage

Call this module from the root `main.tf`:

```hcl
module "web_sg" {
  source = "./modules/security-group"

  vpc_id        = module.vpc.vpc_id
  sg_name       = "terraweek-web-sg"
  ingress_ports = [22, 80, 443]
  tags          = local.common_tags
}
```

---

## Variables (variables.tf)

| Name | Type | Default | Required | Description |
|---|---|---|---|---|
| `vpc_id` | `string` | none | Yes | VPC where the security group is created |
| `sg_name` | `string` | none | Yes | Name of the security group |
| `ingress_ports` | `list(number)` | `[22, 80]` | No | TCP ports to allow from anywhere |
| `tags` | `map(string)` | `{}` | No | Extra tags merged with the Name tag |

---

## Outputs (outputs.tf)

| Name | Description |
|---|---|
| `sg_id` | ID of the security group |

Use it from the root like this:

```hcl
module.web_sg.sg_id
```

---

## How It Works (main.tf)

- Creates the security group in `vpc_id` with the name `sg_name`.
- The `dynamic "ingress"` block loops over `ingress_ports` and creates one rule per port, so adding a port to the list adds a rule.
- Egress allows all outbound traffic.
- Merges the `Name` tag with any `tags` passed in.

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

---

## Note

Ingress is open to `0.0.0.0/0`, which is fine for a short-lived lab but too open for real use. In a real project, add a `cidr_blocks` variable and restrict SSH to your own IP.

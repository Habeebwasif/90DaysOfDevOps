# security-group module

Creates a security group in a VPC. Ingress rules are generated from a list of ports with a dynamic block. All egress is allowed.

## Inputs

| Name | Type | Default | Description |
|---|---|---|---|
| vpc_id | string | - | VPC for the security group |
| sg_name | string | - | Name of the security group |
| ingress_ports | list(number) | [22, 80] | TCP ports to allow |
| tags | map(string) | {} | Extra tags |

## Outputs

- sg_id

## Example

```hcl
module "web_sg" {
  source        = "./modules/security-group"
  vpc_id        = module.vpc.vpc_id
  sg_name       = "terraweek-web-sg"
  ingress_ports = [22, 80, 443]
}
```

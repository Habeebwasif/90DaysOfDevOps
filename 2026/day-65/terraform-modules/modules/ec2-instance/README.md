# EC2-instance module

Creates one EC2 instance. The Name tag is merged with any extra tags.

## Inputs

| Name | Type | Default | Description |
|---|---|---|---|
| ami_id | string | - | AMI ID |
| instance_type | string | t3.micro | Instance type |
| subnet_id | string | - | Subnet to launch in |
| security_group_ids | list(string) | - | Security groups to attach |
| instance_name | string | - | Value for the Name tag |
| tags | map(string) | {} | Extra tags |

## Outputs

- instance_id
- public_ip
- private_ip

## Example

```hcl
module "web_server" {
  source             = "./modules/ec2-instance"
  ami_id             = data.aws_ami.amazon_linux.id
  subnet_id          = module.vpc.public_subnets[0]
  security_group_ids = [module.web_sg.sg_id]
  instance_name      = "terraweek-web"
}
```

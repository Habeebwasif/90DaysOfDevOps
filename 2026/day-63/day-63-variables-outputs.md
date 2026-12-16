# Day 63: Terraform Variables, Outputs, Data Sources and Expressions

Today I made my Day 62 Terraform config dynamic. I replaced hardcoded values with variables, locals and data sources.

## Task 1: Extract Variables

I moved values like the CIDR blocks, project name and environment into `variables.tf`. Since `project_name` has no default, Terraform asked me for it.

![snapshot](images/img1.png)
![snapshot](images/img2.png)

**Q: What are the five variable types?**

| Type | Meaning | Example |
|---|---|---|
| `string` | Text | `"dev"` |
| `number` | Number | `22` |
| `bool` | True or false | `true` |
| `list` | Ordered values | `[22, 80, 443]` |
| `map` | Key-value pairs | `{ Owner = "me" }` |

## Task 2: Variable Files and Precedence

I used `.tfvars` files to keep values per environment, and saw that `-var` on the command line can override them.

![snapshot](images/img3.png)
![snapshot](images/img4.png)
![snapshot](images/img5.png)

**Q: What is the variable precedence (lowest to highest)?**

1. `default` in `variables.tf`
2. `TF_VAR_*` environment variables
3. `terraform.tfvars`, then `terraform.tfvars.json`
4. `*.auto.tfvars`
5. `-var` and `-var-file` (the last one on the command line wins)

Example: `-var="instance_type=t2.nano"` overrides the value in `terraform.tfvars`.

## Task 3: Add Outputs

I added outputs for the VPC, subnet, security group and instance details. They print after every apply, and I checked the public IP in the AWS console.

![snapshot](images/img6.png)
![snapshot](images/img7.png)
![snapshot](images/img8.png)

## Task 4: Use Data Sources

I stopped hardcoding the AMI ID and availability zone. Terraform now fetches them from AWS. Changing the zone recreated my subnet and EC2 instance, and I connected to the new server using SSH.

![snapshot](images/img9.png)
![snapshot](images/img10.png)
![snapshot](images/img11.png)
![snapshot](images/img12.png)
![snapshot](images/img13.png)

**Q: What is the difference between a resource and a data source?**

A `resource` creates and manages something. A `data` source only reads information.

## Task 5: Use Locals

I added `name_prefix` and `common_tags` in a `locals` block, then used `merge()` so my resources are tagged the same way.

![snapshot](images/img14.png)
![snapshot](images/img15.png)
![snapshot](images/img16.png)
![snapshot](images/img17.png)
![snapshot](images/img18.png)
![snapshot](images/img19.png)
![snapshot](images/img20.png)
![snapshot](images/img21.png)

## Task 6: Functions and Conditional Expressions

I practised functions in `terraform console`.

![snapshot](images/img22.png)

**Q: Which five functions are most useful?**

| Function | What it does |
|---|---|
| `merge` | Combines maps, such as tags |
| `lookup` | Gets a value from a map by key |
| `join` | Joins a list into one string |
| `cidrsubnet` | Calculates a subnet range |
| `upper` | Converts text to uppercase |

I renamed the key pair using `name_prefix`, so dev and prod don't clash.

![snapshot](images/img23.png)

I used a condition to pick the instance size. My account didn't allow `t2.micro` under Free Tier, so dev uses `t3.micro`.

```hcl
instance_type = var.environment == "prod" ? "t3.small" : "t3.micro"
```

Prod came up as `t3.small` while dev stayed on `t3.micro`.

![snapshot](images/img24.png)

## Public DNS

My DNS output was empty, so I enabled DNS hostnames on the VPC.

![snapshot](images/img25.png)

## Quick Notes

| Term | Meaning |
|---|---|
| `variable` | Input I can change |
| `local` | Value calculated once and reused inside the config |
| `output` | Value shown after apply |
| `data` | Information read from AWS |

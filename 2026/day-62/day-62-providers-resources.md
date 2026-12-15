# Day 62 -- Providers, Resources and Dependencies

Built a complete AWS networking stack with Terraform in **us-west-1**: VPC, subnet, internet gateway, route table, security group, key pair, EC2 instance and an S3 bucket. Then explored dependencies, lifecycle rules and destroy order.

---

## Task 1: Explore the AWS Provider

### File: [providers.tf](https://github.com/Habeebwasif/90DaysOfDevOps/blob/master/2026/day-62/terraform-aws-infra/providers.tf)

### `terraform init` output

Installed version: **hashicorp/aws v5.100.0**

![snapshot](images/img1.png)

### Lock file `.terraform.lock.hcl`

![snapshot](images/img2.png)

**What does ~> 5.0 mean? How is it different from >= 5.0 and = 5.0.0?** 

> `~> 5.0` allows any 5.x version (>= 5.0, < 6.0), so you get updates but no breaking major releases.

> `>= 5.0` allows 5.0 or anything higher with no upper limit, so a breaking 6.x could slip in.

> `= 5.0.0` allows exactly 5.0.0 only, so it's the most predictable but gets no fixes.

---

## Task 2: Build a VPC from Scratch

### File: [Main.tf](https://github.com/Habeebwasif/90DaysOfDevOps/blob/master/2026/day-62/terraform-aws-infra/main.tf)

`terraform plan` showed 5 resources to create. Apply result:

![snapshot](images/img3.png)

### Verification in the AWS VPC console

The resource map shows the VPC `TerraWeek-VPC` (10.0.0.0/16), the subnet `TerraWeek-Public-Subnet` in us-west-1c (10.0.1.0/24), the route table `TerraWeek-RouteTable` with its subnet association, and the internet gateway `TerraWeek-IGW`. All five resources are connected.

![snapshot](images/img4.png)

> I did not set `availability_zone` on the subnet, so AWS picked one automatically (us-west-1c).

---

## Task 3: Understand Implicit Dependencies

**How does Terraform know to create the VPC before the subnet?**
When a resource uses another resource's attribute (like `aws_vpc.my_vpc.id`), Terraform sees that reference and adds an edge in its dependency graph. A resource is created only after everything it references is finished. The VPC ID doesn't exist until AWS creates the VPC.

**What if the subnet were created before the VPC?**
It would fail. The `vpc_id` would have no real value, and AWS would reject the request. Terraform avoids this by ordering resources from the graph.

**All implicit dependencies in my config:**

| Resource | Depends on (via reference) |
|---|---|
| `aws_subnet.my_subnet` | `aws_vpc.my_vpc` |
| `aws_internet_gateway.igw` | `aws_vpc.my_vpc` |
| `aws_route_table.rt` | `aws_vpc.my_vpc`, `aws_internet_gateway.igw` |
| `aws_route_table_association.rt-association` | `aws_subnet.my_subnet`, `aws_route_table.rt` |
| `aws_security_group.my_sg` | `aws_vpc.my_vpc` |
| `aws_instance.my-ec2` | `aws_key_pair.my_key_pair`, `aws_subnet.my_subnet`, `aws_security_group.my_sg` |

---

## Task 4: Security Group and EC2 Instance

Apply output (3 added: key pair, security group, instance):

![snapshot](images/img5.png)

Instance running in the EC2 console (us-west-1c):

![snapshot](images/img6.png)

SSH into the instance works (the AMI is Ubuntu, so the login user is `ubuntu`):

![snapshot](images/img7.png)

> I used an Ubuntu AMI and `t3.micro` instead of Amazon Linux 2 and `t2.micro`. The SSH user depends on the AMI: Ubuntu uses `ubuntu`, Amazon Linux uses `ec2-user`.

---

## Task 5: Explicit Dependencies with `depends_on`

```hcl
resource "aws_s3_bucket" "s3-bucket" {
  bucket     = "terraweek-ec2"                 # Bucket name (globally unique)
  depends_on = [aws_instance.my-ec2]           # EXPLICIT dependency: create only after the instance
  tags = {
    Name = "TerraWeek-S3-Bucket"
  }
}
```

The bucket never references the instance, so Terraform wouldn't see a relationship. `depends_on` forces the order.

`terraform plan` (refreshing state before planning):

![snapshot](images/img8.png)

Bucket created after the instance:

![snapshot](images/img9.png)

### Dependency graph

Generated with `terraform graph | dot -Tpng > graph.png`:

![snapshot](images/graph.png)

Text version of the dependency tree (creation order):

```
aws_vpc.my_vpc
 ├── aws_subnet.my_subnet
 ├── aws_internet_gateway.igw
 │     └── aws_route_table.rt
 │           └── aws_route_table_association.rt-association (also needs my_subnet)
 └── aws_security_group.my_sg
aws_key_pair.my_key_pair
aws_instance.my-ec2   (needs my_subnet, my_sg, my_key_pair)
 └── aws_s3_bucket.s3-bucket   (explicit depends_on)
```

### When would you use `depends_on` in real projects? (two examples)

1. **Internet gateway before an EC2 with a public IP (or Elastic IP)**: depends_on = [aws_internet_gateway.igw] avoids errors when the IP is attached before the gateway exists.
2. **Database before the app server**: a user_data script connects to RDS, but the instance never references the database. depends_on = [aws_db_instance.db] makes sure the database exists first.

---

## Task 6: Lifecycle Rules and Destroy

### Lifecycle block on the EC2 instance

```hcl
resource "aws_instance" "my-ec2" {
  ami = "ami-00fec33ea4d5a5b0b"      # Changed from ami-0f5960456b81f5f88 to force replacement
  # ... other arguments unchanged ...

  lifecycle {
    create_before_destroy = true     # On replacement: build the new instance first, then delete the old one
  }
}
```

### Plan after changing the AMI

Changing the AMI ID forces replacement. The plan shows `must be replaced`, `+/-` and `# forces replacement` on the `ami` line. The `+/-` order means create first, then destroy (without the lifecycle rule it would be `-/+`).

![snapshot](images/img10.png)

### Applied replacement

I applied it to see the behaviour: the new instance (`i-0e6d7dca...`) is **Running** and initializing while the old one (`i-01f4d643...`) is **Shutting-down**. The new one was created first.

![snapshot](images/img11.png)

### `terraform destroy`

Terraform destroyed everything in reverse dependency order: S3 bucket, route table association, instance, route table, internet gateway, key pair, security group, subnet, and the VPC last. Result: **9 destroyed**.

![snapshot](images/img12.png)

Both instances show as **Terminated** in the console, confirming cleanup:

![snapshot](images/img13.png)

### The three lifecycle arguments

| Argument | What it does | When to use it |
|---|---|---|
| `create_before_destroy` | Creates the replacement first, then deletes the old resource | Zero-downtime replacements (e.g., servers behind a load balancer), or when names must stay unique |
| `prevent_destroy` | Makes any plan that would destroy the resource fail with an error | Protecting critical resources like production databases or important S3 buckets from accidental `destroy` or replacement |
| `ignore_changes` | Ignores changes to listed attributes made outside Terraform | When something else legitimately modifies a value, e.g. autoscaling changing `desired_capacity`, or tags added by another tool |

---

## Full main.tf (final version)

```hcl
# VPC - private network
resource "aws_vpc" "my_vpc" {
  cidr_block = "10.0.0.0/16"                   # 65,536 IPs
  tags = {
    Name = "TerraWeek-VPC"
  }
}

# Subnet under the VPC
resource "aws_subnet" "my_subnet" {
  cidr_block              = "10.0.1.0/24"      # 256 IPs
  vpc_id                  = aws_vpc.my_vpc.id  # Implicit dependency on the VPC
  map_public_ip_on_launch = true               # Auto-assign public IPs
  tags = {
    Name = "TerraWeek-Public-Subnet"
  }
}

# Internet gateway for the VPC
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.my_vpc.id                   # Implicit dependency on the VPC
  tags = {
    Name = "TerraWeek-IGW"
  }
}

# Route table - routes traffic from the subnet to the IGW
resource "aws_route_table" "rt" {
  vpc_id = aws_vpc.my_vpc.id                   # Implicit dependency on the VPC
  route {
    cidr_block = "0.0.0.0/0"                   # All internet traffic...
    gateway_id = aws_internet_gateway.igw.id   # ...goes through the IGW (implicit dependency)
  }
  tags = {
    Name = "TerraWeek-RouteTable"
  }
}

# Route table association to the subnet
resource "aws_route_table_association" "rt-association" {
  subnet_id      = aws_subnet.my_subnet.id     # Implicit dependency on the subnet
  route_table_id = aws_route_table.rt.id       # Implicit dependency on the route table
}

# Security group to allow traffic
resource "aws_security_group" "my_sg" {
  vpc_id = aws_vpc.my_vpc.id                   # Implicit dependency on the VPC
  ingress {
    description = "Allow ssh"
    cidr_blocks = ["0.0.0.0/0"]
    from_port   = 22
    protocol    = "tcp"
    to_port     = 22
  }
  ingress {
    description = "Allow HTTP"
    cidr_blocks = ["0.0.0.0/0"]
    from_port   = 80
    protocol    = "tcp"
    to_port     = 80
  }
  egress {
    description = "Allow all outbound"
    cidr_blocks = ["0.0.0.0/0"]
    from_port   = 0
    protocol    = "-1"                         # -1 is used for all protocols
    to_port     = 0
  }
  tags = {
    Name = "TerraWeek-SG"
  }
}

# SSH key pair
resource "aws_key_pair" "my_key_pair" {
  key_name   = "terra-key"
  public_key = file("~/.ssh/terra-key.pub")    # Local public key uploaded to AWS
}

# EC2 instance
resource "aws_instance" "my-ec2" {
  ami                         = "ami-00fec33ea4d5a5b0b" # Replaced AMI (was ami-0f5960456b81f5f88)
  instance_type               = "t3.micro"
  key_name                    = aws_key_pair.my_key_pair.key_name # Implicit dependency on the key pair
  subnet_id                   = aws_subnet.my_subnet.id           # Implicit dependency on the subnet
  vpc_security_group_ids      = [aws_security_group.my_sg.id]     # Implicit dependency on the SG
  associate_public_ip_address = true
  lifecycle {
    create_before_destroy = true               # Create the replacement before destroying the old one
  }
  tags = {
    Name = "TerraWeek-Server"
  }
}

# S3 bucket with an explicit dependency
resource "aws_s3_bucket" "s3-bucket" {
  bucket     = "terraweek-ec2"
  depends_on = [aws_instance.my-ec2]           # Explicit dependency: created after the instance
  tags = {
    Name = "TerraWeek-S3-Bucket"
  }
}
```

---

## Implicit vs Explicit Dependencies (in my own words)

- Implicit dependency: When I use one resource's attribute inside another, like vpc_id = aws_vpc.my_vpc.id, Terraform sees the reference and automatically creates the VPC first. I don't have to specify any order, and most of my config worked this way.

- Explicit dependency: When the order matters but there's no reference between the resources, I declare it myself with depends_on. In my project, the S3 bucket doesn't use anything from the EC2 instance, so I added depends_on = [aws_instance.my-ec2] to make it wait.

- My takeaway: Terraform builds a dependency graph from both kinds. It creates independent resources in parallel and destroys them in reverse order. I only describe the desired state, and Terraform works out the order.

---

## Key Learnings

- `~> 5.0` allows minor and patch updates but blocks breaking major versions. The lock file pins the exact version.
- Always check the console region. My first apply went to the wrong region, so I destroyed it and re-applied in us-west-1.
- The SSH username depends on the AMI (Ubuntu: `ubuntu`, Amazon Linux: `ec2-user`).
- Changing the AMI forces instance replacement, and `create_before_destroy` makes Terraform build the new instance first.
- Always run `terraform destroy` when done to avoid AWS charges.

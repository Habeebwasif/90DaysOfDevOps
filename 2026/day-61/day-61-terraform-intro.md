# Day 61 -- Introduction to Terraform and Your First AWS Infrastructure

### [Repository](https://github.com/Habeebwasif/Terraweek/blob/main/Day-1/main.tf)

### Task 1: Understand Infrastructure as Code
Before touching the terminal, research and write short notes on:

Q1. What is Infrastructure as Code (IaC)? Why does it matter in DevOps?

> It is a tool to create an `Infrastructure`, manage it, delete it. Terraform is owned by `HashiCorp` which itself is owned by `IBM`.

> `IaC` helps write code efficiently than many teams which can slow the deployment.

> `IaC` speeds up deployments, prevents errors/wrong configurations by defining servers, networks, and storage in code instead of setting them up by hand.

Q2. What problems does IaC solve compared to manually creating resources in the AWS console?

> `IaC` reduces the `Time-to-Market`.

> More Automation = Faster Deployment.

> Less Human Errors (e.g. Timely provisioning of resources `weekly` , `monthly`)

> Every resource is Utilized.

Q3. How is Terraform different from AWS CloudFormation, Ansible, and Pulumi?

Terraform vs Ansible

| Terraform | Ansible |
|---|---|
| Infrastructure as code (Ex:- creates Ec2 instance) | configuration managmt tool. (Ex: Install docker into the instance, update the instance) |
| You provision. | This configures |
| HashiCorp Configuration Language (HCL) | playbooks with YML. |

Terraform vs cloudformation

| Terraform | cloudformation |
|---|---|
| cloud agnostic (Ex:- utho, ibm, aws, any cloud) | It is only for AWS specific resources |
| For infra, you use **HCL**. | can be written in JSON, YML. |

Terraform vs OpenTofu

| Terraform | OpenTofu |
|---|---|
| It was **Open Source** before it was having BSL (Business Source License) | So during this period, OpenTofu forked terraform github and created similar Infra. |

Pulumi

| Pulumi |
|---|
| OOPs concepts - Infra with python, java code. |

Q4. What does it mean that Terraform is "declarative" and "cloud-agnostic"?

> `Declaravtive` means the end result you need.

```bash
 resource "aws_instance" "web" {
  count         = 2
  ami           = "ami-xxxxxxxx"   # placeholder
  instance_type = "t2.micro"
}
```

> there should be 2 instances like this and if you run it again with no changes, it does nothinng. Unless we change the count to 3. Then it adds only 1.

> `Cloud-agnostic` means it isnt tied to only one cloud. It uses plugins called `providers` to talk to AWS, Azure, GCP, IBM, Utho etcc. with the same HCL syntax and the same init, plan and apply workflow

---

### Task 2: Install Terraform and Configure AWS

1. Install Terraform:
```bash
# macOS
brew tap hashicorp/tap
brew install hashicorp/tap/terraform

# Linux (amd64)
wget -O - https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(lsb_release -cs) main" | sudo tee /etc/apt/sources.list.d/hashicorp.list
sudo apt update && sudo apt install terraform

# Windows
choco install terraform
```

![snapshot](images/img1.png)

2. Verify:
```bash
terraform -version
```

![snapshot](images/img2.png)

3. Install and configure the AWS CLI:
```bash
aws configure
# Enter your Access Key ID, Secret Access Key, default region (e.g., ap-south-1), output format (json)
```

4. Verify AWS access:
```bash
aws sts get-caller-identity
```

You should see your AWS account ID and ARN.

> Yes, able to see AWS account ID and ARN.

---

### Task 3: Your First Terraform Config -- Create an S3 Bucket
Create a project directory and write your first Terraform config:

```bash
mkdir terraform-basics && cd terraform-basics
```

Create a file called `main.tf` with:
1. A `terraform` block with `required_providers` specifying the `aws` provider
2. A `provider "aws"` block with your region
3. A `resource "aws_s3_bucket"` that creates a bucket with a globally unique name

Run the Terraform lifecycle:
```bash
terraform init      # Download the AWS provider
terraform plan      # Preview what will be created
terraform apply     # Create the bucket (type 'yes' to confirm)
```
![snapshot](images/img3.png)

![snapshot](images/img4.png)

![snapshot](images/img5.png)

Go to the AWS S3 console and verify your bucket exists.

![snapshot](images/img6.png)

**Document:** What did `terraform init` download? What does the `.terraform/` directory contain?

> It contains `providers` plugin which helps translate my HCL into AWS API calls.

---

### Task 4: Add an EC2 Instance
In the same `main.tf`, add:
1. A `resource "aws_instance"` using AMI `ami-0f5ee92e2d63afc18` (Amazon Linux 2 in ap-south-1 -- use the correct AMI for your region)
2. Set instance type to `t2.micro`
3. Add a tag: `Name = "TerraWeek-Day1"`

Run:
```bash
terraform plan      # You should see 1 resource to add (bucket already exists)
terraform apply
```

![snapshot](images/img7.png)

Go to the AWS EC2 console and verify your instance is running with the correct name tag.

![snapshot](images/img8.png)

**Document:** How does Terraform know the S3 bucket already exists and only the EC2 instance needs to be created?

> Terraform compares the configuration with the state file and changes only the differences

---

### Task 5: Understand the State File
Terraform tracks everything it creates in a state file. Time to inspect it.

1. Open `terraform.tfstate` in your editor -- read the JSON structure
2. Run these commands and document what each returns:
```bash
terraform show                          # Human-readable view of current state
terraform state list                    # List all resources Terraform manages
terraform state show aws_s3_bucket.<name>   # Detailed view of a specific resource
terraform state show aws_instance.<name>
```

![snapshot](images/img9.png)

![snapshot](images/img10.png)

![snapshot](images/img11.png)

![snapshot](images/img12.png)

3. Answer these questions in your notes:
- What information does the state file store about each resource?

> Each resource's type, name, real ID, attributes (ARN, IP, tags) and dependencies.
   
- Why should you never manually edit the state file?

> It can get corrupt or mismatch real infrastructure which will replace or lose track of resources.

- Why should the state file not be committed to Git?

> It can contain secrets in plain text and can become outdated or conflict between team members. So we use a remote backend instead.

---

### Task 6: Modify, Plan, and Destroy
1. Change the EC2 instance tag from `"TerraWeek-Day1"` to `"TerraWeek-Modified"` in your `main.tf`
2. Run `terraform plan` and read the output carefully:

![snapshot](images/img13.png)

- What do the `~`, `+`, and `-` symbols mean?

> ~ updates a resource in place, + creates it and - destroys it. -/+ means destroy and recreate.

- Is this an in-place update or a destroy-and-recreate?

> It's an in-place update (~). Only the EC2 instance's Name tag changes, so the instance keeps its ID and isn't replaced.

4. Apply the change
5. Verify the tag changed in the AWS console

![snapshot](images/img14.png)

6. Finally, destroy everything:
```bash
terraform destroy
```

![snapshot](images/img15.png)

![snapshot](images/img16.png)

7. Verify in the AWS console -- both the S3 bucket and EC2 instance should be gone

![snapshot](images/img17.png)

![snapshot](images/img18.png)

> Verified both the S3 bucket and EC2 instance are gone.

---


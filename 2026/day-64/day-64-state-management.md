# Day 64: Terraform State Management and Remote Backends

## Local vs remote state

![snapshot](images/localvstate.jpg)

## Task 1: Inspect state

![snapshot](images/img1.png)
![snapshot](images/img2.png)
![snapshot](images/img3.png)
![snapshot](images/img4.png)

**How many resources does Terraform track?**

> I have 9 managed resources and 2 data sources, so 11 entries in `state list`.

**What does the state store for EC2?**

> Much more than I wrote: ID, ARN, AMI, instance type, availability zone, private and public IPs, DNS names, subnet, security groups, tags and more.

**What is `serial`?**

> It is the version number of the state. It goes up when the state changes. Mine was 80.

## Task 2: S3 remote backend

I created the S3 bucket and DynamoDB table in `us-west-1`, enabled versioning, and added this backend:

```hcl
terraform {
  backend "s3" {
    bucket         = "terraweek-state-storage"
    key            = "dev/terraform.tfstate"
    region         = "us-west-1"
    encrypt        = true
    dynamodb_table = "terraweek-state-lock"
    use_lockfile   = true
  }
}
```

I ran `terraform init -migrate-state`, and the plan showed no changes. `dynamodb_table` is deprecated, so next time I would use only `use_lockfile`.

![snapshot](images/img5.png)
![snapshot](images/img6.png)
![snapshot](images/img7.png)
![snapshot](images/img8.png)

## Task 3: State locking

I left `apply` waiting in one terminal and ran `plan` in another. I got:

`Error: Error acquiring the state lock`

**Why is locking important?**

> It stops two people from working on the same state at once, which could overwrite changes or corrupt it.

![snapshot](images/img9.png)
![snapshot](images/img10.png)
![snapshot](images/img11.png)

## Task 4: Import

I created `terraweek-import-test-manualbucket` manually, added its resource block and ran `terraform import`. The plan showed no changes.

**Import vs create:**

> Import brings an existing resource into state. Create makes a new resource and then tracks it.

![snapshot](images/img12.png)
![snapshot](images/img13.png)
![snapshot](images/img14.png)

## Task 5: State mv and rm

I renamed `imported` to `logs_bucket`, removed it from state, and imported it again. After `state rm`, the plan wanted to create the bucket because the block was still in my code, so I re-imported instead of applying.

- **`state mv`:** I would use it to rename a resource or move it into a module without recreating it.
- **`state rm`:** I would use it to stop managing a resource without deleting it.

![snapshot](images/img15.png)
![snapshot](images/img16.png)
![snapshot](images/img17.png)
![snapshot](images/img18.png)
![snapshot](images/img19.png)

## Task 6: State drift

Drift means the real infrastructure no longer matches Terraform. In the console, I renamed the `Name` tag key to `ManuallyChnaged` and added `Owner = manual`. The plan detected both changes.

![snapshot](images/img20.png)

I ran `terraform apply` to restore my config, then `plan` showed no changes.

![snapshot](images/img21.png)
![snapshot](images/img22.png)

**How do teams prevent drift?**

> Limit console access, make all changes through CI/CD, and run regular `terraform plan` checks.

## When to use

| Command | When I would use it |
|---|---|
| `state mv` | Rename or move a resource |
| `state rm` | Stop managing it, but keep it in AWS |
| `import` | Manage an existing resource |
| `force-unlock` | Clear a stale lock when nothing else is running |
| `apply -refresh-only` | Update state to match real infrastructure (replaces `refresh`) |

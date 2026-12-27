# Log Archival to AWS S3

Archives old service logs from an EC2 server to S3 every week.
Personal project using dummy logs.

## Flow
GitHub Actions --(OIDC)--> IAM role --> SSM Run Command --> EC2 --> S3
SSM run output --> CloudWatch Logs

## What it does
- Picks rotated logs 7+ days old; never the live `app.log`
- Compresses them per service and uploads to S3
- Deletes local files only after the uploaded size matches
- Runs weekly on a schedule, or manually with a dry-run option
- Moves archives to Glacier Instant Retrieval after 30 days, deletes after 365
- Keeps run output in CloudWatch (`/log-archive/runs`)

## Tools
Terraform (S3 remote state with locking), AWS (EC2, S3, IAM, SSM, CloudWatch),
GitHub Actions, Bash

## Run it
1. Create an OIDC provider for GitHub in AWS, if you don't have one
2. Create a versioned S3 bucket for Terraform state
3. Set bucket names, role ARNs and repo identity in `terraform/`
4. Run `terraform init` and `terraform apply` from `terraform/`
5. Add repo variables `AWS_ROLE_ARN` and `S3_BUCKET`
6. Run the `archive-logs` workflow (dry run first)



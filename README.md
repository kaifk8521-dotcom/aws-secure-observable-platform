# Secure, Observable AWS Platform (Terraform + GitHub Actions)

One integrated project that combines three classic AWS exercises into a single, production-style platform, built entirely as code:

1. **Highly available web tier**: VPC across 2 AZs, ALB, Auto Scaling Group in private subnets, NAT gateway.
2. **Serverless API**: API Gateway (HTTP API) + Lambda (Python) + DynamoDB.
3. **Monitoring and alerting**: CloudWatch agent, log groups, metric filters, dashboard with SLI widgets, alarms, SNS email alerts.

Plus: KMS encryption, GuardDuty, Security Hub, VPC flow logs, SSM Session Manager (no SSH), IMDSv2, least-privilege IAM, and a CI/CD pipeline that authenticates to AWS with GitHub OIDC (no stored keys).

Read **docs/GUIDE.md** for the architecture, phased build plan, exercises and interview notes.

## Layout

```
bootstrap/            one-time: state bucket, GitHub OIDC roles, budget alert (local state)
modules/
  network/            VPC, subnets, NAT, route tables, flow logs
  compute/            ALB, target group, launch template, ASG, instance role, security groups
  api/                DynamoDB, Lambda, HTTP API, access logs, throttling
  monitoring/         SNS, metric filter, alarms, dashboard
  security/           KMS key, GuardDuty, Security Hub
envs/dev/             wires the modules together (S3 remote state)
.github/workflows/    PR checks + plan, apply on merge, manual destroy
```

## Quick start

Prerequisites: a **dedicated sandbox AWS account**, Terraform >= 1.10, AWS CLI configured, a GitHub repo for this code.

```bash
# 1. Bootstrap (once)
cd bootstrap
cp terraform.tfvars.example terraform.tfvars   # edit the 3 values
terraform init && terraform apply
terraform output github_variables_to_set       # copy these into GitHub

# 2. GitHub: Settings > Secrets and variables > Actions > Variables
#    AWS_REGION, TF_STATE_BUCKET, AWS_PLAN_ROLE_ARN, AWS_APPLY_ROLE_ARN, ALERT_EMAIL
#    Settings > Environments > New environment "dev" (required reviewer, deploy from main only)

# 3. First deploy from your laptop (fastest way to learn and debug)
cd ../envs/dev
cp terraform.tfvars.example terraform.tfvars   # set alert_email
terraform init -backend-config="bucket=<TF_STATE_BUCKET>" -backend-config="region=ca-central-1"
terraform fmt -recursive && terraform validate
terraform plan -out=tfplan
terraform apply tfplan

# 4. Try it
terraform output app_url        # open in a browser, refresh to see different instances
terraform output dashboard_url  # CloudWatch dashboard

# 5. ALWAYS tear down when you stop studying (NAT gateway + ALB cost money)
terraform destroy
```

Check your email and **confirm the SNS subscription**, otherwise alarms will not reach you.

# Project Guide: Secure, Observable AWS Platform

Use this guide alongside the code. Read a phase, build it, break it, understand it, then move on.

> **Honesty note:** this scaffold was written without being able to run `terraform apply` against a real account. Expect to fix small things (a typo, a provider quirk, a scanner rule). That debugging is part of the learning and is great interview material. Section 9 lists what to verify first.

---

## 1. Architecture

```mermaid
flowchart LR
  U[User] --> ALB[ALB - public subnets]
  ALB --> ASG[ASG EC2 x2 - private subnets]
  ASG -->|NAT| NET[(Internet: dnf, SSM, CloudWatch)]
  ASG -. browser calls .-> APIGW[API Gateway HTTP API]
  APIGW --> L[Lambda Python]
  L --> DDB[(DynamoDB)]
  ASG -->|agent| CWL[CloudWatch Logs + Metrics]
  L --> CWL
  APIGW --> CWL
  CWL --> AL[Alarms + Dashboard + SLIs]
  AL --> SNS[SNS email]
  KMS[KMS key] -.encrypts.-> CWL
  KMS -.encrypts.-> SNS
  GD[GuardDuty + Security Hub] -.watches.-> ASG
  GH[GitHub Actions via OIDC] -->|terraform plan/apply| AWS[(AWS account)]
```

Key design choices:

- **No SSH, no key pairs.** Instances sit in private subnets. You get a shell with SSM Session Manager.
- **IMDSv2 required**, encrypted EBS, instances accept HTTP only from the ALB security group.
- **One NAT gateway** by default (cheap). Set `single_nat_gateway = false` for one per AZ (real HA).
- **HTTP API + Lambda proxy (payload 2.0)** instead of the older REST API. It is cheaper, simpler in Terraform, and has built-in CORS.
- **S3 native state locking** (`use_lockfile`, Terraform >= 1.10). No DynamoDB lock table needed.
- **GitHub OIDC** replaces long-lived AWS keys. The PR "plan" role is read-only; the "apply" role can only be assumed by jobs running in the `dev` GitHub Environment.

## 2. How this maps to the trainer's three projects

| Trainer project | Where it lives here | What you add beyond the guide |
|---|---|---|
| 1. HA web app (EC2 + ALB + ASG) | `modules/network`, `modules/compute` | IaC, IMDSv2, SSM instead of SSH, flow logs, target-tracking scaling, rolling instance refresh |
| 2. Serverless REST API | `modules/api` | Terraform, least-privilege IAM scoped to one table, throttling, access logs, X-Ray, input validation and proper status codes |
| 3. Monitoring and alerting | `modules/monitoring` + agent config in `modules/compute/user_data.sh.tftpl` | Dashboard with SLI/SLO widgets, metric filter from logs, alarms for 5xx / latency / unhealthy hosts / Lambda errors, encrypted SNS |

Differences from the trainer guide worth knowing: Amazon Linux 2023 (`dnf`, not `yum`), CloudWatch agent installed from the repo and configured with JSON instead of the wizard, HTTP API instead of REST API.

## 3. Phased build plan

Do these in order. After each phase run `terraform fmt -recursive`, `terraform validate`, `terraform plan`, then apply and test.

**Phase 0: Bootstrap and safety (30 to 60 min)**
Run `bootstrap/`. Create the GitHub variables and the `dev` environment. Confirm the budget alert email.
Checkpoint: you can explain what OIDC is and why there are two roles.

**Phase 1: Network (module `network`)**
Comment out every other module in `envs/dev/main.tf` and apply only `security` and `network`.
Checkpoint: in the console, find the 4 subnets, 2 route tables, NAT, flow log group. Why do private route tables point to NAT?

**Phase 2: Compute (module `compute`)**
Needs `api_url`; temporarily pass a dummy string, or enable the `api` module first (Phase 3). Open `app_url`, refresh, watch the instance ID change.
Checkpoint: terminate one instance in the console. Watch the ASG replace it and the ALB drain it.

**Phase 3: API (module `api`)**
```bash
API=$(terraform output -raw api_url)
curl -X POST "$API/users" -H 'Content-Type: application/json' -d '{"id":"123","name":"Alice","info":"Tester"}'
curl "$API/users?id=123"
curl -X PUT "$API/users" -H 'Content-Type: application/json' -d '{"id":"123","info":"Updated"}'
curl "$API/users?id=123"
curl -X DELETE "$API/users?id=123"
curl -i "$API/users?id=123"    # expect 404
curl -i -X POST "$API/users" -H 'Content-Type: application/json' -d '{"name":"no id"}'   # expect 400
```
Checkpoint: read the Lambda logs in CloudWatch. Explain why the Lambda role cannot touch any other table.

**Phase 4: Observability (module `monitoring`)**
Open the dashboard. Confirm the SNS email subscription. Then do the break-it exercises in section 7.
Checkpoint: you have personally triggered at least two alarms and received the emails.

**Phase 5: Security (module `security` + review)**
Look at GuardDuty and Security Hub findings. Pick three findings, understand them, fix them in Terraform, and write what you changed in a `docs/security-findings.md` file.
Checkpoint: you can discuss a real finding and your fix.

**Phase 6: Pipeline hardening**
1. Open a pull request and confirm: fmt, validate, Trivy, plan comment.
2. Merge, approve the `dev` environment deployment, watch apply run.
3. **Pin every third-party action to a full commit SHA** (look up the SHA of the tag you use; or let Dependabot manage it). Keep a comment with the tag. This matches the supply-chain lesson already on your resume.
4. In the `dev` environment settings, restrict deployments to the `main` branch and add yourself as required reviewer.

**Phase 7: Polish**
Architecture diagram image, README screenshots (dashboard, alarm email, Security Hub), cost notes, and a short "what I learned / what broke" section.

## 4. Module reference

| Module | Key inputs | Key outputs |
|---|---|---|
| `network` | `name`, `azs`, `public_subnet_cidrs`, `private_subnet_cidrs`, `single_nat_gateway`, `kms_key_arn` | `vpc_id`, `public_subnet_ids`, `private_subnet_ids` |
| `compute` | `vpc_id`, subnet IDs, `instance_type`, `min/desired/max`, `api_url`, `kms_key_arn` | `alb_dns_name`, `alb_arn_suffix`, `target_group_arn_suffix`, `asg_name`, `log_group_name` |
| `api` | `name`, `allowed_origins`, throttle limits, `kms_key_arn` | `api_url`, `api_id`, `lambda_function_name`, `table_name` |
| `monitoring` | ALB/TG suffixes, `asg_name`, `lambda_function_name`, `app_log_group_name`, `alert_email`, `kms_key_arn` | `sns_topic_arn`, `dashboard_name` |
| `security` | `name`, `enable_guardduty`, `enable_securityhub` | `kms_key_arn` |

Why modules like this: each has one job, takes plain inputs, exposes plain outputs, and has no hidden dependencies on the others. `envs/dev` is the only place that knows how they connect, so you could add `envs/prod` with different variables and reuse everything.

## 5. How the pipeline and OIDC work

1. A workflow job asks GitHub for a short-lived OIDC token that says which repo, branch or environment it is running in.
2. `configure-aws-credentials` exchanges that token with AWS STS for temporary credentials by assuming a role.
3. The role's **trust policy** only accepts tokens whose `sub` claim matches:
   - `repo:OWNER/REPO:pull_request` for the **plan role** (read-only)
   - `repo:OWNER/REPO:environment:dev` for the **apply role**
4. No AWS keys are stored in GitHub. Nothing to leak or rotate.

Be ready to explain: why separate plan and apply roles, why the environment gate matters, and what the risk of `AdministratorAccess` on the apply role is (acceptable only in a sandbox; the stretch goal is a scoped policy).

## 6. Security decisions and intentional exceptions

Done on purpose: encrypted EBS, IMDSv2, no SSH, private instances, default security group locked, flow logs, CMK with rotation for logs and SNS, least-privilege Lambda role, S3 state bucket with TLS-only policy and public access blocked, GuardDuty, Security Hub.

Intentional lab exceptions (also listed in `.trivyignore`; keep the reasons written):

- ALB is internet-facing on **HTTP**. Upgrade: ACM certificate, HTTPS listener, redirect 80 to 443, optionally WAF.
- ALB security group allows `0.0.0.0/0` on port 80 (needed for a public ALB).
- Instances can send 80/443 out to the internet through NAT. Upgrade: VPC interface endpoints for SSM and CloudWatch, then remove the NAT dependency.
- CORS allows `*` because the ALB hostname is unknown at API creation time. Upgrade: put the ALB behind a fixed domain, then set `allowed_origins`.
- DynamoDB uses AWS-owned encryption. Upgrade: customer-managed key (needs key policy and IAM work).

## 7. Observability, SLOs and break-it exercises

**SLIs and SLOs on the dashboard**
- ALB availability = `100 * (1 - target 5xx / requests)`, SLO 99.9%.
- API success rate = `100 * (1 - Lambda errors / invocations)`, SLO 99.9%.
- Error budget at 99.9% over 30 days is about 43 minutes of full failure. Practice saying this out loud.

**Exercises (write down what you saw and how long detection took)**

1. **CPU alarm.** Open a Session Manager shell on an instance (EC2 console > Connect > Session Manager). Run `for i in 1 2; do yes > /dev/null & done`. Watch CPU climb, the ASG scale out, the alarm fire, and the email arrive. Kill the jobs with `pkill yes`.
2. **Unhealthy host.** In a session run `sudo systemctl stop httpd`. Watch the target go unhealthy, the alarm fire, and the ASG replace the instance (ELB health check).
3. **5xx from logs.** Make Apache fail a path or edit a page to return an error, hit it repeatedly, and watch the metric filter and `apache-5xx-from-logs` alarm.
4. **Lambda errors.** Temporarily break `handler.py` (for example reference an undefined variable), apply, call the API, and watch the Lambda error alarm and the success-rate SLI drop. Fix it and see the alarm return to OK.
5. **Write an incident note** for one of these: timeline, detection, root cause, fix, follow-up. This mirrors the post-incident reviews the SRE job postings ask for.

**CloudWatch Logs Insights queries to practice** (log group `/ec2/secure-obs-dev/httpd`)
```
fields @timestamp, @message | sort @timestamp desc | limit 50
fields @message | filter @message like / 5\d\d / | stats count() by bin(5m)
```

## 8. Cost control

- The expensive parts are the **NAT gateway** (about 0.05 USD/hour plus data) and the **ALB** (about 0.025 USD/hour). Roughly a few USD per day if left running.
- GuardDuty and Security Hub have free trials, then small charges. Security Hub controls work best with AWS Config recording, which also costs money, so Config is left as a stretch goal.
- Habit: `terraform destroy` (or the manual destroy workflow) at the end of every session.
- The budget in `bootstrap/` emails you at 80% of the monthly limit.
- If destroy fails on the KMS key or log groups, re-run it; KMS keys enter a 7-day deletion window by design.

## 9. Verify these first (things I could not test)

1. Run `terraform fmt -recursive` and `terraform validate` in `envs/dev`, then `bootstrap/`.
2. **Provider version.** If `aws_securityhub_account` or another resource complains, check the provider docs for your installed 5.x version.
3. **Existing services.** If GuardDuty or Security Hub already exist in the account/region, set `enable_guardduty = false` / `enable_securityhub = false`. If the account already has the GitHub OIDC provider, set `create_github_oidc_provider = false` in bootstrap.
4. **Trivy rule IDs** in `.trivyignore` came from memory. Run the scan, read the actual IDs it reports, and adjust the file. Do not blindly ignore findings; read each one.
5. **Action versions** (`trivy-action`, `configure-aws-credentials`, etc.). Check the latest releases and pin to SHAs.
6. **Metric filter pattern** assumes Apache's 9-field combined log format. Test it in the console (Log group > Metric filters > Test pattern) if the alarm never fires.
7. **Dashboard metrics** for new resources can take a few minutes to appear.
8. The lab's `AdministratorAccess` apply role is for a **sandbox account only**.

## 10. Troubleshooting quick list

| Symptom | Likely cause |
|---|---|
| Targets stay unhealthy | `/health` file not created; check user data log `/var/log/cloud-init-output.log` via Session Manager |
| No logs in CloudWatch | Agent not started or instance role missing `CloudWatchAgentServerPolicy`; check `/opt/aws/amazon-cloudwatch-agent/logs/` |
| Web page buttons fail | CORS, or the API URL placeholder; open the browser dev tools network tab |
| Alarm emails never arrive | SNS subscription not confirmed; check spam |
| `terraform init` backend error | Missing `-backend-config` bucket/region |
| Instances cannot install packages | NAT route missing or instance egress rules too tight |
| Log group creation fails with KMS error | Key policy statement for `logs.<region>.amazonaws.com` missing or region mismatch |

## 11. Interview questions this project prepares you for

- Walk me through the request path from the browser to DynamoDB.
- Why are instances in private subnets, and how do they reach the internet? What are the NAT trade-offs and failure modes?
- What happens when an AZ goes down? What is the single point of failure in this design (hint: single NAT)?
- How does the ASG decide to replace an instance? What is the difference between EC2 and ELB health checks?
- Why use IMDSv2? Why SSM Session Manager instead of SSH?
- How does your Lambda role follow least privilege? What would you change for production?
- How does GitHub OIDC work, and why is it better than access keys? What does the `sub` claim protect against?
- How do you manage Terraform state safely? What is state locking?
- Define SLI, SLO and error budget using your dashboard.
- Tell me about an alarm you triggered on purpose and how you found the root cause.
- What did Trivy or Security Hub flag, and what did you do about it?

## 12. Stretch goals (pick by target role)

**Observability roles (Miratech, CI Financial):** add Prometheus and Grafana on EKS using your existing EKS project; OpenTelemetry collector; CloudWatch dashboards as code for a second service; Python script that exports alarm history; composite alarms; SLO burn-rate alerts.
**Security roles (Synechron):** AWS Config rules, SCP/Organizations concepts, Secrets Manager for a DB credential, customer-managed key for DynamoDB, VPC endpoints to remove the NAT, WAF on the ALB, Checkov or tfsec alongside Trivy, CIS benchmark notes.
**General:** HTTPS with ACM and Route 53, a second environment (`envs/prod`), Infracost in PRs, scoped apply-role policy, `tflint`, Terratest or `terraform test`, unit tests for `handler.py` with `pytest`.

## 13. Turning this into resume bullets (only after you have built it)

Draft, then edit with your real results and numbers:

- Built a multi-AZ AWS platform entirely in Terraform (reusable network, compute, API, monitoring and security modules) with S3 remote state and native locking.
- Delivered infrastructure through GitHub Actions using OIDC federation (no stored credentials), with fmt, validate, Trivy IaC scanning and plan-on-PR gates.
- Implemented CloudWatch observability: custom agent metrics and logs, metric filters, SLI/SLO dashboard and SNS alerting; validated alarms through controlled failure tests.
- Hardened the platform with private subnets, IMDSv2, SSM Session Manager, CMK encryption, least-privilege IAM, GuardDuty and Security Hub, and remediated [N] findings.

Only include Python, Bash or tool names you have actually used in it. Send me the GitHub link when it is done and I will rewrite your resumes for each job with it.

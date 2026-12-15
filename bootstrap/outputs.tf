output "state_bucket" {
  value = aws_s3_bucket.state.id
}

output "plan_role_arn" {
  value = aws_iam_role.plan.arn
}

output "apply_role_arn" {
  value = aws_iam_role.apply.arn
}

output "github_variables_to_set" {
  description = "Create these as repository VARIABLES (Settings > Secrets and variables > Actions > Variables)."
  value = {
    AWS_REGION         = var.region
    TF_STATE_BUCKET    = aws_s3_bucket.state.id
    AWS_PLAN_ROLE_ARN  = aws_iam_role.plan.arn
    AWS_APPLY_ROLE_ARN = aws_iam_role.apply.arn
  }
}

output "alb_dns_name" {
  value = aws_lb.this.dns_name
}

output "alb_arn_suffix" {
  description = "Used as the LoadBalancer dimension in CloudWatch metrics."
  value       = aws_lb.this.arn_suffix
}

output "target_group_arn_suffix" {
  description = "Used as the TargetGroup dimension in CloudWatch metrics."
  value       = aws_lb_target_group.this.arn_suffix
}

output "asg_name" {
  value = aws_autoscaling_group.this.name
}

output "log_group_name" {
  value = aws_cloudwatch_log_group.app.name
}

output "instance_security_group_id" {
  value = aws_security_group.instances.id
}

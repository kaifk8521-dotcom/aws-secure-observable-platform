output "app_url" {
  value = "http://${module.compute.alb_dns_name}"
}

output "api_url" {
  value = module.api.api_url
}

output "dashboard_url" {
  value = "https://${var.region}.console.aws.amazon.com/cloudwatch/home?region=${var.region}#dashboards:name=${module.monitoring.dashboard_name}"
}

output "alerts_topic_arn" {
  value = module.monitoring.sns_topic_arn
}

output "asg_name" {
  value = module.compute.asg_name
}

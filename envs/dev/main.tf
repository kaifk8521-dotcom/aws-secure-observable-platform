data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  name = "${var.project}-${var.environment}"
  azs  = slice(data.aws_availability_zones.available.names, 0, 2)

  # 10.0.1.0/24, 10.0.2.0/24 public; 10.0.3.0/24, 10.0.4.0/24 private (same layout as the trainer guide)
  public_subnet_cidrs  = [for i in range(2) : cidrsubnet(var.vpc_cidr, 8, i + 1)]
  private_subnet_cidrs = [for i in range(2) : cidrsubnet(var.vpc_cidr, 8, i + 3)]
}

module "security" {
  source             = "../../modules/security"
  name               = local.name
  enable_guardduty   = var.enable_guardduty
  enable_securityhub = var.enable_securityhub
}

module "network" {
  source               = "../../modules/network"
  name                 = local.name
  vpc_cidr             = var.vpc_cidr
  azs                  = local.azs
  public_subnet_cidrs  = local.public_subnet_cidrs
  private_subnet_cidrs = local.private_subnet_cidrs
  single_nat_gateway   = var.single_nat_gateway
  kms_key_arn          = module.security.kms_key_arn
}

module "api" {
  source          = "../../modules/api"
  name            = local.name
  allowed_origins = var.allowed_origins
  kms_key_arn     = module.security.kms_key_arn
}

module "compute" {
  source             = "../../modules/compute"
  name               = local.name
  vpc_id             = module.network.vpc_id
  public_subnet_ids  = module.network.public_subnet_ids
  private_subnet_ids = module.network.private_subnet_ids
  instance_type      = var.instance_type
  min_size           = var.asg_min_size
  desired_capacity   = var.asg_desired_capacity
  max_size           = var.asg_max_size
  api_url            = module.api.api_url
  kms_key_arn        = module.security.kms_key_arn
}

module "monitoring" {
  source                  = "../../modules/monitoring"
  name                    = local.name
  alb_arn_suffix          = module.compute.alb_arn_suffix
  target_group_arn_suffix = module.compute.target_group_arn_suffix
  asg_name                = module.compute.asg_name
  lambda_function_name    = module.api.lambda_function_name
  app_log_group_name      = module.compute.log_group_name
  alert_email             = var.alert_email
  kms_key_arn             = module.security.kms_key_arn
}

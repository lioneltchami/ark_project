# Production RDS Instance Configuration

include "root" {
  path = find_in_parent_folders()
}

locals {
  account_vars = read_terragrunt_config(find_in_parent_folders("account.hcl"))
  region_vars  = read_terragrunt_config(find_in_parent_folders("region.hcl"))
}

terraform {
  source = "../../../modules//rds"
}

dependency "kms" {
  config_path = "../kms"

  mock_outputs = {
    rds_kms_key_arn = "arn:aws:kms:us-east-1:123456789012:key/mock-key-id"
  }
}

dependency "vpc" {
  config_path = "../vpc"

  mock_outputs = {
    database_subnet_group_name = "mock-subnet-group"
  }
}

dependency "security_groups" {
  config_path = "../security-groups"

  mock_outputs = {
    database_security_group_id = "sg-mock"
  }
}

dependency "parameter_group" {
  config_path = "../rds-parameter-group"

  mock_outputs = {
    parameter_group_name = "mock-param-group"
  }
}

dependency "iam" {
  config_path = "../iam"

  mock_outputs = {
    enhanced_monitoring_role_arn = "arn:aws:iam::123456789012:role/mock"
  }
}

dependency "secrets_manager" {
  config_path = "../secrets-manager"

  mock_outputs = {
    master_secret_name = "mock-secret"
  }
}

# Retrieve database credentials from Secrets Manager
inputs = {
  environment    = local.account_vars.locals.account_name
  db_name        = local.region_vars.locals.db_name
  db_username    = "dbadmin"  # Must match secrets-manager configuration

  # IMPORTANT: Set password from Secrets Manager
  # Either:
  # 1. Retrieve manually: aws secretsmanager get-secret-value --secret-id prod/apotimarketplace/master
  # 2. Use data source in Terraform
  # 3. Set as environment variable: export TF_VAR_db_password=$(aws secretsmanager...)
  db_password    = get_env("TF_VAR_db_password", "CHANGE_ME_BEFORE_APPLY")

  engine                                = local.region_vars.locals.engine
  engine_version                        = local.region_vars.locals.engine_version
  instance_class                        = local.account_vars.locals.db_instance_class
  allocated_storage                     = 100
  max_allocated_storage                 = 1000
  multi_az                              = local.account_vars.locals.multi_az
  db_port                               = local.region_vars.locals.db_port
  db_subnet_group_name                  = dependency.vpc.outputs.database_subnet_group_name
  vpc_security_group_ids                = [dependency.security_groups.outputs.database_security_group_id]
  parameter_group_name                  = dependency.parameter_group.outputs.parameter_group_name
  kms_key_id                            = dependency.kms.outputs.rds_kms_key_arn
  backup_retention_period               = local.account_vars.locals.backup_retention_days
  preferred_backup_window               = local.account_vars.locals.preferred_backup_window
  preferred_maintenance_window          = local.account_vars.locals.preferred_maintenance_window
  deletion_protection                   = local.account_vars.locals.deletion_protection
  performance_insights_retention_period = local.account_vars.locals.performance_insights_retention_period
  enhanced_monitoring_interval          = local.account_vars.locals.enhanced_monitoring_interval
  monitoring_role_arn                   = dependency.iam.outputs.enhanced_monitoring_role_arn

  # CloudWatch Logs exports
  enabled_cloudwatch_logs_exports = local.region_vars.locals.engine == "postgres" ? [
    "postgresql",
    "upgrade"
  ] : [
    "error",
    "general",
    "slowquery"
  ]
}

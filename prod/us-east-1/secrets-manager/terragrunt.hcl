# Production Secrets Manager Configuration

include "root" {
  path = find_in_parent_folders()
}

locals {
  account_vars = read_terragrunt_config(find_in_parent_folders("account.hcl"))
  region_vars  = read_terragrunt_config(find_in_parent_folders("region.hcl"))
}

terraform {
  source = "../../../modules//secrets-manager"
}

dependency "kms" {
  config_path = "../kms"

  mock_outputs = {
    secrets_manager_kms_key_id = "mock-key-id"
  }
}

dependency "vpc" {
  config_path = "../vpc"

  mock_outputs = {
    application_subnet_ids = ["subnet-mock1", "subnet-mock2"]
  }
}

dependency "security_groups" {
  config_path = "../security-groups"

  mock_outputs = {
    lambda_rotation_security_group_id = "sg-mock"
  }
}

inputs = {
  environment                = local.account_vars.locals.account_name
  db_name                    = local.region_vars.locals.db_name
  db_username                = "dbadmin"  # Custom admin username (not default)
  kms_key_id                 = dependency.kms.outputs.secrets_manager_kms_key_id
  rotation_days              = local.account_vars.locals.secrets_rotation_days
  vpc_subnet_ids             = dependency.vpc.outputs.application_subnet_ids
  lambda_security_group_id   = dependency.security_groups.outputs.lambda_rotation_security_group_id
  rds_endpoint               = ""  # Will be set after RDS deployment
  rds_port                   = local.region_vars.locals.db_port
  engine                     = local.region_vars.locals.engine
}

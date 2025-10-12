# Production IAM Roles Configuration

include "root" {
  path = find_in_parent_folders()
}

locals {
  account_vars = read_terragrunt_config(find_in_parent_folders("account.hcl"))
  region_vars  = read_terragrunt_config(find_in_parent_folders("region.hcl"))
}

terraform {
  source = "../../../modules//iam-roles"
}

dependency "secrets_manager" {
  config_path = "../secrets-manager"
  skip_outputs = true  # Will be configured after secrets are created

  mock_outputs = {
    master_secret_arn = "arn:aws:secretsmanager:us-east-1:123456789012:secret:mock"
  }
}

inputs = {
  environment                  = local.account_vars.locals.account_name
  db_name                      = local.region_vars.locals.db_name
  rds_resource_id              = "*"  # Will be updated after RDS creation
  secrets_manager_secret_arn   = ""   # Optional, can be set after secrets manager deployment
}

# Common Terragrunt configuration for KMS module

locals {
  # Automatically load environment-level variables
  account_vars = read_terragrunt_config(find_in_parent_folders("account.hcl"))
  region_vars  = read_terragrunt_config(find_in_parent_folders("region.hcl"))

  # Extract the variables
  environment = local.account_vars.locals.account_name
  db_name     = local.region_vars.locals.db_name
}

terraform {
  source = "../../../modules//kms"
}

inputs = {
  environment = local.environment
  db_name     = local.db_name
}

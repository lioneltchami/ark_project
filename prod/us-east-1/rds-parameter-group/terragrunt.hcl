# Production RDS Parameter Group Configuration

include "root" {
  path = find_in_parent_folders()
}

locals {
  account_vars = read_terragrunt_config(find_in_parent_folders("account.hcl"))
  region_vars  = read_terragrunt_config(find_in_parent_folders("region.hcl"))
}

terraform {
  source = "../../../modules//rds-parameter-group"
}

inputs = {
  environment    = local.account_vars.locals.account_name
  engine         = local.region_vars.locals.engine
  engine_version = local.region_vars.locals.engine_version
  db_name        = local.region_vars.locals.db_name
}

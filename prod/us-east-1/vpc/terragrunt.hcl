# Production VPC Configuration

include "root" {
  path = find_in_parent_folders()
}

locals {
  account_vars = read_terragrunt_config(find_in_parent_folders("account.hcl"))
  region_vars  = read_terragrunt_config(find_in_parent_folders("region.hcl"))
}

terraform {
  source = "../../../modules//vpc"
}

inputs = {
  environment              = local.account_vars.locals.account_name
  vpc_cidr                 = local.region_vars.locals.vpc_cidr
  availability_zones       = local.region_vars.locals.availability_zones
  database_subnet_cidrs    = local.region_vars.locals.database_subnet_cidrs
  application_subnet_cidrs = local.region_vars.locals.application_subnet_cidrs
  db_port                  = local.region_vars.locals.db_port
}

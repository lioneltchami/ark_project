# Production Security Groups Configuration

include "root" {
  path = find_in_parent_folders()
}

locals {
  account_vars = read_terragrunt_config(find_in_parent_folders("account.hcl"))
  region_vars  = read_terragrunt_config(find_in_parent_folders("region.hcl"))
}

terraform {
  source = "../../../modules//security-groups"
}

dependency "vpc" {
  config_path = "../vpc"

  mock_outputs = {
    vpc_id   = "vpc-mock"
    vpc_cidr = "10.0.0.0/16"
  }
}

inputs = {
  environment = local.account_vars.locals.account_name
  vpc_id      = dependency.vpc.outputs.vpc_id
  vpc_cidr    = dependency.vpc.outputs.vpc_cidr
  db_port     = local.region_vars.locals.db_port
}

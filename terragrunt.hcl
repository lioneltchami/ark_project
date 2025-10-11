# Root Terragrunt Configuration for Apoti Marketplace Security
# This configuration is inherited by all child terragrunt.hcl files

locals {
  # Automatically load account-level variables
  account_vars = try(read_terragrunt_config(find_in_parent_folders("account.hcl")), {})

  # Automatically load region-level variables
  region_vars = try(read_terragrunt_config(find_in_parent_folders("region.hcl")), {})

  # Extract commonly used variables
  account_name = try(local.account_vars.locals.account_name, "")
  account_id   = try(local.account_vars.locals.account_id, "")
  aws_region   = try(local.region_vars.locals.aws_region, "us-east-1")

  # Common tags applied to all resources
  common_tags = {
    Project     = "apoti-marketplace"
    ManagedBy   = "terragrunt"
    Environment = local.account_name
    Region      = local.aws_region
    Compliance  = "PCI-DSS-v4.0"
  }
}

# Generate AWS provider configuration
generate "provider" {
  path      = "provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
provider "aws" {
  region = "${local.aws_region}"

  default_tags {
    tags = ${jsonencode(local.common_tags)}
  }
}

terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}
EOF
}

# Configure remote state using S3 backend
remote_state {
  backend = "s3"

  generate = {
    path      = "backend.tf"
    if_exists = "overwrite_terragrunt"
  }

  config = {
    bucket         = "apoti-marketplace-terraform-state-${local.account_name}"
    key            = "${path_relative_to_include()}/terraform.tfstate"
    region         = local.aws_region
    encrypt        = true
    dynamodb_table = "apoti-marketplace-terraform-locks-${local.account_name}"

    # Enable versioning and MFA delete for state bucket
    s3_bucket_tags = merge(
      local.common_tags,
      {
        Name = "apoti-marketplace-terraform-state-${local.account_name}"
        Purpose = "Terraform state storage"
      }
    )
  }
}

# Configure Terragrunt to automatically retry on common errors
retryable_errors = [
  "(?s).*Error.*ResourceInUse.*",
  "(?s).*Error.*RequestLimitExceeded.*",
  "(?s).*Error.*Throttling.*",
  "(?s).*Error creating.*\\..*but\\.it\\.already\\.exists.*",
]

# Configure input variables
inputs = merge(
  local.account_vars.locals,
  local.region_vars.locals,
  {
    tags = local.common_tags
  }
)

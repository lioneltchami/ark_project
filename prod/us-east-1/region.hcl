# Production - US East 1 Region Configuration

locals {
  aws_region = "us-east-1"

  # Availability zones for multi-AZ deployment
  availability_zones = ["us-east-1a", "us-east-1b", "us-east-1c"]

  # VPC CIDR configuration
  vpc_cidr = "10.0.0.0/16"

  # Database subnet CIDRs (private subnets)
  database_subnet_cidrs = [
    "10.0.10.0/24",  # us-east-1a
    "10.0.11.0/24",  # us-east-1b
    "10.0.12.0/24",  # us-east-1c
  ]

  # Application subnet CIDRs (private subnets)
  application_subnet_cidrs = [
    "10.0.20.0/24",  # us-east-1a
    "10.0.21.0/24",  # us-east-1b
    "10.0.22.0/24",  # us-east-1c
  ]

  # Database engine configuration
  engine         = "postgres"  # Options: postgres, mysql
  engine_version = "15.5"      # PostgreSQL 15.5 (update as needed)

  # Database naming
  db_name     = "apotimarketplace"
  db_port     = 5433  # Non-default port for security
}

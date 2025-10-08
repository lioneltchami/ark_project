# IAM Roles Module for RDS Access Control
# Implements least privilege access for API, Admin, and Read-Only tiers

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "db_name" {
  description = "Database name"
  type        = string
}

variable "rds_resource_id" {
  description = "RDS resource ID for IAM authentication"
  type        = string
  default     = "*"
}

variable "secrets_manager_secret_arn" {
  description = "ARN of the Secrets Manager secret"
  type        = string
  default     = ""
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}

# Data sources
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# ============================================================================
# Enhanced Monitoring Role for RDS
# ============================================================================

resource "aws_iam_role" "rds_enhanced_monitoring" {
  name = "${var.environment}-rds-enhanced-monitoring"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "monitoring.rds.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = merge(
    var.tags,
    {
      Name    = "${var.environment}-rds-enhanced-monitoring"
      Purpose = "RDS enhanced monitoring"
    }
  )
}

resource "aws_iam_role_policy_attachment" "rds_enhanced_monitoring" {
  role       = aws_iam_role.rds_enhanced_monitoring.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonRDSEnhancedMonitoringRole"
}

# ============================================================================
# API Tier Role - Read/Write access to database
# ============================================================================

resource "aws_iam_role" "api_tier" {
  name = "${var.environment}-${var.db_name}-api-tier"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      },
      {
        Effect = "Allow"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = merge(
    var.tags,
    {
      Name    = "${var.environment}-${var.db_name}-api-tier"
      Purpose = "API tier database access"
      Tier    = "API"
    }
  )
}

# Policy for API tier to access Secrets Manager
resource "aws_iam_role_policy" "api_tier_secrets_access" {
  name = "${var.environment}-${var.db_name}-api-secrets-access"
  role = aws_iam_role.api_tier.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowSecretsManagerAccess"
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret"
        ]
        Resource = var.secrets_manager_secret_arn != "" ? var.secrets_manager_secret_arn : "*"
        Condition = {
          StringEquals = {
            "secretsmanager:ResourceTag/Environment" = var.environment
          }
        }
      },
      {
        Sid    = "AllowKMSDecrypt"
        Effect = "Allow"
        Action = [
          "kms:Decrypt",
          "kms:DescribeKey"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "kms:ViaService" = "secretsmanager.${data.aws_region.current.name}.amazonaws.com"
          }
        }
      }
    ]
  })
}

# Policy for RDS IAM authentication (API tier)
resource "aws_iam_role_policy" "api_tier_rds_connect" {
  name = "${var.environment}-${var.db_name}-api-rds-connect"
  role = aws_iam_role.api_tier.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowRDSIAMConnect"
        Effect = "Allow"
        Action = [
          "rds-db:connect"
        ]
        Resource = "arn:aws:rds-db:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:dbuser:${var.rds_resource_id}/app_api_user"
      }
    ]
  })
}

# Instance profile for EC2 instances
resource "aws_iam_instance_profile" "api_tier" {
  name = "${var.environment}-${var.db_name}-api-tier"
  role = aws_iam_role.api_tier.name

  tags = merge(
    var.tags,
    {
      Name = "${var.environment}-${var.db_name}-api-tier"
    }
  )
}

# ============================================================================
# Admin Tier Role - Full administrative access
# ============================================================================

resource "aws_iam_role" "admin_tier" {
  name = "${var.environment}-${var.db_name}-admin-tier"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action = "sts:AssumeRole"
        Condition = {
          StringEquals = {
            "sts:ExternalId" = "${var.environment}-admin-access"
          }
          IpAddress = {
            "aws:SourceIp" = [
              # Add your organization's IP ranges here
              # "203.0.113.0/24"
            ]
          }
        }
      }
    ]
  })

  tags = merge(
    var.tags,
    {
      Name    = "${var.environment}-${var.db_name}-admin-tier"
      Purpose = "Admin database access"
      Tier    = "Admin"
    }
  )
}

resource "aws_iam_role_policy" "admin_tier_secrets_access" {
  name = "${var.environment}-${var.db_name}-admin-secrets-access"
  role = aws_iam_role.admin_tier.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowSecretsManagerFullAccess"
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret",
          "secretsmanager:PutSecretValue",
          "secretsmanager:UpdateSecret"
        ]
        Resource = var.secrets_manager_secret_arn != "" ? var.secrets_manager_secret_arn : "*"
      },
      {
        Sid    = "AllowKMSDecryptEncrypt"
        Effect = "Allow"
        Action = [
          "kms:Decrypt",
          "kms:DescribeKey",
          "kms:Encrypt"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "kms:ViaService" = "secretsmanager.${data.aws_region.current.name}.amazonaws.com"
          }
        }
      }
    ]
  })
}

resource "aws_iam_role_policy" "admin_tier_rds_connect" {
  name = "${var.environment}-${var.db_name}-admin-rds-connect"
  role = aws_iam_role.admin_tier.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowRDSIAMAdminConnect"
        Effect = "Allow"
        Action = [
          "rds-db:connect"
        ]
        Resource = "arn:aws:rds-db:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:dbuser:${var.rds_resource_id}/admin_user"
      }
    ]
  })
}

# ============================================================================
# Read-Only Tier Role - Analytics and reporting access
# ============================================================================

resource "aws_iam_role" "readonly_tier" {
  name = "${var.environment}-${var.db_name}-readonly-tier"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = [
            "ec2.amazonaws.com",
            "ecs-tasks.amazonaws.com",
            "lambda.amazonaws.com"
          ]
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = merge(
    var.tags,
    {
      Name    = "${var.environment}-${var.db_name}-readonly-tier"
      Purpose = "Read-only database access"
      Tier    = "ReadOnly"
    }
  )
}

resource "aws_iam_role_policy" "readonly_tier_secrets_access" {
  name = "${var.environment}-${var.db_name}-readonly-secrets-access"
  role = aws_iam_role.readonly_tier.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowSecretsManagerReadAccess"
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret"
        ]
        Resource = var.secrets_manager_secret_arn != "" ? var.secrets_manager_secret_arn : "*"
        Condition = {
          StringEquals = {
            "secretsmanager:ResourceTag/Environment" = var.environment
            "secretsmanager:ResourceTag/AccessLevel" = "readonly"
          }
        }
      },
      {
        Sid    = "AllowKMSDecrypt"
        Effect = "Allow"
        Action = [
          "kms:Decrypt",
          "kms:DescribeKey"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "kms:ViaService" = "secretsmanager.${data.aws_region.current.name}.amazonaws.com"
          }
        }
      }
    ]
  })
}

resource "aws_iam_role_policy" "readonly_tier_rds_connect" {
  name = "${var.environment}-${var.db_name}-readonly-rds-connect"
  role = aws_iam_role.readonly_tier.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowRDSIAMReadOnlyConnect"
        Effect = "Allow"
        Action = [
          "rds-db:connect"
        ]
        Resource = "arn:aws:rds-db:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:dbuser:${var.rds_resource_id}/readonly_user"
      }
    ]
  })
}

resource "aws_iam_instance_profile" "readonly_tier" {
  name = "${var.environment}-${var.db_name}-readonly-tier"
  role = aws_iam_role.readonly_tier.name

  tags = merge(
    var.tags,
    {
      Name = "${var.environment}-${var.db_name}-readonly-tier"
    }
  )
}

# ============================================================================
# Outputs
# ============================================================================

output "enhanced_monitoring_role_arn" {
  description = "ARN of the enhanced monitoring role"
  value       = aws_iam_role.rds_enhanced_monitoring.arn
}

output "api_tier_role_arn" {
  description = "ARN of the API tier role"
  value       = aws_iam_role.api_tier.arn
}

output "api_tier_role_name" {
  description = "Name of the API tier role"
  value       = aws_iam_role.api_tier.name
}

output "api_tier_instance_profile_arn" {
  description = "ARN of the API tier instance profile"
  value       = aws_iam_instance_profile.api_tier.arn
}

output "admin_tier_role_arn" {
  description = "ARN of the admin tier role"
  value       = aws_iam_role.admin_tier.arn
}

output "admin_tier_role_name" {
  description = "Name of the admin tier role"
  value       = aws_iam_role.admin_tier.name
}

output "readonly_tier_role_arn" {
  description = "ARN of the read-only tier role"
  value       = aws_iam_role.readonly_tier.arn
}

output "readonly_tier_role_name" {
  description = "Name of the read-only tier role"
  value       = aws_iam_role.readonly_tier.name
}

output "readonly_tier_instance_profile_arn" {
  description = "ARN of the read-only tier instance profile"
  value       = aws_iam_instance_profile.readonly_tier.arn
}

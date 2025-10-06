# KMS encryption keys for RDS
# Using customer-managed keys with automatic rotation enabled

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "db_name" {
  description = "Database name for key alias"
  type        = string
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}

# KMS key for RDS encryption at rest
resource "aws_kms_key" "rds" {
  description             = "KMS key for ${var.environment} RDS encryption - ${var.db_name}"
  deletion_window_in_days = 30
  enable_key_rotation     = true # Automatic rotation every 365 days

  # Key policy following least privilege principle
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "Allow RDS to use the key"
        Effect = "Allow"
        Principal = {
          Service = "rds.amazonaws.com"
        }
        Action = [
          "kms:Decrypt",
          "kms:GenerateDataKey",
          "kms:CreateGrant",
          "kms:DescribeKey"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "kms:ViaService" = "rds.${data.aws_region.current.name}.amazonaws.com"
          }
        }
      },
      {
        Sid    = "Allow CloudWatch Logs to use the key"
        Effect = "Allow"
        Principal = {
          Service = "logs.${data.aws_region.current.name}.amazonaws.com"
        }
        Action = [
          "kms:Decrypt",
          "kms:GenerateDataKey"
        ]
        Resource = "*"
      }
    ]
  })

  tags = merge(
    var.tags,
    {
      Name    = "${var.environment}-rds-${var.db_name}-kms"
      Purpose = "RDS encryption at rest"
    }
  )
}

# KMS key alias for easier reference
resource "aws_kms_alias" "rds" {
  name          = "alias/${var.environment}-rds-${var.db_name}"
  target_key_id = aws_kms_key.rds.key_id
}

# KMS key for Secrets Manager encryption
resource "aws_kms_key" "secrets_manager" {
  description             = "KMS key for ${var.environment} Secrets Manager encryption"
  deletion_window_in_days = 30
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "Allow Secrets Manager to use the key"
        Effect = "Allow"
        Principal = {
          Service = "secretsmanager.amazonaws.com"
        }
        Action = [
          "kms:Decrypt",
          "kms:GenerateDataKey",
          "kms:CreateGrant"
        ]
        Resource = "*"
      }
    ]
  })

  tags = merge(
    var.tags,
    {
      Name    = "${var.environment}-secrets-manager-kms"
      Purpose = "Secrets Manager encryption"
    }
  )
}

resource "aws_kms_alias" "secrets_manager" {
  name          = "alias/${var.environment}-secrets-manager"
  target_key_id = aws_kms_key.secrets_manager.key_id
}

# Data sources
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# Outputs
output "rds_kms_key_id" {
  description = "ID of the KMS key for RDS encryption"
  value       = aws_kms_key.rds.id
}

output "rds_kms_key_arn" {
  description = "ARN of the KMS key for RDS encryption"
  value       = aws_kms_key.rds.arn
}

output "secrets_manager_kms_key_id" {
  description = "ID of the KMS key for Secrets Manager encryption"
  value       = aws_kms_key.secrets_manager.id
}

output "secrets_manager_kms_key_arn" {
  description = "ARN of the KMS key for Secrets Manager encryption"
  value       = aws_kms_key.secrets_manager.arn
}

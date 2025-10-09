# Secrets Manager Module - Secure Credential Management with Automatic Rotation
# Implements automated credential rotation for RDS database

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "db_name" {
  description = "Database name"
  type        = string
}

variable "db_username" {
  description = "Database master username"
  type        = string
  default     = "dbadmin"
}

variable "kms_key_id" {
  description = "KMS key ID for encrypting secrets"
  type        = string
}

variable "rotation_days" {
  description = "Number of days between automatic secret rotations"
  type        = number
  default     = 7
}

variable "vpc_subnet_ids" {
  description = "Subnet IDs for Lambda rotation function"
  type        = list(string)
}

variable "lambda_security_group_id" {
  description = "Security group ID for Lambda rotation function"
  type        = string
}

variable "rds_endpoint" {
  description = "RDS instance endpoint (optional, can be set after RDS creation)"
  type        = string
  default     = ""
}

variable "rds_port" {
  description = "RDS instance port"
  type        = number
  default     = 5432
}

variable "engine" {
  description = "Database engine (postgres or mysql)"
  type        = string
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}

# ============================================================================
# Random Password Generation
# ============================================================================

resource "random_password" "master" {
  length  = 32
  special = true
  # Exclude characters that might cause issues in connection strings
  override_special = "!#$%&*()-_=+[]{}<>?"
}

resource "random_password" "api_user" {
  length  = 32
  special = true
  override_special = "!#$%&*()-_=+[]{}<>?"
}

resource "random_password" "readonly_user" {
  length  = 32
  special = true
  override_special = "!#$%&*()-_=+[]{}<>?"
}

# ============================================================================
# Secrets Manager - Master Credentials
# ============================================================================

resource "aws_secretsmanager_secret" "master" {
  name        = "${var.environment}/${var.db_name}/master"
  description = "Master credentials for ${var.environment} ${var.db_name} RDS instance"
  kms_key_id  = var.kms_key_id

  recovery_window_in_days = 30 # Compliance requirement

  tags = merge(
    var.tags,
    {
      Name        = "${var.environment}-${var.db_name}-master-credentials"
      Purpose     = "RDS master credentials"
      AccessLevel = "admin"
    }
  )
}

resource "aws_secretsmanager_secret_version" "master" {
  secret_id = aws_secretsmanager_secret.master.id
  secret_string = jsonencode({
    username = var.db_username
    password = random_password.master.result
    engine   = var.engine
    host     = var.rds_endpoint
    port     = var.rds_port
    dbname   = var.db_name
  })

  lifecycle {
    ignore_changes = [secret_string] # Prevent Terraform from overwriting rotated secrets
  }
}

# ============================================================================
# Secrets Manager - API User Credentials
# ============================================================================

resource "aws_secretsmanager_secret" "api_user" {
  name        = "${var.environment}/${var.db_name}/api-user"
  description = "API tier user credentials for ${var.environment} ${var.db_name}"
  kms_key_id  = var.kms_key_id

  recovery_window_in_days = 30

  tags = merge(
    var.tags,
    {
      Name        = "${var.environment}-${var.db_name}-api-credentials"
      Purpose     = "RDS API tier credentials"
      AccessLevel = "api"
    }
  )
}

resource "aws_secretsmanager_secret_version" "api_user" {
  secret_id = aws_secretsmanager_secret.api_user.id
  secret_string = jsonencode({
    username = "app_api_user"
    password = random_password.api_user.result
    engine   = var.engine
    host     = var.rds_endpoint
    port     = var.rds_port
    dbname   = var.db_name
  })

  lifecycle {
    ignore_changes = [secret_string]
  }
}

# ============================================================================
# Secrets Manager - Read-Only User Credentials
# ============================================================================

resource "aws_secretsmanager_secret" "readonly_user" {
  name        = "${var.environment}/${var.db_name}/readonly-user"
  description = "Read-only user credentials for ${var.environment} ${var.db_name}"
  kms_key_id  = var.kms_key_id

  recovery_window_in_days = 30

  tags = merge(
    var.tags,
    {
      Name        = "${var.environment}-${var.db_name}-readonly-credentials"
      Purpose     = "RDS read-only credentials"
      AccessLevel = "readonly"
    }
  )
}

resource "aws_secretsmanager_secret_version" "readonly_user" {
  secret_id = aws_secretsmanager_secret.readonly_user.id
  secret_string = jsonencode({
    username = "readonly_user"
    password = random_password.readonly_user.result
    engine   = var.engine
    host     = var.rds_endpoint
    port     = var.rds_port
    dbname   = var.db_name
  })

  lifecycle {
    ignore_changes = [secret_string]
  }
}

# ============================================================================
# Lambda Execution Role for Rotation
# ============================================================================

resource "aws_iam_role" "rotation_lambda" {
  name = "${var.environment}-${var.db_name}-rotation-lambda"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = merge(
    var.tags,
    {
      Name = "${var.environment}-${var.db_name}-rotation-lambda"
    }
  )
}

# Lambda execution policy
resource "aws_iam_role_policy" "rotation_lambda" {
  name = "${var.environment}-${var.db_name}-rotation-lambda"
  role = aws_iam_role.rotation_lambda.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:DescribeSecret",
          "secretsmanager:GetSecretValue",
          "secretsmanager:PutSecretValue",
          "secretsmanager:UpdateSecretVersionStage"
        ]
        Resource = [
          aws_secretsmanager_secret.master.arn,
          aws_secretsmanager_secret.api_user.arn,
          aws_secretsmanager_secret.readonly_user.arn
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetRandomPassword"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "kms:Decrypt",
          "kms:DescribeKey",
          "kms:GenerateDataKey"
        ]
        Resource = var.kms_key_id
      },
      {
        Effect = "Allow"
        Action = [
          "ec2:CreateNetworkInterface",
          "ec2:DeleteNetworkInterface",
          "ec2:DescribeNetworkInterfaces",
          "ec2:DetachNetworkInterface"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:*:*:*"
      }
    ]
  })
}

# ============================================================================
# Automatic Rotation Configuration
# NOTE: Rotation is configured but disabled by default
# Enable after RDS instance is created and rotation Lambda is deployed
# ============================================================================

# Rotation configuration for master credentials
resource "aws_secretsmanager_secret_rotation" "master" {
  count               = var.rds_endpoint != "" ? 1 : 0
  secret_id           = aws_secretsmanager_secret.master.id
  rotation_lambda_arn = aws_lambda_function.rotation[0].arn

  rotation_rules {
    automatically_after_days = var.rotation_days
  }

  depends_on = [aws_lambda_permission.rotation]
}

# Rotation configuration for API user
resource "aws_secretsmanager_secret_rotation" "api_user" {
  count               = var.rds_endpoint != "" ? 1 : 0
  secret_id           = aws_secretsmanager_secret.api_user.id
  rotation_lambda_arn = aws_lambda_function.rotation[0].arn

  rotation_rules {
    automatically_after_days = var.rotation_days
  }

  depends_on = [aws_lambda_permission.rotation]
}

# ============================================================================
# Lambda Function for Rotation (Placeholder)
# ============================================================================

# Lambda function for secret rotation
resource "aws_lambda_function" "rotation" {
  count         = var.rds_endpoint != "" ? 1 : 0
  filename      = "${path.module}/rotation_lambda.zip"
  function_name = "${var.environment}-${var.db_name}-rotation"
  role          = aws_iam_role.rotation_lambda.arn
  handler       = "lambda_function.lambda_handler"
  runtime       = "python3.11"
  timeout       = 30

  vpc_config {
    subnet_ids         = var.vpc_subnet_ids
    security_group_ids = [var.lambda_security_group_id]
  }

  environment {
    variables = {
      SECRETS_MANAGER_ENDPOINT = "https://secretsmanager.${data.aws_region.current.name}.amazonaws.com"
    }
  }

  tags = merge(
    var.tags,
    {
      Name = "${var.environment}-${var.db_name}-rotation"
    }
  )
}

# Lambda permission for Secrets Manager
resource "aws_lambda_permission" "rotation" {
  count         = var.rds_endpoint != "" ? 1 : 0
  statement_id  = "AllowSecretsManagerInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.rotation[0].function_name
  principal     = "secretsmanager.amazonaws.com"
}

# ============================================================================
# CloudWatch Log Group for Rotation Lambda
# ============================================================================

resource "aws_cloudwatch_log_group" "rotation_lambda" {
  count             = var.rds_endpoint != "" ? 1 : 0
  name              = "/aws/lambda/${var.environment}-${var.db_name}-rotation"
  retention_in_days = 30

  tags = merge(
    var.tags,
    {
      Name = "${var.environment}-${var.db_name}-rotation-logs"
    }
  )
}

# Data sources
data "aws_region" "current" {}

# ============================================================================
# Outputs
# ============================================================================

output "master_secret_arn" {
  description = "ARN of the master credentials secret"
  value       = aws_secretsmanager_secret.master.arn
}

output "api_user_secret_arn" {
  description = "ARN of the API user credentials secret"
  value       = aws_secretsmanager_secret.api_user.arn
}

output "readonly_user_secret_arn" {
  description = "ARN of the read-only user credentials secret"
  value       = aws_secretsmanager_secret.readonly_user.arn
}

output "master_secret_name" {
  description = "Name of the master credentials secret"
  value       = aws_secretsmanager_secret.master.name
}

output "api_user_secret_name" {
  description = "Name of the API user credentials secret"
  value       = aws_secretsmanager_secret.api_user.name
}

output "readonly_user_secret_name" {
  description = "Name of the read-only user credentials secret"
  value       = aws_secretsmanager_secret.readonly_user.name
}

output "rotation_lambda_role_arn" {
  description = "ARN of the rotation Lambda role"
  value       = aws_iam_role.rotation_lambda.arn
}

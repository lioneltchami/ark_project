# Security Groups Module - Least Privilege Network Access Control
# Implements defense-in-depth for database access

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "vpc_id" {
  description = "ID of the VPC"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block of the VPC"
  type        = string
}

variable "db_port" {
  description = "Database port number"
  type        = number
  default     = 5432
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}

# ============================================================================
# Application Security Group
# Source of traffic to the database
# ============================================================================

resource "aws_security_group" "application" {
  name        = "${var.environment}-application-sg"
  description = "Security group for application tier - source for database access"
  vpc_id      = var.vpc_id

  # Allow HTTPS inbound for API endpoints
  ingress {
    description = "HTTPS from internet"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"] # Restrict this based on your requirements
  }

  # Allow HTTP inbound (for load balancer health checks)
  ingress {
    description = "HTTP health checks"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  # Allow all outbound traffic
  egress {
    description = "Allow all outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(
    var.tags,
    {
      Name = "${var.environment}-application-sg"
      Tier = "application"
    }
  )

  lifecycle {
    create_before_destroy = true
  }
}

# ============================================================================
# Database Security Group - LEAST PRIVILEGE
# Only allows traffic from application security group
# ============================================================================

resource "aws_security_group" "database" {
  name        = "${var.environment}-database-sg"
  description = "Security group for RDS database - least privilege access"
  vpc_id      = var.vpc_id

  tags = merge(
    var.tags,
    {
      Name = "${var.environment}-database-sg"
      Tier = "database"
    }
  )

  lifecycle {
    create_before_destroy = true
  }
}

# Ingress rule: Allow database connections from application tier ONLY
resource "aws_security_group_rule" "database_ingress_from_app" {
  type                     = "ingress"
  description              = "PostgreSQL/MySQL from application tier"
  from_port                = var.db_port
  to_port                  = var.db_port
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.application.id
  security_group_id        = aws_security_group.database.id
}

# Ingress rule: Allow database connections from bastion (for admin access)
resource "aws_security_group_rule" "database_ingress_from_bastion" {
  type                     = "ingress"
  description              = "PostgreSQL/MySQL from bastion host"
  from_port                = var.db_port
  to_port                  = var.db_port
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.bastion.id
  security_group_id        = aws_security_group.database.id
}

# Egress rule: Allow minimal outbound (for Lambda functions, etc.)
resource "aws_security_group_rule" "database_egress" {
  type              = "egress"
  description       = "Allow outbound to VPC for Lambda rotation"
  from_port         = 0
  to_port           = 0
  protocol          = "-1"
  cidr_blocks       = [var.vpc_cidr]
  security_group_id = aws_security_group.database.id
}

# ============================================================================
# Bastion/Admin Access Security Group
# For administrative database access
# ============================================================================

resource "aws_security_group" "bastion" {
  name        = "${var.environment}-bastion-sg"
  description = "Security group for bastion host / Systems Manager access"
  vpc_id      = var.vpc_id

  # No ingress rules - access via AWS Systems Manager Session Manager only
  # This eliminates the need for SSH keys and public IPs

  egress {
    description = "Allow all outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(
    var.tags,
    {
      Name = "${var.environment}-bastion-sg"
      Tier = "management"
    }
  )

  lifecycle {
    create_before_destroy = true
  }
}

# ============================================================================
# Lambda Security Group (for Secrets Manager rotation)
# ============================================================================

resource "aws_security_group" "lambda_rotation" {
  name        = "${var.environment}-lambda-rotation-sg"
  description = "Security group for Lambda functions performing secrets rotation"
  vpc_id      = var.vpc_id

  egress {
    description = "Allow HTTPS to AWS services"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Allow database access for password rotation"
    from_port   = var.db_port
    to_port     = var.db_port
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  tags = merge(
    var.tags,
    {
      Name    = "${var.environment}-lambda-rotation-sg"
      Purpose = "Secrets Manager rotation"
    }
  )

  lifecycle {
    create_before_destroy = true
  }
}

# Allow Lambda to access database for rotation
resource "aws_security_group_rule" "database_ingress_from_lambda" {
  type                     = "ingress"
  description              = "Database access from Lambda rotation function"
  from_port                = var.db_port
  to_port                  = var.db_port
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.lambda_rotation.id
  security_group_id        = aws_security_group.database.id
}

# ============================================================================
# CloudWatch Alarms for Security Group Changes
# ============================================================================

# Note: These would typically be implemented in a monitoring module
# Including as reference for compliance requirements

# ============================================================================
# Outputs
# ============================================================================

output "application_security_group_id" {
  description = "ID of the application security group"
  value       = aws_security_group.application.id
}

output "database_security_group_id" {
  description = "ID of the database security group"
  value       = aws_security_group.database.id
}

output "bastion_security_group_id" {
  description = "ID of the bastion security group"
  value       = aws_security_group.bastion.id
}

output "lambda_rotation_security_group_id" {
  description = "ID of the Lambda rotation security group"
  value       = aws_security_group.lambda_rotation.id
}

output "application_security_group_name" {
  description = "Name of the application security group"
  value       = aws_security_group.application.name
}

output "database_security_group_name" {
  description = "Name of the database security group"
  value       = aws_security_group.database.name
}

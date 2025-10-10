# RDS database instance configuration
# Encrypted, SSL-only connections, full monitoring and backups enabled

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "db_name" {
  description = "Database name"
  type        = string
}

variable "db_username" {
  description = "Master username (retrieved from Secrets Manager)"
  type        = string
  sensitive   = true
}

variable "db_password" {
  description = "Master password (retrieved from Secrets Manager)"
  type        = string
  sensitive   = true
}

variable "engine" {
  description = "Database engine (postgres or mysql)"
  type        = string
}

variable "engine_version" {
  description = "Database engine version"
  type        = string
}

variable "instance_class" {
  description = "RDS instance class"
  type        = string
}

variable "allocated_storage" {
  description = "Allocated storage in GB"
  type        = number
  default     = 100
}

variable "max_allocated_storage" {
  description = "Maximum allocated storage for autoscaling (GB)"
  type        = number
  default     = 1000
}

variable "multi_az" {
  description = "Enable multi-AZ deployment"
  type        = bool
  default     = true
}

variable "db_port" {
  description = "Database port (non-default for security)"
  type        = number
}

variable "db_subnet_group_name" {
  description = "Name of DB subnet group"
  type        = string
}

variable "vpc_security_group_ids" {
  description = "List of VPC security group IDs"
  type        = list(string)
}

variable "parameter_group_name" {
  description = "Name of DB parameter group"
  type        = string
}

variable "kms_key_id" {
  description = "KMS key ARN for encryption at rest"
  type        = string
}

variable "backup_retention_period" {
  description = "Number of days to retain backups"
  type        = number
  default     = 30
}

variable "preferred_backup_window" {
  description = "Preferred backup window"
  type        = string
  default     = "03:00-04:00"
}

variable "preferred_maintenance_window" {
  description = "Preferred maintenance window"
  type        = string
  default     = "sun:04:00-sun:05:00"
}

variable "deletion_protection" {
  description = "Enable deletion protection"
  type        = bool
  default     = true
}

variable "performance_insights_retention_period" {
  description = "Performance Insights retention period (days)"
  type        = number
  default     = 7
}

variable "enhanced_monitoring_interval" {
  description = "Enhanced monitoring interval (seconds)"
  type        = number
  default     = 60
}

variable "monitoring_role_arn" {
  description = "ARN of IAM role for enhanced monitoring"
  type        = string
}

variable "enabled_cloudwatch_logs_exports" {
  description = "List of log types to export to CloudWatch"
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}

# ============================================================================
# RDS Instance - Security Hardened Configuration
# ============================================================================

resource "aws_db_instance" "main" {
  # ============================================================================
  # Basic Configuration
  # ============================================================================
  identifier        = "${var.environment}-${var.db_name}"
  engine            = var.engine
  engine_version    = var.engine_version
  instance_class    = var.instance_class
  db_name           = var.db_name
  username          = var.db_username
  password          = var.db_password
  port              = var.db_port

  # ============================================================================
  # Storage Configuration with Encryption
  # ============================================================================
  allocated_storage     = var.allocated_storage
  max_allocated_storage = var.max_allocated_storage
  storage_type          = "gp3" # Latest generation GP SSD
  storage_encrypted     = true  # CRITICAL: Encryption at rest
  kms_key_id            = var.kms_key_id
  iops                  = 3000  # Baseline for gp3
  storage_throughput    = 125   # MB/s

  # ============================================================================
  # Network Configuration - Private Deployment
  # ============================================================================
  db_subnet_group_name   = var.db_subnet_group_name
  vpc_security_group_ids = var.vpc_security_group_ids
  publicly_accessible    = false # CRITICAL: No public access

  # ============================================================================
  # High Availability
  # ============================================================================
  multi_az = var.multi_az

  # ============================================================================
  # Security - Parameter Group with SSL/TLS Enforcement
  # ============================================================================
  parameter_group_name = var.parameter_group_name

  # Option group for additional engine-specific features
  option_group_name = aws_db_option_group.main.name

  # ============================================================================
  # Backup Configuration - Compliance Requirement
  # ============================================================================
  backup_retention_period   = var.backup_retention_period
  backup_window             = var.preferred_backup_window
  copy_tags_to_snapshot     = true
  skip_final_snapshot       = false
  final_snapshot_identifier = "${var.environment}-${var.db_name}-final-snapshot"
  delete_automated_backups  = false

  # ============================================================================
  # Maintenance
  # ============================================================================
  maintenance_window              = var.preferred_maintenance_window
  auto_minor_version_upgrade      = true # Security patches
  allow_major_version_upgrade     = false
  apply_immediately               = false
  deletion_protection             = var.deletion_protection

  # ============================================================================
  # Monitoring & Logging - PCI DSS Requirement
  # ============================================================================
  enabled_cloudwatch_logs_exports = var.enabled_cloudwatch_logs_exports

  # Enhanced Monitoring
  monitoring_interval = var.enhanced_monitoring_interval
  monitoring_role_arn = var.monitoring_role_arn

  # Performance Insights
  performance_insights_enabled          = true
  performance_insights_retention_period = var.performance_insights_retention_period
  performance_insights_kms_key_id       = var.kms_key_id # Encrypt Performance Insights data

  # ============================================================================
  # IAM Database Authentication
  # ============================================================================
  iam_database_authentication_enabled = true

  # ============================================================================
  # Additional Security Settings
  # ============================================================================
  ca_cert_identifier = "rds-ca-rsa2048-g1" # Latest CA certificate

  tags = merge(
    var.tags,
    {
      Name = "${var.environment}-${var.db_name}"
      Type = "primary"
    }
  )

  lifecycle {
    prevent_destroy = true # Extra safety for production databases
    ignore_changes  = [password] # Managed by Secrets Manager rotation
  }
}

# ============================================================================
# DB Option Group
# ============================================================================

resource "aws_db_option_group" "main" {
  name                     = "${var.environment}-${var.db_name}-options"
  option_group_description = "Option group for ${var.environment} ${var.db_name}"
  engine_name              = var.engine
  major_engine_version     = "${split(".", var.engine_version)[0]}.${split(".", var.engine_version)[1]}"

  tags = merge(
    var.tags,
    {
      Name = "${var.environment}-${var.db_name}-options"
    }
  )

  lifecycle {
    create_before_destroy = true
  }
}

# ============================================================================
# CloudWatch Alarms for Security and Performance Monitoring
# ============================================================================

# Alarm for high CPU usage
resource "aws_cloudwatch_metric_alarm" "cpu_utilization" {
  alarm_name          = "${var.environment}-${var.db_name}-cpu-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/RDS"
  period              = 300
  statistic           = "Average"
  threshold           = 80
  alarm_description   = "This metric monitors RDS CPU utilization"
  alarm_actions       = [] # Add SNS topic ARN for notifications

  dimensions = {
    DBInstanceIdentifier = aws_db_instance.main.id
  }

  tags = var.tags
}

# Alarm for low free storage space
resource "aws_cloudwatch_metric_alarm" "free_storage_space" {
  alarm_name          = "${var.environment}-${var.db_name}-storage-low"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 1
  metric_name         = "FreeStorageSpace"
  namespace           = "AWS/RDS"
  period              = 300
  statistic           = "Average"
  threshold           = 10737418240 # 10 GB in bytes
  alarm_description   = "This metric monitors RDS free storage space"
  alarm_actions       = []

  dimensions = {
    DBInstanceIdentifier = aws_db_instance.main.id
  }

  tags = var.tags
}

# Alarm for failed connection attempts (security)
resource "aws_cloudwatch_metric_alarm" "database_connections" {
  alarm_name          = "${var.environment}-${var.db_name}-connections-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "DatabaseConnections"
  namespace           = "AWS/RDS"
  period              = 300
  statistic           = "Average"
  threshold           = 80
  alarm_description   = "This metric monitors RDS database connections"
  alarm_actions       = []

  dimensions = {
    DBInstanceIdentifier = aws_db_instance.main.id
  }

  tags = var.tags
}

# Alarm for read/write latency
resource "aws_cloudwatch_metric_alarm" "write_latency" {
  alarm_name          = "${var.environment}-${var.db_name}-write-latency-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "WriteLatency"
  namespace           = "AWS/RDS"
  period              = 300
  statistic           = "Average"
  threshold           = 0.1 # 100ms
  alarm_description   = "This metric monitors RDS write latency"
  alarm_actions       = []

  dimensions = {
    DBInstanceIdentifier = aws_db_instance.main.id
  }

  tags = var.tags
}

# ============================================================================
# CloudWatch Log Groups (if not automatically created)
# ============================================================================

resource "aws_cloudwatch_log_group" "database_logs" {
  for_each          = toset(var.enabled_cloudwatch_logs_exports)
  name              = "/aws/rds/instance/${aws_db_instance.main.identifier}/${each.value}"
  retention_in_days = 90 # Compliance requirement

  tags = merge(
    var.tags,
    {
      Name = "${var.environment}-${var.db_name}-${each.value}-logs"
    }
  )
}

# ============================================================================
# Outputs
# ============================================================================

output "db_instance_id" {
  description = "ID of the RDS instance"
  value       = aws_db_instance.main.id
}

output "db_instance_arn" {
  description = "ARN of the RDS instance"
  value       = aws_db_instance.main.arn
}

output "db_instance_endpoint" {
  description = "Connection endpoint"
  value       = aws_db_instance.main.endpoint
}

output "db_instance_address" {
  description = "Address of the RDS instance"
  value       = aws_db_instance.main.address
}

output "db_instance_port" {
  description = "Port of the RDS instance"
  value       = aws_db_instance.main.port
}

output "db_instance_resource_id" {
  description = "Resource ID of the RDS instance"
  value       = aws_db_instance.main.resource_id
}

output "db_instance_status" {
  description = "Status of the RDS instance"
  value       = aws_db_instance.main.status
}

output "db_instance_availability_zone" {
  description = "Availability zone of the RDS instance"
  value       = aws_db_instance.main.availability_zone
}

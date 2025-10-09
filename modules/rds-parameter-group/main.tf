# RDS Parameter Group Module - Security Hardening Configuration
# Implements database-level security controls for PostgreSQL and MySQL

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "engine" {
  description = "Database engine (postgres or mysql)"
  type        = string
  validation {
    condition     = contains(["postgres", "mysql"], var.engine)
    error_message = "Engine must be either 'postgres' or 'mysql'."
  }
}

variable "engine_version" {
  description = "Database engine version"
  type        = string
}

variable "db_name" {
  description = "Database name"
  type        = string
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}

# ============================================================================
# PostgreSQL Parameter Group - Security Hardened
# ============================================================================

resource "aws_db_parameter_group" "postgres" {
  count       = var.engine == "postgres" ? 1 : 0
  name        = "${var.environment}-${var.db_name}-postgres-params"
  family      = "postgres${split(".", var.engine_version)[0]}" # e.g., postgres15
  description = "Security-hardened parameter group for PostgreSQL ${var.engine_version}"

  # ============================================================================
  # SSL/TLS Configuration - ENFORCE ENCRYPTED CONNECTIONS
  # ============================================================================

  parameter {
    name  = "rds.force_ssl"
    value = "1" # CRITICAL: Force all connections to use SSL/TLS
  }

  parameter {
    name  = "ssl_min_protocol_version"
    value = "TLSv1.2" # Minimum TLS 1.2 - PCI DSS requirement
  }

  # ============================================================================
  # Logging Configuration - Enhanced Security Auditing
  # ============================================================================

  parameter {
    name  = "log_connections"
    value = "1" # Log all connection attempts
  }

  parameter {
    name  = "log_disconnections"
    value = "1" # Log all disconnections
  }

  parameter {
    name  = "log_checkpoints"
    value = "1" # Log checkpoint activity
  }

  parameter {
    name  = "log_lock_waits"
    value = "1" # Log lock waits for performance and security analysis
  }

  parameter {
    name  = "log_statement"
    value = "ddl" # Log all DDL statements (CREATE, ALTER, DROP)
  }

  parameter {
    name  = "log_min_duration_statement"
    value = "1000" # Log queries longer than 1 second
  }

  # ============================================================================
  # Authentication and Authorization
  # ============================================================================

  parameter {
    name  = "password_encryption"
    value = "scram-sha-256" # Strong password encryption (PostgreSQL 14+)
  }

  # ============================================================================
  # Statement Timeout - Prevent runaway queries
  # ============================================================================

  parameter {
    name  = "statement_timeout"
    value = "300000" # 5 minutes - adjust based on application needs
  }

  parameter {
    name  = "idle_in_transaction_session_timeout"
    value = "600000" # 10 minutes - prevent idle connections holding locks
  }

  # ============================================================================
  # Performance and Resource Management
  # ============================================================================

  parameter {
    name  = "shared_preload_libraries"
    value = "pg_stat_statements" # Enable query statistics
  }

  parameter {
    name  = "pg_stat_statements.track"
    value = "all" # Track all statements including nested
  }

  # ============================================================================
  # Additional Security Settings
  # ============================================================================

  parameter {
    name  = "log_hostname"
    value = "0" # Disable hostname logging for performance (use IP)
  }

  parameter {
    name  = "log_duration"
    value = "1" # Log duration of completed statements
  }

  tags = merge(
    var.tags,
    {
      Name   = "${var.environment}-${var.db_name}-postgres-params"
      Engine = "postgres"
    }
  )

  lifecycle {
    create_before_destroy = true
  }
}

# ============================================================================
# MySQL Parameter Group - Security Hardened
# ============================================================================

resource "aws_db_parameter_group" "mysql" {
  count       = var.engine == "mysql" ? 1 : 0
  name        = "${var.environment}-${var.db_name}-mysql-params"
  family      = "mysql${split(".", var.engine_version)[0]}.${split(".", var.engine_version)[1]}" # e.g., mysql8.0
  description = "Security-hardened parameter group for MySQL ${var.engine_version}"

  # ============================================================================
  # SSL/TLS Configuration - ENFORCE ENCRYPTED CONNECTIONS
  # ============================================================================

  parameter {
    name  = "require_secure_transport"
    value = "1" # CRITICAL: Force all connections to use SSL/TLS
  }

  parameter {
    name  = "tls_version"
    value = "TLSv1.2,TLSv1.3" # Only allow TLS 1.2 and 1.3
  }

  # ============================================================================
  # Logging Configuration - Enhanced Security Auditing
  # ============================================================================

  parameter {
    name  = "general_log"
    value = "0" # Disable general log in production (performance impact)
  }

  parameter {
    name  = "slow_query_log"
    value = "1" # Enable slow query log
  }

  parameter {
    name  = "long_query_time"
    value = "2" # Log queries taking longer than 2 seconds
  }

  parameter {
    name  = "log_queries_not_using_indexes"
    value = "1" # Log queries not using indexes
  }

  # Binary logging for point-in-time recovery
  parameter {
    name  = "binlog_format"
    value = "ROW" # Row-based replication (more secure)
  }

  # ============================================================================
  # Authentication and Password Policy
  # ============================================================================

  parameter {
    name  = "default_password_lifetime"
    value = "90" # Password expires after 90 days
  }

  # ============================================================================
  # Connection and Timeout Settings
  # ============================================================================

  parameter {
    name  = "max_connect_errors"
    value = "10" # Block hosts after 10 failed connections
  }

  parameter {
    name  = "connect_timeout"
    value = "10" # Connection timeout in seconds
  }

  parameter {
    name  = "interactive_timeout"
    value = "600" # 10 minutes for interactive connections
  }

  parameter {
    name  = "wait_timeout"
    value = "300" # 5 minutes for non-interactive connections
  }

  # ============================================================================
  # SQL Mode - Strict settings for data integrity
  # ============================================================================

  parameter {
    name  = "sql_mode"
    value = "TRADITIONAL,NO_AUTO_CREATE_USER,NO_ENGINE_SUBSTITUTION"
  }

  # ============================================================================
  # Performance Schema (for monitoring)
  # ============================================================================

  parameter {
    name  = "performance_schema"
    value = "1" # Enable Performance Schema
  }

  # ============================================================================
  # Character Set Configuration
  # ============================================================================

  parameter {
    name  = "character_set_server"
    value = "utf8mb4" # Full Unicode support
  }

  parameter {
    name  = "collation_server"
    value = "utf8mb4_unicode_ci"
  }

  # ============================================================================
  # Additional Security Settings
  # ============================================================================

  parameter {
    name  = "local_infile"
    value = "0" # Disable LOAD DATA LOCAL INFILE for security
  }

  tags = merge(
    var.tags,
    {
      Name   = "${var.environment}-${var.db_name}-mysql-params"
      Engine = "mysql"
    }
  )

  lifecycle {
    create_before_destroy = true
  }
}

# ============================================================================
# Outputs
# ============================================================================

output "parameter_group_name" {
  description = "Name of the parameter group"
  value       = var.engine == "postgres" ? aws_db_parameter_group.postgres[0].name : aws_db_parameter_group.mysql[0].name
}

output "parameter_group_id" {
  description = "ID of the parameter group"
  value       = var.engine == "postgres" ? aws_db_parameter_group.postgres[0].id : aws_db_parameter_group.mysql[0].id
}

output "parameter_group_arn" {
  description = "ARN of the parameter group"
  value       = var.engine == "postgres" ? aws_db_parameter_group.postgres[0].arn : aws_db_parameter_group.mysql[0].arn
}

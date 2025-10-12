# Production Account Configuration

locals {
  account_name = "prod"
  account_id   = "123456789012" # Replace with actual AWS account ID

  # Environment-specific settings
  environment = "production"

  # Security settings
  deletion_protection = true
  backup_retention_days = 30
  multi_az = true

  # Instance sizing
  db_instance_class = "db.r6g.xlarge"

  # Monitoring
  performance_insights_retention_period = 731 # 2 years for compliance
  enhanced_monitoring_interval = 60

  # Maintenance
  preferred_backup_window = "03:00-04:00"      # UTC
  preferred_maintenance_window = "sun:04:00-sun:05:00" # UTC

  # Secrets rotation
  secrets_rotation_days = 7
}

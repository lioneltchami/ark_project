# Deployment Guide - Apoti Marketplace Database Security Framework

## Overview

This guide provides step-by-step instructions for deploying the comprehensive database security infrastructure using Terragrunt.

---

## Prerequisites

### Required Tools

1. **Terragrunt** >= 0.55.0
   ```bash
   # macOS
   brew install terragrunt

   # Linux
   wget https://github.com/gruntwork-io/terragrunt/releases/download/v0.55.0/terragrunt_linux_amd64
   chmod +x terragrunt_linux_amd64
   sudo mv terragrunt_linux_amd64 /usr/local/bin/terragrunt

   # Windows
   choco install terragrunt
   ```

2. **Terraform** >= 1.6.0
   ```bash
   # macOS
   brew install terraform

   # Linux/Windows
   # Download from: https://www.terraform.io/downloads
   ```

3. **AWS CLI** >= 2.0
   ```bash
   # macOS
   brew install awscli

   # Linux/Windows
   # Follow: https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html
   ```

### AWS Account Setup

1. **Configure AWS Credentials**
   ```bash
   aws configure --profile apoti-prod
   # Enter Access Key ID
   # Enter Secret Access Key
   # Default region: us-east-1
   # Default output format: json
   ```

2. **Create S3 Backend Bucket** (One-time setup)
   ```bash
   aws s3 mb s3://apoti-marketplace-terraform-state-prod --region us-east-1
   aws s3api put-bucket-versioning \
     --bucket apoti-marketplace-terraform-state-prod \
     --versioning-configuration Status=Enabled
   aws s3api put-bucket-encryption \
     --bucket apoti-marketplace-terraform-state-prod \
     --server-side-encryption-configuration '{
       "Rules": [{
         "ApplyServerSideEncryptionByDefault": {
           "SSEAlgorithm": "AES256"
         }
       }]
     }'
   ```

3. **Create DynamoDB Lock Table**
   ```bash
   aws dynamodb create-table \
     --table-name apoti-marketplace-terraform-locks-prod \
     --attribute-definitions AttributeName=LockID,AttributeType=S \
     --key-schema AttributeName=LockID,KeyType=HASH \
     --billing-mode PAY_PER_REQUEST \
     --region us-east-1
   ```

### Required IAM Permissions

The deployment user/role needs the following AWS permissions:
- EC2: Full access (VPC, Security Groups, Subnets)
- RDS: Full access
- KMS: Full access
- Secrets Manager: Full access
- IAM: Create and manage roles and policies
- CloudWatch: Create log groups and alarms
- S3: Backend bucket access
- DynamoDB: Lock table access

---

## Configuration

### Step 1: Update Account Configuration

Edit `prod/account.hcl`:
```hcl
locals {
  account_name = "prod"
  account_id   = "YOUR_ACTUAL_AWS_ACCOUNT_ID"  # ← UPDATE THIS

  environment = "production"
  deletion_protection = true
  backup_retention_days = 30
  multi_az = true
  db_instance_class = "db.r6g.xlarge"  # Adjust based on requirements
  performance_insights_retention_period = 731
  enhanced_monitoring_interval = 60
  preferred_backup_window = "03:00-04:00"
  preferred_maintenance_window = "sun:04:00-sun:05:00"
  secrets_rotation_days = 7
}
```

### Step 2: Update Region Configuration

Edit `prod/us-east-1/region.hcl`:
```hcl
locals {
  aws_region = "us-east-1"
  availability_zones = ["us-east-1a", "us-east-1b", "us-east-1c"]

  # Adjust VPC CIDR if needed
  vpc_cidr = "10.0.0.0/16"

  database_subnet_cidrs = [
    "10.0.10.0/24",
    "10.0.11.0/24",
    "10.0.12.0/24",
  ]

  application_subnet_cidrs = [
    "10.0.20.0/24",
    "10.0.21.0/24",
    "10.0.22.0/24",
  ]

  # Database configuration
  engine         = "postgres"  # or "mysql"
  engine_version = "15.5"      # Update to latest version
  db_name        = "apotimarketplace"
  db_port        = 5433        # Non-default port for security
}
```

### Step 3: Update Root Terragrunt Configuration

Edit `terragrunt.hcl` to update the S3 bucket name if different:
```hcl
remote_state {
  backend = "s3"
  config = {
    bucket         = "apoti-marketplace-terraform-state-${local.account_name}"
    # ... rest of config
  }
}
```

---

## Deployment Order

### Important: Deploy in Correct Order

Due to dependencies, modules must be deployed in this specific order:

```
1. KMS (encryption keys)
2. VPC (network infrastructure)
3. Security Groups (access control)
4. IAM (roles and policies)
5. RDS Parameter Group (database configuration)
6. Secrets Manager (credential management)
7. RDS (database instance)
```

---

## Deployment Steps

### Option 1: Automated Deployment (Recommended for experienced users)

From the `prod/us-east-1` directory:

```bash
cd prod/us-east-1

# Plan all resources
terragrunt run-all plan

# Apply all resources (will respect dependencies)
terragrunt run-all apply
```

**Note**: This will deploy all resources. Review the plan carefully before applying.

---

### Option 2: Step-by-Step Deployment (Recommended for first deployment)

#### 1. Deploy KMS Keys

```bash
cd prod/us-east-1/kms

# Initialize
terragrunt init

# Review plan
terragrunt plan

# Apply
terragrunt apply

# Note the outputs
terragrunt output
```

**Expected Outputs**:
- `rds_kms_key_id`
- `rds_kms_key_arn`
- `secrets_manager_kms_key_id`
- `secrets_manager_kms_key_arn`

---

#### 2. Deploy VPC and Network Infrastructure

```bash
cd ../vpc

terragrunt init
terragrunt plan
terragrunt apply

# Verify outputs
terragrunt output
```

**Expected Outputs**:
- `vpc_id`
- `database_subnet_ids`
- `application_subnet_ids`
- `database_subnet_group_name`

---

#### 3. Deploy Security Groups

```bash
cd ../security-groups

terragrunt init
terragrunt plan
terragrunt apply

terragrunt output
```

**Expected Outputs**:
- `application_security_group_id`
- `database_security_group_id`
- `bastion_security_group_id`
- `lambda_rotation_security_group_id`

---

#### 4. Deploy IAM Roles

```bash
cd ../iam

terragrunt init
terragrunt plan
terragrunt apply

terragrunt output
```

**Expected Outputs**:
- `enhanced_monitoring_role_arn`
- `api_tier_role_arn`
- `admin_tier_role_arn`
- `readonly_tier_role_arn`

---

#### 5. Deploy RDS Parameter Group

```bash
cd ../rds-parameter-group

terragrunt init
terragrunt plan
terragrunt apply

terragrunt output
```

**Expected Outputs**:
- `parameter_group_name`

---

#### 6. Deploy Secrets Manager

```bash
cd ../secrets-manager

terragrunt init
terragrunt plan
terragrunt apply

terragrunt output
```

**Expected Outputs**:
- `master_secret_arn`
- `api_user_secret_arn`
- `readonly_user_secret_arn`

**Important**: Retrieve the master password for RDS deployment:

```bash
aws secretsmanager get-secret-value \
  --secret-id prod/apotimarketplace/master \
  --query SecretString \
  --output text | jq -r '.password'
```

---

#### 7. Deploy RDS Instance

**This is the main database deployment. Review carefully!**

```bash
cd ../rds

terragrunt init
terragrunt plan

# Review the plan thoroughly
# Check:
# - Instance class (cost implications)
# - Multi-AZ settings
# - Backup retention
# - Encryption enabled
# - Deletion protection

terragrunt apply

# Wait for RDS instance creation (10-15 minutes)

terragrunt output
```

**Expected Outputs**:
- `db_instance_endpoint`
- `db_instance_address`
- `db_instance_port`
- `db_instance_id`

---

## Post-Deployment Steps

### 1. Verify Database Connectivity

```bash
# Get database endpoint
DB_ENDPOINT=$(cd prod/us-east-1/rds && terragrunt output -raw db_instance_address)
DB_PORT=$(cd prod/us-east-1/rds && terragrunt output -raw db_instance_port)

# Get credentials from Secrets Manager
aws secretsmanager get-secret-value \
  --secret-id prod/apotimarketplace/master \
  --query SecretString \
  --output text > /tmp/db_creds.json

DB_USER=$(cat /tmp/db_creds.json | jq -r '.username')
DB_PASS=$(cat /tmp/db_creds.json | jq -r '.password')

# Test connection (from bastion or authorized instance)
psql "host=$DB_ENDPOINT port=$DB_PORT dbname=apotimarketplace user=$DB_USER sslmode=require"
```

### 2. Create Application Users

```sql
-- Connect as master user
-- Create API tier user
CREATE USER app_api_user WITH PASSWORD 'CHANGE_ME';
GRANT CONNECT ON DATABASE apotimarketplace TO app_api_user;
GRANT USAGE ON SCHEMA public TO app_api_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO app_api_user;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO app_api_user;

-- Create read-only user
CREATE USER readonly_user WITH PASSWORD 'CHANGE_ME';
GRANT CONNECT ON DATABASE apotimarketplace TO readonly_user;
GRANT USAGE ON SCHEMA public TO readonly_user;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO readonly_user;

-- Enable IAM authentication (optional)
-- Requires IAM database authentication enabled on RDS instance
```

### 3. Update Secrets Manager with Application User Credentials

```bash
# Update API user secret
aws secretsmanager put-secret-value \
  --secret-id prod/apotimarketplace/api-user \
  --secret-string '{
    "username":"app_api_user",
    "password":"ACTUAL_PASSWORD",
    "engine":"postgres",
    "host":"'$DB_ENDPOINT'",
    "port":'$DB_PORT',
    "dbname":"apotimarketplace"
  }'

# Update readonly user secret
aws secretsmanager put-secret-value \
  --secret-id prod/apotimarketplace/readonly-user \
  --secret-string '{
    "username":"readonly_user",
    "password":"ACTUAL_PASSWORD",
    "engine":"postgres",
    "host":"'$DB_ENDPOINT'",
    "port":'$DB_PORT',
    "dbname":"apotimarketplace"
  }'
```

### 4. Enable Secrets Rotation

Currently, secrets rotation is disabled until Lambda rotation function is deployed.

**To enable**:
1. Download AWS rotation Lambda template from: https://github.com/aws-samples/aws-secrets-manager-rotation-lambdas
2. Choose the appropriate template (PostgreSQL or MySQL)
3. Package as `rotation_lambda.zip`
4. Place in `modules/secrets-manager/`
5. Re-apply secrets-manager module

### 5. Configure Monitoring and Alerts

```bash
# Create SNS topic for alerts
aws sns create-topic --name apoti-prod-database-alerts --region us-east-1

# Subscribe email
aws sns subscribe \
  --topic-arn arn:aws:sns:us-east-1:ACCOUNT_ID:apoti-prod-database-alerts \
  --protocol email \
  --notification-endpoint ops@apoti.com

# Update CloudWatch alarms to use SNS topic
# Edit modules/rds/main.tf and add SNS topic ARN to alarm_actions
```

### 6. Enable AWS Config Rules

```bash
# Enable AWS Config (if not already enabled)
aws configservice put-configuration-recorder \
  --configuration-recorder name=default,roleARN=arn:aws:iam::ACCOUNT_ID:role/aws-service-role/config.amazonaws.com/AWSServiceRoleForConfig \
  --recording-group allSupported=true,includeGlobalResources=true

# Enable required rules
aws configservice put-config-rule --config-rule file://config-rules/rds-storage-encrypted.json
aws configservice put-config-rule --config-rule file://config-rules/rds-instance-public-access-check.json
aws configservice put-config-rule --config-rule file://config-rules/rds-snapshots-encrypted.json
```

### 7. Test SSL/TLS Enforcement

```bash
# This should FAIL (no SSL)
psql "host=$DB_ENDPOINT port=$DB_PORT dbname=apotimarketplace user=$DB_USER sslmode=disable"

# This should SUCCEED
psql "host=$DB_ENDPOINT port=$DB_PORT dbname=apotimarketplace user=$DB_USER sslmode=require"
```

---

## Validation Checklist

After deployment, verify:

- [ ] RDS instance is in private subnet (no public IP)
- [ ] Encryption at rest enabled
- [ ] SSL/TLS enforced
- [ ] Multi-AZ enabled (production)
- [ ] Automated backups configured
- [ ] Enhanced monitoring active
- [ ] Performance Insights enabled
- [ ] CloudWatch Logs exporting
- [ ] Security groups restrict access
- [ ] IAM roles created
- [ ] Secrets Manager storing credentials
- [ ] Parameter group attached
- [ ] Deletion protection enabled (production)
- [ ] Tags applied correctly

---

## Troubleshooting

### Issue: "Error creating DB Instance: InvalidParameterCombination"

**Solution**: Check that:
- KMS key exists and is in the same region
- Subnet group has subnets in at least 2 AZs
- Engine version is supported
- Instance class is available in your region

### Issue: "Access Denied" when creating resources

**Solution**:
- Verify IAM permissions
- Check if SCP (Service Control Policy) is blocking
- Ensure account limits not exceeded

### Issue: Can't connect to database

**Solution**:
- Verify you're connecting from allowed security group
- Check NACL rules
- Verify SSL/TLS mode
- Confirm credentials from Secrets Manager

### Issue: Terragrunt dependency errors

**Solution**:
- Deploy modules in correct order
- Run `terragrunt plan` to see dependency graph
- Use `terragrunt run-all plan` to see all dependencies

---

## Updating Infrastructure

### Making Changes

1. Update configuration in appropriate `.hcl` file
2. Run `terragrunt plan` to preview changes
3. Review plan carefully
4. Run `terragrunt apply` to apply changes

### Example: Changing Instance Class

```bash
# Edit prod/account.hcl
# Change: db_instance_class = "db.r6g.2xlarge"

cd prod/us-east-1/rds
terragrunt plan
# Review that only instance class changes
terragrunt apply
# RDS will reboot during change
```

---

## Disaster Recovery

### Creating Manual Snapshot

```bash
aws rds create-db-snapshot \
  --db-instance-identifier prod-apotimarketplace \
  --db-snapshot-identifier prod-apotimarketplace-manual-$(date +%Y%m%d-%H%M%S)
```

### Restoring from Snapshot

```bash
aws rds restore-db-instance-from-db-snapshot \
  --db-instance-identifier prod-apotimarketplace-restored \
  --db-snapshot-identifier prod-apotimarketplace-snapshot-20251020 \
  --db-subnet-group-name prod-db-subnet-group \
  --vpc-security-group-ids sg-xxxxx
```

---

## Destroying Infrastructure

**WARNING**: This will delete all resources. Use with extreme caution!

```bash
# Disable deletion protection first
cd prod/us-east-1/rds
terragrunt apply -var="deletion_protection=false"

# Destroy in reverse order
cd prod/us-east-1

# Option 1: Destroy specific module
cd rds && terragrunt destroy
cd ../secrets-manager && terragrunt destroy
# ... continue in reverse order

# Option 2: Destroy all (DANGEROUS!)
terragrunt run-all destroy
```

---

## Cost Optimization

### Estimated Monthly Costs (Production)

| Resource | Configuration | Monthly Cost (USD) |
|----------|--------------|-------------------|
| RDS (db.r6g.xlarge, Multi-AZ) | PostgreSQL | ~$600 |
| Storage (100 GB GP3) | Multi-AZ | ~$46 |
| Backups (30 days, ~100 GB) | | ~$10 |
| Enhanced Monitoring | 60-sec interval | ~$3.50 |
| Performance Insights (731 days) | | ~$23 |
| KMS | 2 keys | ~$2 |
| Secrets Manager | 3 secrets | ~$1.20 |
| CloudWatch Logs (~10 GB) | | ~$5 |
| VPC (endpoints, flow logs) | | ~$15 |
| **TOTAL** | | **~$705/month** |

### Cost Reduction Tips

**Development/Staging**:
- Use single-AZ deployment
- Smaller instance class (db.t4g.medium)
- Shorter backup retention (7 days)
- Reduce Performance Insights retention
- Disable enhanced monitoring or use 5-min interval

---

## Support

For issues or questions:
- Internal: #infrastructure-support Slack channel
- Email: infrastructure@apoti.com
- On-call: See PENETRATION_TESTING_PLAN.md Appendix A

---

## Additional Resources

- [AWS RDS Documentation](https://docs.aws.amazon.com/rds/)
- [Terragrunt Documentation](https://terragrunt.gruntwork.io/)
- [PCI DSS v4.0 on AWS](https://d1.awsstatic.com/whitepapers/compliance/pci-dss-compliance-on-aws-v4-102023.pdf)
- [AWS Well-Architected Framework](https://aws.amazon.com/architecture/well-architected/)

---

**Last Updated**: 2025-10-20
**Version**: 1.0

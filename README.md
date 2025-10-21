# Apoti Marketplace - Database Security Framework

## Overview

This repo contains the database security infrastructure for Apoti Marketplace. It's production-ready and built with PCI DSS v4.0 compliance in mind. Everything is managed through Terragrunt and Terraform to keep things consistent and repeatable.

## What's Included

### Security Features

**Encryption**
- Data encrypted at rest using KMS with customer-managed keys that rotate automatically every year
- All data in transit uses TLS 1.2 or higher
- SSL certificate validation enforced

**Network Security**
- Database runs in private subnets with no internet access
- Security groups configured with least privilege (only what's needed, nothing more)
- Network ACLs provide an extra layer of defense
- Multi-AZ subnet groups for redundancy

**Access Control**
- Separate IAM roles for API tier, admin access, and read-only operations
- Secrets Manager handles credentials with automatic rotation
- No default usernames like "postgres" or "admin" - we use custom names
- IAM database authentication supported

**Monitoring & Compliance**
- Built with PCI DSS v4.0 requirements in mind
- CloudWatch Logs for all database activity
- Performance Insights enabled for query analysis
- Enhanced monitoring with detailed metrics

**Database Security**
- Hardened parameter groups (no weak ciphers, TLS enforced, etc.)
- Automated encrypted backups with configurable retention
- Multi-AZ deployment for production environments

## Folder Structure

```
apoti-marketplace-security/
├── README.md                          # This file
├── QUICK_START.md                     # Fast deployment guide
├── DEPLOYMENT_GUIDE.md                # Complete deployment and troubleshooting
├── SECURITY_CHECKLIST.md             # PCI DSS compliance checklist
├── deploy.sh                          # Automated deployment script
├── terragrunt.hcl                    # Root Terragrunt configuration
├── _envcommon/                       # Shared environment configurations
│   └── kms.hcl
├── modules/                          # Terraform modules
│   ├── kms/
│   ├── vpc/
│   ├── security-groups/
│   ├── iam-roles/
│   ├── secrets-manager/
│   ├── rds-parameter-group/
│   └── rds/
├── prod/                            # Production environment
│   ├── account.hcl
│   └── us-east-1/
│       ├── region.hcl
│       ├── kms/
│       ├── vpc/
│       ├── security-groups/
│       ├── iam/
│       ├── secrets-manager/
│       ├── rds-parameter-group/
│       └── rds/
├── stage/                           # Staging environment
│   ├── account.hcl
│   └── us-east-1/
└── dev/                             # Development environment
    ├── account.hcl
    └── us-east-1/
```

## Prerequisites

- Terragrunt >= 0.55.0
- Terraform >= 1.6.0
- AWS CLI configured with appropriate credentials
- Sufficient IAM permissions to create resources

## Deployment Instructions

### 1. Initial Setup

```bash
# Clone the repository
cd apoti-marketplace-security

# Review and update environment-specific variables
# Edit prod/account.hcl, prod/us-east-1/region.hcl
```

### 2. Deploy Infrastructure (Production Example)

```bash
# Deploy in order (dependencies managed automatically by Terragrunt)
cd prod/us-east-1

# Deploy KMS keys first
cd kms && terragrunt apply

# Deploy VPC and networking
cd ../vpc && terragrunt apply

# Deploy security groups
cd ../security-groups && terragrunt apply

# Deploy IAM roles
cd ../iam && terragrunt apply

# Deploy Secrets Manager with rotation
cd ../secrets-manager && terragrunt apply

# Deploy RDS parameter group
cd ../rds-parameter-group && terragrunt apply

# Deploy RDS database
cd ../rds && terragrunt apply
```

### 3. Deploy All at Once

```bash
# From the environment directory
cd prod/us-east-1
terragrunt run-all apply
```

## Environment-Specific Configuration

### Production (prod)
- Multi-AZ enabled
- Automated backups: 30 days retention
- Deletion protection: enabled
- Enhanced monitoring: 60-second intervals
- Database instance class: db.r6g.xlarge (adjust as needed)

### Staging (stage)
- Single-AZ deployment
- Automated backups: 7 days retention
- Deletion protection: disabled
- Enhanced monitoring: 60-second intervals

### Development (dev)
- Single-AZ deployment
- Automated backups: 1 day retention
- Deletion protection: disabled
- Smaller instance class for cost optimization

## Security Best Practices

### 1. Credential Management
- Never commit credentials to version control
- Use AWS Secrets Manager for all database credentials
- Enable automatic rotation (default: 7 days)
- Use IAM database authentication where possible

### 2. Network Access
- Database is only accessible from application security group
- No public access enabled
- Use VPN or AWS Systems Manager Session Manager for admin access
- Implement AWS PrivateLink for third-party integrations

### 3. Encryption
- All data encrypted at rest using KMS
- TLS 1.2+ enforced for all connections
- Verify SSL connections using certificate validation
- Download RDS CA certificates: https://truststore.pki.rds.amazonaws.com/global/global-bundle.pem

### 4. Monitoring & Alerting
- CloudWatch alarms for:
  - Failed connection attempts
  - High CPU/memory usage
  - Storage space
  - Replication lag (if using read replicas)
- Enable AWS Config rules for compliance monitoring
- Review CloudTrail logs regularly

### 5. Backup & Recovery
- Automated backups enabled
- Backup retention period based on compliance requirements
- Regular testing of backup restoration
- Snapshots encrypted with same KMS key

## Compliance

### PCI DSS v4.0
This infrastructure implements the following PCI DSS controls:
- Requirement 3: Protect stored cardholder data (encryption at rest)
- Requirement 4: Encrypt transmission of cardholder data (TLS 1.2+)
- Requirement 7: Restrict access to cardholder data (IAM roles, security groups)
- Requirement 8: Identify and authenticate access (Secrets Manager, IAM)
- Requirement 10: Log and monitor all access (CloudWatch, CloudTrail)

See SECURITY_CHECKLIST.md for complete compliance documentation.

## Maintenance

### Regular Tasks
- Review and rotate credentials monthly
- Update RDS engine version during maintenance windows
- Review and audit IAM policies quarterly
- Update security group rules as needed
- Review CloudWatch logs and metrics weekly

### Updates
```bash
# Update a specific module
cd prod/us-east-1/rds
terragrunt plan
terragrunt apply

# Update all resources
terragrunt run-all plan
terragrunt run-all apply
```

## Troubleshooting

### Connection Issues
1. Verify security group rules allow traffic from application
2. Check that SSL/TLS is properly configured on client
3. Verify credentials in Secrets Manager
4. Check CloudWatch logs for connection errors

### Performance Issues
1. Review Performance Insights dashboard
2. Check parameter group settings
3. Review slow query logs
4. Consider read replicas for read-heavy workloads

## Support & Documentation

- [AWS RDS Documentation](https://docs.aws.amazon.com/rds/)
- [Terragrunt Documentation](https://terragrunt.gruntwork.io/)
- [PCI DSS v4.0 on AWS](https://d1.awsstatic.com/whitepapers/compliance/pci-dss-compliance-on-aws-v4-102023.pdf)

## License

Proprietary - Apoti Marketplace Internal Use Only

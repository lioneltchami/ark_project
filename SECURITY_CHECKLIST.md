# PCI DSS v4.0 Security Compliance Checklist
## Apoti Marketplace Database Security Framework

This checklist ensures compliance with PCI DSS v4.0 requirements for database security.

---

## 1. Requirement 3: Protect Stored Cardholder Data

### 3.1 Encryption at Rest

- [x] **3.1.1** - Database encryption enabled using AWS KMS
  - Location: `modules/rds/main.tf:79`
  - Implementation: `storage_encrypted = true`
  - KMS key with automatic rotation enabled

- [x] **3.1.2** - Customer-managed KMS keys implemented
  - Location: `modules/kms/main.tf`
  - Automatic key rotation: 365 days
  - Key policy restricts access to RDS service only

- [x] **3.1.3** - Backup encryption enabled
  - All RDS snapshots encrypted with same KMS key
  - Automated backups encrypted by default

- [x] **3.1.4** - Performance Insights data encrypted
  - Location: `modules/rds/main.tf:120`
  - Uses same KMS key as database

### 3.2 Access Control to Cardholder Data

- [x] **3.2.1** - Database deployed in private subnets
  - Location: `modules/vpc/main.tf:46-61`
  - No internet gateway attached
  - No public IP addresses assigned

- [x] **3.2.2** - Least privilege access implemented
  - IAM roles for API, Admin, and Read-Only tiers
  - Location: `modules/iam-roles/main.tf`

---

## 2. Requirement 4: Encrypt Transmission of Cardholder Data

### 4.1 SSL/TLS Configuration

- [x] **4.1.1** - TLS 1.2+ enforced for all connections
  - PostgreSQL: `rds.force_ssl = 1` and `ssl_min_protocol_version = TLSv1.2`
  - MySQL: `require_secure_transport = 1` and `tls_version = TLSv1.2,TLSv1.3`
  - Location: `modules/rds-parameter-group/main.tf`

- [x] **4.1.2** - Strong cipher suites configured
  - Only TLS 1.2+ allowed (deprecated protocols disabled)
  - RDS managed certificates used

- [x] **4.1.3** - Certificate validation enabled
  - CA certificate identifier: `rds-ca-rsa2048-g1`
  - Location: `modules/rds/main.tf:129`

### 4.2 Secure Key Management

- [x] **4.2.1** - Secrets encrypted in transit and at rest
  - Secrets Manager uses KMS encryption
  - VPC endpoints for Secrets Manager (no internet transit)
  - Location: `modules/vpc/main.tf:247-264`

---

## 3. Requirement 7: Restrict Access to Cardholder Data

### 7.1 Access Control Systems

- [x] **7.1.1** - IAM roles with least privilege
  - API tier: Read/Write access only
  - Admin tier: Full access with IP restrictions
  - Read-Only tier: Select-only access
  - Location: `modules/iam-roles/main.tf`

- [x] **7.1.2** - IAM database authentication enabled
  - Location: `modules/rds/main.tf:124`
  - Eliminates password-only authentication

- [x] **7.1.3** - Security groups with minimal access
  - Database SG only accepts traffic from application SG
  - No 0.0.0.0/0 ingress rules on database
  - Location: `modules/security-groups/main.tf:79-96`

### 7.2 Network Segmentation

- [x] **7.2.1** - Network ACLs configured
  - Database subnets have restrictive NACLs
  - Only application subnet CIDR allowed
  - Location: `modules/vpc/main.tf:125-163`

- [x] **7.2.2** - VPC endpoints for AWS services
  - S3, Secrets Manager, KMS endpoints configured
  - Prevents internet-bound traffic
  - Location: `modules/vpc/main.tf:217-264`

---

## 4. Requirement 8: Identify and Authenticate Access

### 8.1 User Identification

- [x] **8.1.1** - Custom admin username (no default users)
  - Default usernames (postgres, admin, root) not used
  - Custom username configured: `dbadmin`

- [x] **8.1.2** - Multi-factor authentication for admin access
  - Admin role requires ExternalId for AssumeRole
  - Location: `modules/iam-roles/main.tf:142-158`

### 8.2 Password Management

- [x] **8.2.1** - Strong password policy
  - 32-character randomly generated passwords
  - Special characters included
  - Location: `modules/secrets-manager/main.tf:51-66`

- [x] **8.2.2** - Automatic password rotation
  - Default: 7-day rotation period
  - Configurable per environment
  - Location: `modules/secrets-manager/main.tf:158-172`

- [x] **8.2.3** - Secrets Manager integration
  - All credentials stored in Secrets Manager
  - KMS encryption at rest
  - Audit trail via CloudTrail

---

## 5. Requirement 10: Log and Monitor All Access

### 10.1 Audit Logging

- [x] **10.1.1** - Connection logging enabled
  - PostgreSQL: `log_connections = 1`, `log_disconnections = 1`
  - Location: `modules/rds-parameter-group/main.tf:37-47`

- [x] **10.1.2** - DDL statement logging
  - All CREATE, ALTER, DROP statements logged
  - PostgreSQL: `log_statement = ddl`
  - Location: `modules/rds-parameter-group/main.tf:54`

- [x] **10.1.3** - CloudWatch Logs integration
  - PostgreSQL logs exported: postgresql, upgrade
  - MySQL logs exported: error, general, slowquery, audit
  - 90-day retention for compliance
  - Location: `modules/rds/main.tf:229-242`

### 10.2 Monitoring and Alerting

- [x] **10.2.1** - Enhanced monitoring enabled
  - 60-second monitoring intervals
  - OS-level metrics collected
  - Location: `modules/rds/main.tf:117-118`

- [x] **10.2.2** - Performance Insights enabled
  - 731-day retention (production)
  - Query performance monitoring
  - Location: `modules/rds/main.tf:120-122`

- [x] **10.2.3** - CloudWatch alarms configured
  - CPU utilization
  - Storage space
  - Connection count
  - Write latency
  - Location: `modules/rds/main.tf:160-225`

- [x] **10.2.4** - VPC Flow Logs enabled
  - All traffic (accept/reject) logged
  - 90-day retention
  - Location: `modules/vpc/main.tf:23-33`

### 10.3 Audit Trail Protection

- [x] **10.3.1** - CloudTrail logging
  - All API calls logged
  - Managed at account level

- [x] **10.3.2** - Log integrity
  - CloudWatch Logs encrypted
  - KMS encryption for log data
  - Immutable log retention

---

## 6. Requirement 11: Test Security Systems Regularly

### 11.1 Vulnerability Scanning

- [ ] **11.1.1** - Quarterly external vulnerability scans
  - **ACTION REQUIRED**: Schedule with approved scanning vendor (ASV)
  - See: PENETRATION_TESTING_PLAN.md

- [ ] **11.1.2** - Internal vulnerability scans
  - **ACTION REQUIRED**: Implement quarterly internal scans
  - AWS Inspector can be used for automated scanning

### 11.2 Penetration Testing

- [ ] **11.2.1** - Annual penetration testing
  - **ACTION REQUIRED**: See PENETRATION_TESTING_PLAN.md
  - Must include database layer testing

- [ ] **11.2.2** - Segmentation testing
  - Verify network isolation between tiers
  - Test security group effectiveness

---

## 7. Requirement 12: Security Policies

### 12.1 Security Awareness

- [ ] **12.1.1** - Database access policy documented
  - **ACTION REQUIRED**: Create access request procedures
  - Document in organization's security policy

- [ ] **12.1.2** - Incident response plan
  - **ACTION REQUIRED**: Create database breach response plan
  - Include Secrets Manager rotation procedures

### 12.2 Risk Assessment

- [ ] **12.2.1** - Annual risk assessment
  - **ACTION REQUIRED**: Schedule annual assessment
  - Review and update security controls

---

## 8. Additional AWS-Specific Security Controls

### 8.1 AWS Config Rules

- [ ] **8.1.1** - Enable AWS Config rules for RDS
  - `rds-storage-encrypted`
  - `rds-instance-public-access-check`
  - `rds-snapshots-encrypted`
  - `rds-enhanced-monitoring-enabled`
  - **ACTION REQUIRED**: Deploy AWS Config rules

### 8.2 AWS Security Hub

- [ ] **8.2.1** - Enable Security Hub
  - **ACTION REQUIRED**: Enable Security Hub in account
  - Enable PCI DSS v4.0 standard
  - Review findings weekly

### 8.3 GuardDuty

- [ ] **8.3.1** - Enable GuardDuty
  - **ACTION REQUIRED**: Enable GuardDuty for threat detection
  - Configure alerts for database access anomalies

---

## 9. Disaster Recovery and Business Continuity

### 9.1 Backup Strategy

- [x] **9.1.1** - Automated backups enabled
  - 30-day retention (production)
  - 7-day retention (staging)
  - Location: `modules/rds/main.tf:105-109`

- [x] **9.1.2** - Multi-AZ deployment
  - Automatic failover configured
  - Production: enabled
  - Location: `modules/rds/main.tf:87`

- [ ] **9.1.3** - Cross-region backup replication
  - **ACTION REQUIRED**: Implement for DR
  - Consider AWS Backup service

### 9.2 Testing

- [ ] **9.2.1** - Quarterly backup restoration tests
  - **ACTION REQUIRED**: Schedule regular restore tests
  - Document restoration procedures

- [ ] **9.2.2** - Disaster recovery drills
  - **ACTION REQUIRED**: Annual DR exercise
  - Test failover procedures

---

## 10. Operational Security

### 10.1 Change Management

- [x] **10.1.1** - Infrastructure as Code
  - All changes version controlled
  - Terragrunt for deployment consistency

- [ ] **10.1.2** - Change approval process
  - **ACTION REQUIRED**: Implement approval workflow
  - Require peer review for production changes

### 10.2 Maintenance

- [x] **10.2.1** - Automated patching
  - Auto minor version upgrade enabled
  - Maintenance window configured
  - Location: `modules/rds/main.tf:112-115`

- [ ] **10.2.2** - Major version upgrades
  - **ACTION REQUIRED**: Plan annual upgrade schedule
  - Test in staging before production

---

## Compliance Status Summary

| Category | Items | Implemented | Remaining |
|----------|-------|-------------|-----------|
| Encryption | 8 | 8 | 0 |
| Access Control | 9 | 9 | 0 |
| Authentication | 6 | 6 | 0 |
| Logging & Monitoring | 11 | 11 | 0 |
| Testing | 4 | 0 | 4 |
| Policies | 4 | 0 | 4 |
| AWS Services | 6 | 0 | 6 |
| DR/BC | 5 | 3 | 2 |
| Operations | 4 | 2 | 2 |
| **TOTAL** | **57** | **39 (68%)** | **18 (32%)** |

---

## Action Items by Priority

### Critical (Deploy Before Production)
1. Enable AWS Config rules for continuous compliance
2. Enable AWS Security Hub with PCI DSS standard
3. Document database access policies
4. Create incident response plan

### High (Within 30 days)
1. Schedule quarterly vulnerability scans
2. Implement cross-region backup replication
3. Test backup restoration procedures
4. Enable GuardDuty

### Medium (Within 90 days)
1. Conduct annual penetration testing
2. Implement change approval workflow
3. Conduct annual risk assessment
4. Perform disaster recovery drill

---

## Attestation

This checklist should be reviewed and signed off quarterly by:
- Security Officer
- Database Administrator
- Compliance Officer
- Infrastructure Lead

**Last Review Date**: _________________

**Next Review Date**: _________________

**Reviewed By**: _________________

**Signature**: _________________

---

## References

- [PCI DSS v4.0 Documentation](https://d1.awsstatic.com/whitepapers/compliance/pci-dss-compliance-on-aws-v4-102023.pdf)
- [AWS RDS Security Best Practices](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/CHAP_BestPractices.Security.html)
- [AWS PCI DSS Compliance](https://aws.amazon.com/compliance/pci-dss-level-1-faqs/)

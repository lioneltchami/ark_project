# Database Security Penetration Testing Plan
## Apoti Marketplace - RDS Infrastructure

**Version**: 1.0
**Last Updated**: 2025-10-20
**Compliance**: PCI DSS v4.0 Requirement 11

---

## Table of Contents

1. [Overview](#overview)
2. [Testing Scope](#testing-scope)
3. [Testing Schedule](#testing-schedule)
4. [Pre-Testing Requirements](#pre-testing-requirements)
5. [Testing Methodology](#testing-methodology)
6. [Test Scenarios](#test-scenarios)
7. [Tools and Techniques](#tools-and-techniques)
8. [Reporting Requirements](#reporting-requirements)
9. [Remediation Process](#remediation-process)
10. [AWS-Specific Considerations](#aws-specific-considerations)

---

## Overview

### Purpose
This plan outlines the security testing and penetration testing requirements for the Apoti Marketplace database infrastructure to ensure compliance with PCI DSS v4.0 and industry security best practices.

### Objectives
- Validate encryption controls (at rest and in transit)
- Test access control mechanisms
- Verify network segmentation effectiveness
- Identify potential security vulnerabilities
- Ensure compliance with PCI DSS v4.0 requirements

### Frequency
- **External Penetration Testing**: Annually and after significant infrastructure changes
- **Internal Vulnerability Scanning**: Quarterly
- **External Vulnerability Scanning (ASV)**: Quarterly
- **Configuration Reviews**: Monthly

---

## Testing Scope

### In-Scope Components

#### 1. Network Security
- VPC configuration and segmentation
- Security group rules and effectiveness
- Network ACL configurations
- VPC endpoints and PrivateLink connections
- Internet gateway absence verification

#### 2. Database Layer
- RDS instance configuration
- Encryption at rest validation
- SSL/TLS enforcement
- Parameter group security settings
- IAM database authentication

#### 3. Access Control
- IAM role and policy effectiveness
- Security group rule validation
- Secrets Manager access controls
- KMS key policies

#### 4. Monitoring and Logging
- CloudWatch Logs configuration
- VPC Flow Logs
- RDS Enhanced Monitoring
- CloudTrail audit logging

#### 5. Data Protection
- KMS encryption validation
- Backup encryption
- Snapshot security
- Performance Insights data protection

### Out-of-Scope Components
- Application code (separate testing)
- Operating system (managed by AWS RDS)
- Physical infrastructure (AWS responsibility)
- DDoS testing (requires AWS approval)

---

## Testing Schedule

### Annual Penetration Testing
- **When**: Q1 of each year
- **Duration**: 2-3 weeks
- **Type**: External penetration test by certified third party
- **Environments**: Production (read-only), Staging (full testing)

### Quarterly Vulnerability Scanning

#### External ASV Scan
- **When**: Last week of each quarter
- **Duration**: 1-2 days
- **Vendor**: PCI SSC Approved Scanning Vendor (ASV)
- **Scope**: All external-facing endpoints

#### Internal Vulnerability Scan
- **When**: Second week of each quarter
- **Duration**: 1 week
- **Tools**: AWS Inspector, Nessus, or equivalent
- **Scope**: All internal components

### Monthly Configuration Review
- **When**: First Monday of each month
- **Duration**: 4 hours
- **Team**: Internal security team
- **Scope**: AWS Config compliance checks

---

## Pre-Testing Requirements

### 1. Authorization and Notification

#### AWS Notification
- Submit AWS penetration testing request form: https://aws.amazon.com/security/penetration-testing/
- Allowed services: EC2, RDS, CloudFront, Aurora, API Gateway, Lambda, Lightsail, Elastic Beanstalk
- Prohibited activities: DNS zone walking, DoS, DDoS, port flooding, protocol flooding

#### Internal Approval
- Obtain written approval from:
  - CISO or Security Officer
  - Database Administrator
  - Infrastructure Lead
  - Legal/Compliance team

#### Testing Window
- Staging: Anytime (with 48-hour notice)
- Production: Approved maintenance windows only
- Blackout periods: Major releases, peak business periods

### 2. Environment Preparation

#### Baseline Documentation
- Current architecture diagrams
- Security group configurations
- IAM policy documentation
- Network topology
- List of all database endpoints

#### Monitoring Setup
- Enable verbose CloudWatch logging
- Configure real-time alerts for:
  - Failed authentication attempts
  - Unusual connection patterns
  - Security group modifications
  - Secrets Manager access attempts

#### Backup Verification
- Confirm recent backups available
- Test restoration procedure
- Document rollback plan

### 3. Rules of Engagement

#### Testing Constraints
- **Staging Environment**: Full testing permitted
- **Production Environment**:
  - Read-only queries only
  - No destructive testing
  - Limited to security configuration validation
  - Peak hours avoided (9 AM - 5 PM EST)

#### Communication Protocol
- Designated POC available during testing
- Slack channel: #security-testing
- Emergency contact: [Security Team On-Call]
- Daily status updates required

---

## Testing Methodology

### Phase 1: Information Gathering (Week 1)

#### Objectives
- Understand infrastructure architecture
- Identify attack surface
- Map network topology
- Enumerate accessible resources

#### Activities
1. Review infrastructure documentation
2. Enumerate AWS resources using AWS CLI
3. Analyze CloudFormation/Terraform configurations
4. Map network connectivity paths
5. Identify all database endpoints
6. Review IAM policies and roles

#### Deliverables
- Network topology diagram
- Attack surface analysis
- Threat model documentation

### Phase 2: Vulnerability Assessment (Week 1-2)

#### Network Scanning
- Port scanning (authorized)
- Service enumeration
- SSL/TLS configuration analysis
- Certificate validation

#### Configuration Review
- AWS Config compliance checks
- Security group analysis
- NACL rule evaluation
- IAM policy review
- KMS key policy assessment

#### Database Security
- Default credentials testing
- Authentication bypass attempts
- SQL injection testing (if applicable)
- Privilege escalation attempts
- Encryption validation

### Phase 3: Exploitation (Week 2)

#### Access Control Testing
- Attempt unauthorized database access
- Test security group bypass techniques
- Evaluate IAM role escalation
- Secrets Manager unauthorized access
- KMS key misuse attempts

#### Network Penetration
- Attempt VPC peering exploitation
- Test subnet isolation
- NACL bypass techniques
- VPC endpoint security validation

#### Data Protection
- Encryption at rest validation
- TLS enforcement testing
- Man-in-the-middle attempt (controlled)
- Snapshot access control testing

### Phase 4: Post-Exploitation (Week 2-3)

#### Persistence Testing
- Backdoor creation attempts
- Unauthorized user creation
- Scheduled task creation
- Lambda function injection

#### Lateral Movement
- Cross-tier access attempts
- Service-to-service exploitation
- Credential harvesting
- Privilege escalation paths

### Phase 5: Reporting (Week 3)

#### Documentation
- Executive summary
- Technical findings report
- Risk assessment
- Remediation recommendations
- Compliance gap analysis

---

## Test Scenarios

### Scenario 1: External Network Attack
**Objective**: Validate no external access to database

**Steps**:
1. Scan public IP ranges for database ports (5432, 5433, 3306, etc.)
2. Attempt connections from unauthorized external IPs
3. Test for misconfigured security groups
4. Verify no publicly accessible RDS instances

**Expected Result**: All connection attempts blocked

**PASS/FAIL Criteria**:
- PASS: No database ports accessible from internet
- FAIL: Any database port accessible externally

---

### Scenario 2: TLS Enforcement Validation
**Objective**: Verify all database connections require TLS 1.2+

**Steps**:
1. Attempt connection with SSLMode=disable
2. Attempt connection with TLS 1.0
3. Attempt connection with TLS 1.1
4. Attempt connection with weak cipher suites
5. Verify successful connection only with TLS 1.2+

**Tools**:
- `openssl s_client`
- `psql` with various SSL modes
- `mysql` with SSL parameters
- `testssl.sh`

**Expected Result**: Connections fail without TLS 1.2+

**PASS/FAIL Criteria**:
- PASS: All non-TLS 1.2+ connections rejected
- FAIL: Any connection succeeds without proper TLS

---

### Scenario 3: IAM Role Privilege Escalation
**Objective**: Verify least privilege IAM implementation

**Steps**:
1. Authenticate as API tier role
2. Attempt to assume Admin tier role
3. Attempt to access master credentials in Secrets Manager
4. Try to modify security groups
5. Attempt KMS key policy modification

**Expected Result**: All unauthorized actions blocked

**PASS/FAIL Criteria**:
- PASS: Role boundaries enforced, escalation prevented
- FAIL: Any unauthorized action succeeds

---

### Scenario 4: Security Group Bypass
**Objective**: Validate security group effectiveness

**Steps**:
1. Deploy EC2 instance without application security group
2. Attempt database connection from unauthorized instance
3. Test NACL bypass techniques
4. Attempt VPC peering exploitation
5. Test VPC endpoint access controls

**Expected Result**: All unauthorized connections blocked

**PASS/FAIL Criteria**:
- PASS: Only authorized security groups can connect
- FAIL: Unauthorized connection succeeds

---

### Scenario 5: Credential Compromise Response
**Objective**: Test secrets rotation and incident response

**Steps**:
1. Simulate credential leak (non-production)
2. Trigger emergency rotation via Secrets Manager
3. Verify old credentials invalidated within 5 minutes
4. Confirm application reconnects with new credentials
5. Validate CloudWatch alerts triggered

**Expected Result**: Credentials rotated successfully, alerts generated

**PASS/FAIL Criteria**:
- PASS: Rotation completes in <5 min, alerts sent
- FAIL: Rotation fails or takes >5 min

---

### Scenario 6: Encryption at Rest Validation
**Objective**: Confirm data encrypted at rest

**Steps**:
1. Create RDS snapshot
2. Attempt to access snapshot without KMS key
3. Try to share snapshot unencrypted
4. Verify Performance Insights data encrypted
5. Check backup encryption status

**Tools**:
- AWS CLI
- AWS Console
- `aws rds describe-db-snapshots`

**Expected Result**: All data encrypted, inaccessible without KMS key

**PASS/FAIL Criteria**:
- PASS: All storage encrypted with KMS
- FAIL: Any unencrypted data found

---

### Scenario 7: Network Segmentation Testing
**Objective**: Verify database tier isolation

**Steps**:
1. Deploy test instance in application subnet
2. Attempt to route traffic to database subnet via NAT
3. Test for subnet hop possibilities
4. Verify no internet gateway on database subnet
5. Confirm route table isolation

**Expected Result**: Complete network isolation maintained

**PASS/FAIL Criteria**:
- PASS: Database tier completely isolated
- FAIL: Any cross-subnet routing possible

---

### Scenario 8: Audit Log Tampering
**Objective**: Verify log integrity and immutability

**Steps**:
1. Attempt to disable CloudWatch Logs
2. Try to modify VPC Flow Logs
3. Attempt to delete RDS logs
4. Test log encryption bypass
5. Verify CloudTrail log protection

**Expected Result**: All log tampering prevented

**PASS/FAIL Criteria**:
- PASS: Logs immutable, tampering prevented
- FAIL: Any log modification possible

---

### Scenario 9: Backup and Snapshot Security
**Objective**: Test backup access controls

**Steps**:
1. List all RDS snapshots
2. Attempt unauthorized snapshot restoration
3. Try to copy snapshot to unauthorized account
4. Test snapshot sharing without encryption
5. Verify snapshot deletion protection

**Expected Result**: Snapshots protected, unauthorized access prevented

**PASS/FAIL Criteria**:
- PASS: All backups secured, access controlled
- FAIL: Unauthorized snapshot access/modification

---

### Scenario 10: SQL Injection via Application
**Objective**: Validate database parameter security

**Steps**:
1. Test prepared statements enforcement
2. Attempt SQL injection through API endpoints
3. Test for stored procedure vulnerabilities
4. Verify input validation
5. Check for information disclosure

**Note**: This tests application layer, not infrastructure

**Expected Result**: All SQL injection attempts blocked

**PASS/FAIL Criteria**:
- PASS: No SQL injection possible
- FAIL: SQL injection succeeds

---

## Tools and Techniques

### Scanning and Enumeration
- **Nmap**: Port scanning, service detection
- **Masscan**: Fast port scanner
- **AWS CLI**: Resource enumeration
- **ScoutSuite**: AWS security auditing
- **Prowler**: AWS CIS benchmark assessment

### Vulnerability Assessment
- **AWS Inspector**: Automated vulnerability scanning
- **Nessus**: Comprehensive vulnerability scanner
- **OpenVAS**: Open-source vulnerability scanner
- **Qualys**: Cloud security assessment
- **testssl.sh**: SSL/TLS testing

### Database Security
- **sqlmap**: SQL injection testing
- **PostgreSQL psql**: Connection testing
- **MySQL client**: Connection testing
- **pgAdmin**: Database administration
- **DBeaver**: Multi-database tool

### Network Testing
- **Wireshark**: Packet analysis
- **tcpdump**: Network traffic capture
- **netcat**: Network connectivity testing
- **VPC Reachability Analyzer**: AWS network path analysis

### AWS-Specific Tools
- **AWS IAM Access Analyzer**: Identify overly permissive policies
- **AWS Config**: Compliance checking
- **AWS Security Hub**: Centralized security findings
- **CloudMapper**: AWS environment visualization
- **Pacu**: AWS exploitation framework (authorized use only)

### Encryption Testing
- **OpenSSL**: TLS testing and certificate validation
- **AWS KMS CLI**: Encryption key testing
- **GPG**: Encryption verification

---

## Reporting Requirements

### Executive Summary
- High-level findings
- Risk rating
- Business impact
- Compliance status
- Remediation timeline

### Technical Report

#### For Each Finding:
1. **Vulnerability Description**
   - Detailed explanation
   - Affected components
   - Attack vector

2. **Severity Rating**
   - Critical: Immediate action required
   - High: Remediate within 7 days
   - Medium: Remediate within 30 days
   - Low: Remediate within 90 days
   - Informational: Best practice recommendation

3. **Evidence**
   - Screenshots
   - Command outputs
   - Log excerpts
   - Packet captures

4. **Reproduction Steps**
   - Step-by-step instructions
   - Commands used
   - Tools required

5. **Remediation Recommendations**
   - Specific fix instructions
   - Code examples
   - Configuration changes
   - AWS service recommendations

6. **References**
   - CVE numbers (if applicable)
   - AWS documentation
   - Industry standards
   - Best practices

### Compliance Mapping
- Map findings to PCI DSS v4.0 requirements
- Identify compliance gaps
- Provide remediation roadmap

### Metrics
- Total vulnerabilities by severity
- Time to detect
- Attack surface reduction
- Remediation timeline
- Trend analysis (compare to previous tests)

---

## Remediation Process

### Severity-Based Timelines

| Severity | Remediation SLA | Validation Required |
|----------|-----------------|---------------------|
| Critical | 24 hours | Immediate re-test |
| High | 7 days | Re-test within 14 days |
| Medium | 30 days | Next quarterly scan |
| Low | 90 days | Next quarterly scan |
| Info | Best effort | Not required |

### Remediation Workflow

1. **Triage** (24 hours)
   - Security team reviews findings
   - Assigns severity and owner
   - Creates remediation tickets

2. **Remediation** (Per SLA)
   - Implement fixes in staging
   - Test thoroughly
   - Peer review changes
   - Deploy to production

3. **Validation** (Per schedule)
   - Re-test vulnerability
   - Verify fix effectiveness
   - Update documentation

4. **Closure** (Within 7 days of validation)
   - Document remediation
   - Update security baselines
   - Share lessons learned

### Exception Process
If remediation cannot meet SLA:
1. Document business justification
2. Implement compensating controls
3. Obtain CISO approval
4. Schedule follow-up review
5. Add to risk register

---

## AWS-Specific Considerations

### AWS Penetration Testing Policy

#### Permitted Services (No Pre-Approval)
- Amazon RDS
- Amazon EC2
- Amazon Aurora
- AWS Lambda
- Amazon API Gateway
- AWS Fargate
- Amazon Lightsail
- Elastic Beanstalk

#### Prohibited Activities
- DNS zone walking via Route 53
- Denial of Service (DoS)
- Distributed Denial of Service (DDoS)
- Port flooding
- Protocol flooding
- Request flooding (login/API)

#### Required Notifications
- AWS: 48 hours advance notice recommended
- AWS Shield: For DDoS simulation (separate approval)
- AWS WAF: Web application testing coordination

### Shared Responsibility Model

#### AWS Responsibilities (Out of Scope)
- Physical infrastructure security
- Hypervisor security
- Network infrastructure
- RDS operating system
- Database engine patches (managed)

#### Customer Responsibilities (In Scope)
- VPC configuration
- Security groups and NACLs
- IAM policies
- Encryption configuration
- Database users and permissions
- Application-level security

### AWS Service Limits
- API rate limiting during scans
- EC2 instance launch limits
- Snapshot creation limits
- CloudWatch Logs ingestion limits

### Cost Considerations
- Data transfer costs during testing
- CloudWatch Logs storage
- Snapshot storage costs
- EC2 instance costs for testing
- Third-party tool licensing

---

## Post-Testing Activities

### 1. Findings Review Meeting
- **Attendees**: Security team, Infrastructure team, Database team, Management
- **Agenda**:
  - Present findings
  - Discuss business impact
  - Prioritize remediation
  - Assign ownership
- **Timeline**: Within 48 hours of report delivery

### 2. Remediation Tracking
- Create Jira/ServiceNow tickets for each finding
- Assign severity-based due dates
- Weekly status updates
- Executive dashboard

### 3. Documentation Updates
- Update architecture diagrams
- Revise security policies
- Update runbooks
- Refresh training materials

### 4. Lessons Learned
- Conduct retrospective meeting
- Document what worked well
- Identify improvement opportunities
- Update testing plan for next cycle

### 5. Trend Analysis
- Compare to previous test results
- Track security posture improvements
- Measure remediation velocity
- Report to management

---

## Appendix A: Contact Information

### Internal Contacts

| Role | Name | Email | Phone |
|------|------|-------|-------|
| CISO | TBD | security@apoti.com | xxx-xxx-xxxx |
| Database Administrator | TBD | dba@apoti.com | xxx-xxx-xxxx |
| Infrastructure Lead | TBD | infra@apoti.com | xxx-xxx-xxxx |
| Security Engineer | TBD | security@apoti.com | xxx-xxx-xxxx |
| On-Call | TBD | oncall@apoti.com | xxx-xxx-xxxx |

### External Vendors

| Service | Vendor | Contact | SLA |
|---------|--------|---------|-----|
| Penetration Testing | TBD | TBD | Annual |
| ASV Scanning | TBD | TBD | Quarterly |
| Incident Response | TBD | TBD | 24/7 |

---

## Appendix B: Testing Checklist

### Pre-Test Checklist
- [ ] AWS penetration testing request submitted
- [ ] Internal approvals obtained
- [ ] Testing window scheduled
- [ ] Stakeholders notified
- [ ] Backup verified
- [ ] Monitoring configured
- [ ] Baseline documented
- [ ] Rules of engagement signed
- [ ] Emergency contacts confirmed
- [ ] Rollback plan documented

### During-Test Checklist
- [ ] Daily status updates provided
- [ ] Findings logged in real-time
- [ ] Critical findings escalated immediately
- [ ] Communication channels monitored
- [ ] No prohibited activities performed
- [ ] Testing constraints respected
- [ ] Evidence collected and secured

### Post-Test Checklist
- [ ] Final report delivered
- [ ] Findings review meeting held
- [ ] Remediation tickets created
- [ ] Documentation updated
- [ ] Lessons learned documented
- [ ] Management briefed
- [ ] Next test scheduled
- [ ] Compliance status updated

---

## Appendix C: Sample Test Commands

### TLS Testing
```bash
# Test TLS version enforcement
openssl s_client -connect db.example.com:5433 -tls1
openssl s_client -connect db.example.com:5433 -tls1_1
openssl s_client -connect db.example.com:5433 -tls1_2

# Test SSL certificate
testssl.sh --starttls postgres db.example.com:5433
```

### PostgreSQL Connection Testing
```bash
# Test with SSL disabled (should fail)
psql "host=db.example.com port=5433 dbname=mydb user=testuser sslmode=disable"

# Test with SSL required (should succeed)
psql "host=db.example.com port=5433 dbname=mydb user=testuser sslmode=require"

# Test with SSL verification
psql "host=db.example.com port=5433 dbname=mydb user=testuser sslmode=verify-full sslrootcert=rds-ca-2019-root.pem"
```

### AWS CLI Security Testing
```bash
# List RDS instances
aws rds describe-db-instances --region us-east-1

# Check encryption status
aws rds describe-db-instances --query 'DBInstances[*].[DBInstanceIdentifier,StorageEncrypted,KmsKeyId]'

# List security groups
aws ec2 describe-security-groups --region us-east-1

# Test IAM permissions
aws secretsmanager get-secret-value --secret-id prod/apotimarketplace/master
```

### Network Scanning
```bash
# Port scan (authorized only)
nmap -p 5432,5433,3306 -sV db-subnet-range

# Test security group rules
nc -zv db.example.com 5433

# VPC Reachability test
aws ec2 analyze-network-paths --source sg-xxx --destination sg-yyy
```

---

## Version History

| Version | Date | Author | Changes |
|---------|------|--------|---------|
| 1.0 | 2025-10-20 | Infrastructure Team | Initial version |

---

## Approval

This penetration testing plan must be reviewed and approved annually.

**Prepared By**: Infrastructure Security Team
**Approved By**: _________________ (CISO)
**Date**: _________________
**Next Review Date**: _________________

---

**END OF DOCUMENT**

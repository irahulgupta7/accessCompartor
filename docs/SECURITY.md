# Security Model

Comprehensive security architecture documentation for the User Permission Comparison Tool.

## Table of Contents
- [Overview](#overview)
- [Multi-Layer Security](#multi-layer-security)
- [Access Control](#access-control)
- [Data Security](#data-security)
- [Audit Trail](#audit-trail)
- [Compliance](#compliance)
- [Security Best Practices](#security-best-practices)

## Overview

The User Permission Comparison Tool implements defense-in-depth security with multiple layers of protection:

- **Application Layer**: Profile-based access control
- **Business Logic Layer**: `with sharing` enforcement
- **Data Access Layer**: `WITH SECURITY_ENFORCED` on all queries
- **Audit Layer**: Automatic logging via Setup Audit Trail

**Security Principle**: Principle of Least Privilege - Only System Administrators should access this tool.

---

## Multi-Layer Security

```mermaid
graph TB
    subgraph "Layer 1: Application"
        A1[Profile Permission]
        A2[Component Visibility]
    end
    
    subgraph "Layer 2: Business Logic"
        B1[with sharing Enforcement]
        B2[Input Validation]
        B3[Type Checking]
        B4[Managed Package Guards]
    end
    
    subgraph "Layer 3: Data Access"
        C1[WITH SECURITY_ENFORCED]
        C2[FLS Checks]
        C3[CRUD Verification]
        C4[OWD Respect]
    end
    
    subgraph "Layer 4: Platform"
        D1[Setup Audit Trail]
        D2[Login History]
        D3[Field History Tracking]
    end
    
    A1 --> B1
    A2 --> B1
    B1 --> B2
    B2 --> B3
    B3 --> B4
    B4 --> C1
    C1 --> C2
    C2 --> C3
    C3 --> C4
    C4 --> D1
    D1 --> D2
    D2 --> D3
    
    style A1 fill:#0070d2,color:#fff
    style B1 fill:#2e844a,color:#fff
    style C1 fill:#2e844a,color:#fff
    style D1 fill:#e07b00,color:#fff
```

---

## Access Control

### Profile-Based Security

**Recommended Access**: System Administrator profile only

```apex
// Apex class security
@IsTest
public with sharing class UserPermissionComparisonController
```

**Component Exposure**: Configure in Lightning App Builder

1. **Page-Level**: Restrict pages containing the component to admin profiles
2. **Component-Level**: No direct component-level security (relies on Apex)
3. **Apex Class Access**: Automatically granted to System Administrator

### Why Admin-Only?

| Risk | Mitigation |
|------|------------|
| **Privilege Escalation** | Admins can only modify permissions they have rights to modify |
| **Data Exposure** | WITH SECURITY_ENFORCED prevents unauthorized field access |
| **Audit Trail Access** | Only admins can view Setup Audit Trail |
| **Permission Knowledge** | Requires deep understanding of Salesforce security model |

---

## Data Security

### Sharing Enforcement

```apex
public with sharing class UserPermissionComparisonController {
    // All methods respect:
    // - Organization-Wide Defaults (OWD)
    // - Sharing Rules
    // - Manual Shares
    // - Role Hierarchy
}
```

**Impact**:
- Admins can only see users they have access to
- Query results filtered by sharing rules
- No backdoor access to restricted user records

### Field-Level Security

```apex
// Every SOQL query uses WITH SECURITY_ENFORCED
List<User> users = [
    SELECT Id, Name, Username, Email, Profile.Name
    FROM User
    WHERE Id IN :userIds
    WITH SECURITY_ENFORCED
];
```

**Enforcement**:
- If admin lacks FLS on a field → query fails or field returns null
- Prevents reading sensitive fields without permission
- Runtime enforcement, not compilation

### CRUD Security

| Operation | Object | Enforced By |
|-----------|--------|-------------|
| **Read** | User, PermissionSet, PermissionSetGroup, Group | WITH SECURITY_ENFORCED |
| **Create** | PermissionSetAssignment, GroupMember | Platform DML checks |
| **Delete** | PermissionSetAssignment, GroupMember | Platform DML checks |

**Platform Behavior**:
- If admin lacks Create on PermissionSetAssignment → DML fails
- If admin lacks Delete on GroupMember → DML fails
- Errors surfaced to UI via `AuraHandledException`

---

## Audit Trail

### Automatic Logging

**Setup Audit Trail** automatically captures:

#### Copy Operations
```
Action: PermissionSetAssignment Created
Date: 2026-03-05 17:00:00
User: admin@company.com
Details: Assigned Permission Set "Sales_Manager" to user john.smith@company.com
```

#### Remove Operations
```
Action: PermissionSetAssignment Deleted
Date: 2026-03-05 17:05:00
User: admin@company.com
Details: Removed Permission Set "Marketing_User" from user jane.doe@company.com
```

### Accessing Audit Trail

**Setup → Setup Audit Trail**

Filter by:
- Date range
- Action type (Assign Permission Set, Remove Group Member, etc.)
- User (who made the change)

**Retention**: 6 months (180 days) standard, longer with Event Monitoring

### No Custom Audit Object

**Design Decision**: Use platform-provided Setup Audit Trail

**Benefits**:
- ✅ Zero maintenance
- ✅ Automatic population
- ✅ Standard Salesforce reporting
- ✅ No governor limit impact
- ✅ Built-in retention policy

**Trade-offs**:
- ❌ Cannot customize retention
- ❌ Cannot add custom fields
- ❌ 6-month limit without Event Monitoring

---

## Managed Package Protection

### Permission Set Protection

```apex
// Query includes IsCustom field
SELECT Id, Label, IsCustom
FROM PermissionSet
WHERE Id = :psId

// Guard against managed package removal
if (!ps.IsCustom) {
    throw new AuraHandledException(
        'Managed package Permission Sets cannot be removed via this tool.'
    );
}
```

**UI Integration**: Remove button hidden when `isCustom = false`

### Permission Set Group Protection

```apex
// PSG uses NamespacePrefix instead of IsCustom
SELECT Id, MasterLabel, NamespacePrefix
FROM PermissionSetGroup
WHERE Id = :psgId

// Managed package check
if (String.isNotBlank(psg.NamespacePrefix)) {
    throw new AuraHandledException(
        'Managed package Permission Set Groups cannot be removed via this tool.'
    );
}
```

**Logic**: `NamespacePrefix != null` = Managed Package

### Why Block Managed Package Removal?

1. **Technical**: Salesforce prevents DML on managed package PS/PSG
2. **Compliance**: Package providers control their permissions
3. **Support**: Removal would break package functionality
4. **Licensing**: Permissions tied to package licenses

---

## Compliance

### Data Protection

| Regulation | Compliance Mechanism |
|------------|---------------------|
| **GDPR** | FLS enforcement prevents unauthorized personal data access |
| **HIPAA** | Sharing rules + WITH SECURITY_ENFORCED respect PHI access controls |
| **SOX** | Setup Audit Trail provides change tracking for permissions |
| **SOC 2** | Role-based access (Admin-only) + audit trail |

### Change Management

**Audit Trail enables**:
- Who made the change
- What permission was modified
- When the change occurred
- Which user was affected

**Change Control Process**:
1. Document required permission changes
2. Use tool to implement changes
3. Verify in Setup Audit Trail
4. Record in change management system
5. Review periodically

### Separation of Duties

**Recommended**:
- **Permission Auditor**: Reviews Setup Audit Trail (read-only)
- **Permission Administrator**: Makes changes via this tool
- **Different people** for each role when possible

**Implementation**:
- Grant Setup Audit Trail access to auditors
- Grant Permission Set management to admins only
- Regular reviews of permission changes

---

## Security Best Practices

### For Administrators

#### Before Deployment

✅ **Restrict Component Visibility**
- Only add to pages accessible by System Administrators
- Test with non-admin user to verify no access

✅ **Review Apex Class Permissions**
- Confirm only admin profiles have access
- Use Permission Set if selective access needed

✅ **Enable Field History Tracking**
- Track changes to User.IsActive
- Track changes to critical User fields

#### During Operation

✅ **Verify User Identity**
- Always confirm username + email before copy/remove
- Use full name + username combination

✅ **Review Before Apply**
- Check copy modal target list
- Confirm remove modal details
- Understand impact of bulk operations

✅ **Document Changes**
- Note why permission was copied/removed
- Keep external change log for major changes
- Link to ticket system when applicable

✅ **Test After Changes**
- Have affected users verify access
- Run reports to confirm expected permissions
- Check for unintended side effects

#### Regular Maintenance

✅ **Audit Trail Review**
- Weekly review of permission changes
- Investigate unexpected changes
- Verify all changes have business justification

✅ **Permission Audits**
- Monthly comparison of users in same role
- Identify permission drift
- Standardize access across teams

✅ **Access Reviews**
- Quarterly review of who has admin access
- Remove unnecessary admin permissions
- Update profiles as org evolves

### For Security Teams

#### Monitoring

```sql
-- Sample SOQL for permission change monitoring
SELECT Action, CreatedBy.Name, CreatedDate, Section
FROM SetupAuditTrail
WHERE Action LIKE '%Permission%'
AND CreatedDate = LAST_N_DAYS:7
ORDER BY CreatedDate DESC
```

#### Alerts

**Configure Process Builder or Flow for**:
- Permission Set assignment to privileged users
- Bulk permission changes (>10 assignments in 1 hour)
- Permission removals from critical users
- After-hours permission modifications

#### Compliance Reports

**Regular Reports**:
1. **Permission Change Log**: Weekly export from Setup Audit Trail
2. **User Access Matrix**: Monthly comparison of role-based permissions
3. **Admin Activity**: Monthly report of admin user actions
4. **Managed Package Audit**: Quarterly review of package permissions

---

## Incident Response

### Security Breach Scenario

**If unauthorized permission changes detected**:

1. **Immediate**:
   - Revoke admin access from compromised account
   - Review Setup Audit Trail for all changes
   - Identify affected users and permissions

2. **Investigation**:
   - Determine how unauthorized access occurred
   - Check Login History for anomalies
   - Review all actions by compromised account

3. **Remediation**:
   - Revert unauthorized permission changes
   - Reset passwords for affected accounts
   - Update security policies

4. **Prevention**:
   - Implement MFA for all admin accounts
   - Review admin access privileges
   - Enhance monitoring and alerting

### Permission Escalation Scenario

**If user gains excessive permissions**:

1. **Assess**:
   - What permissions were added?
   - What can user now access?
   - Was it intentional or error?

2. **Contain**:
   - Remove excessive permissions immediately
   - Review recent actions by affected user
   - Check for data access or modifications

3. **Review**:
   - Verify user's correct permission set
   - Compare with similar role users
   - Update permission templates

4. **Document**:
   - Log incident in change management
   - Update procedures to prevent recurrence
   - Train team on proper permission management

---

## Security FAQs

**Q: Can non-admins access this tool?**  
A: Not recommended. Restrict to System Administrators via page-level security.

**Q: Does the tool respect sharing rules?**  
A: Yes, `with sharing` enforces all sharing rules on queries.

**Q: Can I see users I don't have access to?**  
A: No, WITH SECURITY_ENFORCED filters query results based on your access.

**Q: Are permission changes reversible?**  
A: Yes, but not automatically. Use Remove button to revoke permissions. Audit trail shows what to revert.

**Q: What if I accidentally remove a critical permission?**  
A: Check Setup Audit Trail, identify what was removed, use tool to re-assign. Consider implementing change approval workflow.

**Q: Is data encrypted in transit?**  
A: Yes, all Salesforce Lightning platform communications use TLS 1.2+.

**Q: Can I export permission comparison data?**  
A: Not directly. Use screenshots or manually document. Avoids exposing sensitive permission data.

**Q: How long are audit logs retained?**  
A: 6 months standard. Enable Event Monitoring for longer retention.

---

## Related Documentation

- **[Architecture](./ARCHITECTURE.md)** - Technical security architecture
- **[API Reference](./API_REFERENCE.md)** - Apex method security details
- **[User Guide](./USER_GUIDE.md)** - Operational best practices
- **[Troubleshooting](./TROUBLESHOOTING.md)** - Security-related error resolution

---

**Last Updated**: 2026  
**Version**: 1.0  
**Author**: Rahul Gupta
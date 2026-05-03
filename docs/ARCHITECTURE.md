# Architecture Documentation

## Table of Contents
- [System Overview](#system-overview)
- [High-Level Architecture](#high-level-architecture)
- [Component Breakdown](#component-breakdown)
- [Data Flow](#data-flow)
- [Security Architecture](#security-architecture)
- [Design Patterns](#design-patterns)
- [Performance Considerations](#performance-considerations)

## System Overview

The User Permission Comparison Tool is a full-stack Salesforce Lightning application consisting of:

1. **Lightning Web Component (LWC)** - Frontend user interface
2. **Apex Controller** - Backend business logic and data access
3. **Salesforce Platform Services** - Permission management and audit trail

### Technology Stack

| Layer | Technology | Purpose |
|-------|-----------|---------|
| **Presentation** | Lightning Web Components | User interface, state management, event handling |
| **Business Logic** | Apex (66.0) | Data queries, DML operations, validation |
| **Data Access** | SOQL with Security Enforcement | Read/write permission data |
| **Security** | `with sharing` + `WITH SECURITY_ENFORCED` | Record-level and field-level security |
| **Styling** | SLDS + Custom CSS | Responsive, accessible UI |
| **Audit** | Setup Audit Trail | Automatic change tracking |

## High-Level Architecture

```mermaid
graph TB
    subgraph "Client Layer"
        A[Lightning Web Component<br/>userPermissionComparison]
        A1[User Input Section]
        A2[Comparison Grid]
        A3[Copy Modal]
        A4[Remove Modal]
    end
    
    subgraph "Business Logic Layer"
        B[Apex Controller<br/>UserPermissionComparisonController]
        B1[getUserComparisonData]
        B2[searchUsers]
        B3[copyAccessToUsers]
        B4[removeAccessFromUser]
    end
    
    subgraph "Data Layer"
        C[(Salesforce Database)]
        C1[User]
        C2[PermissionSetAssignment]
        C3[PermissionSet]
        C4[PermissionSetGroup]
        C5[GroupMember]
        C6[Group]
    end
    
    subgraph "Security & Audit"
        D[Security Enforcement]
        D1[Record-Level Security<br/>with sharing]
        D2[Field-Level Security<br/>WITH SECURITY_ENFORCED]
        E[Setup Audit Trail]
    end
    
    A --> A1
    A --> A2
    A --> A3
    A --> A4
    
    A1 -->|Wire Service| B2
    A2 -->|Wire Service| B1
    A3 -->|Imperative Call| B3
    A4 -->|Imperative Call| B4
    
    B --> B1
    B --> B2
    B --> B3
    B --> B4
    
    B1 --> C
    B2 --> C
    B3 --> C
    B4 --> C
    
    C --> C1
    C --> C2
    C --> C3
    C --> C4
    C --> C5
    C --> C6
    
    B --> D
    D --> D1
    D --> D2
    
    B3 --> E
    B4 --> E
    
    style A fill:#0070d2,stroke:#005fb2,color:#fff
    style B fill:#f4bc25,stroke:#c59617,color:#000
    style C fill:#16325c,stroke:#0b1a2e,color:#fff
    style D fill:#2e844a,stroke:#1d5b31,color:#fff
    style E fill:#e07b00,stroke:#a85700,color:#fff
```

## Component Breakdown

### Lightning Web Component Structure

```
userPermissionComparison/
├── userPermissionComparison.js         # JavaScript controller
├── userPermissionComparison.html       # Template with modals
├── userPermissionComparison.css        # Custom styling
└── userPermissionComparison.js-meta.xml # Component metadata
```

#### JavaScript Architecture

```mermaid
graph LR
    subgraph "State Management"
        S1[@track userInputs]
        S2[@track comparisonData]
        S3[@track showCopyModal]
        S4[@track showRemoveModal]
    end
    
    subgraph "User Actions"
        U1[Search Input]
        U2[Compare Click]
        U3[Copy Click]
        U4[Remove Click]
    end
    
    subgraph "Handlers"
        H1[handleSearchInput]
        H2[handleCompare]
        H3[handleOpenCopyModal]
        H4[handleOpenRemoveModal]
    end
    
    subgraph "Apex Integration"
        AP1[searchUsers]
        AP2[getUserComparisonData]
        AP3[copyAccessToUsers]
        AP4[removeAccessFromUser]
    end
    
    U1 --> H1
    U2 --> H2
    U3 --> H3
    U4 --> H4
    
    H1 -->|Debounced 300ms| AP1
    H2 --> AP2
    H3 --> AP3
    H4 --> AP4
    
    AP1 --> S1
    AP2 --> S2
    AP3 --> S2
    AP4 --> S2
    
    style S1 fill:#e8f4fd,stroke:#0070d2
    style S2 fill:#e8f4fd,stroke:#0070d2
    style S3 fill:#e8f4fd,stroke:#0070d2
    style S4 fill:#e8f4fd,stroke:#0070d2
```

### Apex Controller Structure

```
UserPermissionComparisonController.cls
├── Public Methods (AuraEnabled)
│   ├── getUserComparisonData()          # Cacheable read
│   ├── getUserComparisonDataRefresh()   # Non-cacheable refresh
│   ├── searchUsers()                    # Typeahead search
│   ├── copyAccessToUsers()              # Single item copy
│   ├── copyMultipleAccessToUsers()      # Bulk copy
│   └── removeAccessFromUser()           # Item removal
├── Private Handlers
│   ├── handlePermSetCopy()
│   ├── handleGroupMemberCopy()
│   ├── handlePermSetRemove()
│   └── handleGroupMemberRemove()
├── Private Utilities
│   ├── resolvePermSetIdForPSG()
│   ├── guardAgainstManagedPackageRemoval()
│   ├── castAndValidateUserIds()
│   └── fetchUserNames()
└── Inner Classes (Wrappers)
    ├── UserComparisonResult
    ├── PermSetItem
    ├── PermSetGroupItem
    ├── GroupItem
    ├── CopyResult
    ├── RemoveResult
    └── UserSearchResult
```

## Data Flow

### Read Flow (Compare Operation)

```mermaid
sequenceDiagram
    participant U as User
    participant L as LWC
    participant A as Apex Controller
    participant D as Database
    
    U->>L: Click "Compare Users"
    L->>L: Validate 2-5 unique users
    L->>A: getUserComparisonData(userIds)
    
    A->>D: Query Users + Profile
    D-->>A: User records
    
    A->>D: Query PermissionSetAssignments<br/>(exclude profile PS & PSG PS)
    D-->>A: PS assignments with IsCustom flag
    
    A->>D: Query PermissionSetAssignments<br/>(PSG only via PermissionSetGroupId)
    D-->>A: PSG assignments with NamespacePrefix
    
    A->>D: Query GroupMembers<br/>(Queues & Public Groups)
    D-->>A: Group memberships
    
    A->>A: Enrich with isCustom flags
    A-->>L: UserComparisonResult[]
    
    L->>L: Enrich with UI state<br/>(collapse, reference, buttons)
    L->>U: Display comparison grid
```

### Write Flow (Copy Operation)

```mermaid
sequenceDiagram
    participant U as User
    participant L as LWC
    participant A as Apex Controller
    participant D as Database
    participant AT as Audit Trail
    
    U->>L: Click "Copy to →"
    L->>U: Show copy modal
    U->>L: Select targets, click Apply
    
    L->>A: copyAccessToUsers(itemId, itemType, targetUserIds)
    
    A->>A: Validate inputs
    
    alt Permission Set Group
        A->>D: Resolve PSG to internal mutable PS
        D-->>A: PermissionSet.Id
    end
    
    A->>D: Query existing assignments<br/>(pre-flight deduplication)
    D-->>A: Existing assignments
    
    A->>A: Build insert list<br/>(exclude already assigned)
    
    A->>D: INSERT new assignments<br/>(atomic transaction)
    D-->>AT: Log changes to Setup Audit Trail
    D-->>A: Success
    
    A-->>L: CopyResult with per-user outcomes
    L->>U: Display result summary
    
    L->>A: getUserComparisonDataRefresh(userIds)
    A->>D: Fresh query (non-cached)
    D-->>A: Updated data
    A-->>L: Updated grid data
    L->>U: Refresh grid display
```

### Write Flow (Remove Operation)

```mermaid
sequenceDiagram
    participant U as User
    participant L as LWC
    participant A as Apex Controller
    participant D as Database
    participant AT as Audit Trail
    
    U->>L: Click "Remove"
    L->>U: Show confirmation modal<br/>(item, type, user details)
    U->>L: Click "Yes, Remove"
    
    L->>A: removeAccessFromUser(itemId, itemType, userId)
    
    A->>A: Validate inputs
    A->>D: Check if PS/PSG is managed<br/>(IsCustom / NamespacePrefix)
    D-->>A: isCustom flag
    
    alt Managed Package
        A-->>L: Throw error (cannot remove)
    end
    
    alt Permission Set Group
        A->>D: Resolve PSG to internal mutable PS
        D-->>A: PermissionSet.Id
    end
    
    A->>D: Query existing assignment/membership
    D-->>A: Record or null
    
    alt Not Found
        A-->>L: Success (already removed)
    else Found
        A->>D: DELETE assignment/membership
        D-->>AT: Log deletion to Setup Audit Trail
        D-->>A: Success
        A-->>L: RemoveResult (success)
    end
    
    L->>U: Display result message
    
    L->>A: getUserComparisonDataRefresh(userIds)
    A->>D: Fresh query (non-cached)
    D-->>A: Updated data
    A-->>L: Updated grid data
    L->>U: Refresh grid display
```

## Security Architecture

### Multi-Layer Security Model

```mermaid
graph TB
    subgraph "Application Layer"
        A1[LWC Component]
        A2[Admin Profile Required]
    end
    
    subgraph "Business Logic Layer"
        B1[with sharing<br/>Record-Level Security]
        B2[Input Validation]
        B3[Managed Package Guards]
    end
    
    subgraph "Data Access Layer"
        C1[WITH SECURITY_ENFORCED<br/>Field-Level Security]
        C2[CRUD Checks]
        C3[Object Permissions]
    end
    
    subgraph "Platform Layer"
        D1[Setup Audit Trail]
        D2[Field History Tracking]
        D3[Login History]
    end
    
    A1 --> B1
    A2 --> B1
    B1 --> B2
    B2 --> B3
    B3 --> C1
    C1 --> C2
    C2 --> C3
    C3 --> D1
    D1 --> D2
    D2 --> D3
    
    style A1 fill:#0070d2,stroke:#005fb2,color:#fff
    style B1 fill:#2e844a,stroke:#1d5b31,color:#fff
    style C1 fill:#2e844a,stroke:#1d5b31,color:#fff
    style D1 fill:#e07b00,stroke:#a85700,color:#fff
```

### Security Enforcement Details

| Layer | Mechanism | Purpose |
|-------|-----------|---------|
| **Profile** | Admin-only component exposure | Restricts access to authorized users |
| **Sharing** | `with sharing` keyword | Respects OWD, sharing rules, manual shares |
| **FLS** | `WITH SECURITY_ENFORCED` | Enforces field-level security on all queries |
| **CRUD** | Platform enforcement | Validates object-level create/read/update/delete |
| **Validation** | Input sanitization | Prevents injection attacks, validates IDs |
| **Managed Package** | IsCustom / NamespacePrefix checks | Prevents removal of managed package permissions |
| **Audit** | Setup Audit Trail | Automatic logging of all DML operations |

### Managed Package Protection Logic

```apex
// Permission Set: Uses IsCustom field directly
if (!ps.IsCustom) {
    throw new AuraHandledException('Cannot remove managed package Permission Set');
}

// Permission Set Group: Uses NamespacePrefix (IsCustom not available)
if (String.isNotBlank(psg.NamespacePrefix)) {
    throw new AuraHandledException('Cannot remove managed package Permission Set Group');
}
```

## Design Patterns

### 1. **Wrapper Pattern**
All data returned to LWC uses wrapper classes (DTOs) to decouple database schema from presentation layer.

```apex
public class UserComparisonResult {
    @AuraEnabled public UserSummary            user;
    @AuraEnabled public List<PermSetItem>      permissionSets;
    @AuraEnabled public List<PermSetGroupItem> permissionSetGroups;
    @AuraEnabled public List<GroupItem>        queues;
    @AuraEnabled public List<GroupItem>        publicGroups;
}
```

**Benefits:**
- Schema changes don't break UI
- Security: Only expose needed fields
- Flexibility: Add computed fields
- Type safety for LWC

### 2. **Strategy Pattern**
Different permission types handled by dedicated private methods:

```apex
// Copy operations
handlePermSetCopy()      // PS & PSG
handleGroupMemberCopy()  // Queues & Public Groups

// Remove operations
handlePermSetRemove()    // PS & PSG
handleGroupMemberRemove() // Queues & Public Groups
```

**Benefits:**
- Single responsibility
- Easy to extend with new types
- Testable in isolation
- Clear separation of concerns

### 3. **Command Pattern**
Modal operations encapsulate all context needed for the operation:

```javascript
this.removeContext = { 
    itemId, 
    itemLabel, 
    itemType, 
    userId, 
    userName 
};
```

**Benefits:**
- Clear operation intent
- Easy to implement undo (if needed)
- Audit trail context
- Modal state management

### 4. **Debounce Pattern**
Search input uses debouncing to reduce server load:

```javascript
_debouncedSearch = debounce(this._executeSearch.bind(this), 300);
```

**Benefits:**
- Reduces Apex calls by ~90%
- Better user experience
- Lower governor limit usage
- Improved performance

### 5. **Pre-flight Validation Pattern**
Copy operations check existing assignments before DML:

```apex
// Build composite key for O(1) lookup
Set<String> existingKeys = new Set<String>();
for (PermissionSetAssignment existing : existingAssignments) {
    existingKeys.add(existing.AssigneeId + '|' + existing.PermissionSetId);
}

// Skip already assigned
if (existingKeys.contains(key)) {
    skippedPerUser.put(uid, skippedPerUser.get(uid) + 1);
} else {
    toInsert.add(new PermissionSetAssignment(...));
}
```

**Benefits:**
- Prevents duplicate key exceptions
- Provides accurate user feedback
- Atomic transactions (all or nothing)
- Efficient O(1) lookups

## Performance Considerations

### 1. **Caching Strategy**

| Method | Cacheable | Use Case |
|--------|-----------|----------|
| `getUserComparisonData` | ✅ Yes | Initial read - wire service caches result |
| `getUserComparisonDataRefresh` | ❌ No | Post-DML refresh - must bypass cache |
| `searchUsers` | ✅ Yes | Typeahead - same search term returns cached |

**Rationale:**
- Wire service automatically caches `@AuraEnabled(cacheable=true)` methods
- After DML, grid must show fresh data, so refresh uses non-cacheable method
- Search caching reduces duplicate Apex calls for same search terms

### 2. **Query Optimization**

```apex
// Single query per permission type - not per user
List<PermissionSetAssignment> allAssignments = [
    SELECT AssigneeId, PermissionSetId, PermissionSet.Label, ...
    FROM   PermissionSetAssignment
    WHERE  AssigneeId IN :validatedIds
    WITH   SECURITY_ENFORCED
];

// Group by user in memory (fast)
Map<Id, List<PermSetItem>> psMap = new Map<Id, List<PermSetItem>>();
for (PermissionSetAssignment psa : allAssignments) {
    if (!psMap.containsKey(psa.AssigneeId)) {
        psMap.put(psa.AssigneeId, new List<PermSetItem>());
    }
    psMap.get(psa.AssigneeId).add(item);
}
```

**Benefits:**
- 4 queries total (not 4 × N users)
- Bulk pattern follows best practices
- Scales to governor limits
- Fast in-memory grouping

### 3. **Debounced Search**

```javascript
// 300ms delay prevents excessive Apex calls
_debouncedSearch = debounce(this._executeSearch.bind(this), 300);
```

**Impact:**
- User types "John Smith" (11 characters)
- Without debounce: 11 Apex calls
- With debounce: 1 Apex call (after user stops typing)
- **Savings: 90% reduction in Apex calls**

### 4. **Pre-flight Deduplication**

```apex
// Query existing before building insert list
Set<String> existingKeys = buildCompositeKeySet(existingAssignments);

// Only insert what's needed
for (Id uid : targetIds) {
    for (Id psId : permSetIds) {
        if (!existingKeys.contains(uid + '|' + psId)) {
            toInsert.add(new PermissionSetAssignment(...));
        }
    }
}
```

**Benefits:**
- Prevents `DUPLICATE_VALUE` exceptions
- Atomic transactions (no partial success)
- Clear per-user outcomes (copied vs. skipped)
- No wasted DML on duplicates

### 5. **Governor Limit Considerations**

| Limit | Strategy | Impact |
|-------|----------|---------|
| **SOQL Queries (100)** | Bulk queries, 4 per comparison | Max 25 comparisons per transaction |
| **DML Rows (10,000)** | Atomic batch inserts | Copy to 100+ users in single call |
| **Heap Size (6MB)** | Wrapper classes, no large collections | Supports 100+ users easily |
| **CPU Time (10s)** | Efficient O(1) lookups, no nested loops | Sub-second response times |

### 6. **LWC Performance**

```javascript
// Reactive state with @track
@track comparisonData = [];  // Triggers re-render only when mutated

// Efficient DOM updates via template directives
<template for:each={comparisonData} for:item="col">
    <!-- Lightning Web Components renders only changed items -->
</template>

// Computed properties for expensive calculations
get hasReferenceUser() { 
    return !!this.referenceUserId; 
}
```

## Database Schema

### Key Objects and Relationships

```mermaid
erDiagram
    User ||--o{ PermissionSetAssignment : has
    User ||--o{ GroupMember : has
    PermissionSet ||--o{ PermissionSetAssignment : assigned_via
    PermissionSetGroup ||--o{ PermissionSet : contains
    Group ||--o{ GroupMember : contains
    
    User {
        Id Id PK
        Name Name
        Username Username
        Email Email
        ProfileId ProfileId FK
        IsActive Boolean
    }
    
    PermissionSetAssignment {
        Id Id PK
        AssigneeId AssigneeId FK
        PermissionSetId PermissionSetId FK
    }
    
    PermissionSet {
        Id Id PK
        Name Name
        Label Label
        Description Description
        IsCustom Boolean
        IsOwnedByProfile Boolean
        PermissionSetGroupId PermissionSetGroupId FK
    }
    
    PermissionSetGroup {
        Id Id PK
        MasterLabel MasterLabel
        DeveloperName DeveloperName
        Description Description
        NamespacePrefix NamespacePrefix
    }
    
    GroupMember {
        Id Id PK
        GroupId GroupId FK
        UserOrGroupId UserOrGroupId FK
    }
    
    Group {
        Id Id PK
        Name Name
        DeveloperName DeveloperName
        Type Type
        Email Email
    }
```

### Query Patterns

#### 1. User Comparison Data
```apex
// Pattern: Single bulk query per type, group in memory
SELECT AssigneeId, PermissionSetId, PermissionSet.Label, 
       PermissionSet.Name, PermissionSet.IsCustom
FROM   PermissionSetAssignment
WHERE  AssigneeId IN :userIds
AND    PermissionSet.IsOwnedByProfile = false
AND    PermissionSet.PermissionSetGroupId = null
WITH   SECURITY_ENFORCED
```

#### 2. Permission Set Group Resolution
```apex
// PSG assignments require resolving the internal mutable PS
SELECT Id
FROM   PermissionSet
WHERE  PermissionSetGroupId = :psgId
AND    IsOwnedByProfile = false
WITH   SECURITY_ENFORCED
LIMIT  1
```

#### 3. User Search (Typeahead)
```apex
// Pattern: Efficient LIKE with wildcard, limited results
SELECT Id, Name, Username, Email, Profile.Name
FROM   User
WHERE  IsActive = true
AND    (Name LIKE :term OR Email LIKE :term OR Username LIKE :term)
WITH   SECURITY_ENFORCED
ORDER BY Name ASC
LIMIT  5
```

## Component Lifecycle

### LWC Lifecycle Hooks

```javascript
// Component initialization
connectedCallback() {
    // Initialize debounced search
    this._debouncedSearch = debounce(this._executeSearch.bind(this), 300);
}

// Reactive property updates
@track userInputs = [makeInput(0), makeInput(1)];
@track comparisonData = [];

// Wire service for cacheable reads
@wire(getUserComparisonData, { userIds: '$userIds' })
wiredData({ error, data }) {
    // Automatic caching and re-fetching
}
```

### State Management Flow

```mermaid
stateDiagram-v2
    [*] --> Initial: Component Loads
    Initial --> Searching: User Types (2+ chars)
    Searching --> ResultsReady: Debounce Complete
    ResultsReady --> UserSelected: User Clicks Result
    UserSelected --> ReadyToCompare: 2-5 Users Selected
    ReadyToCompare --> Comparing: Click Compare
    Comparing --> GridDisplayed: Data Loaded
    GridDisplayed --> ReferenceSet: Set Reference User
    ReferenceSet --> CopyModal: Click Copy
    CopyModal --> Copying: Apply Copy
    Copying --> GridRefresh: DML Complete
    GridRefresh --> GridDisplayed: Fresh Data Loaded
    GridDisplayed --> RemoveModal: Click Remove
    RemoveModal --> Removing: Confirm Remove
    Removing --> GridRefresh: DML Complete
    GridDisplayed --> [*]: Clear/Reset
```

## Error Handling Strategy

### Client-Side (LWC)

```javascript
try {
    const result = await copyAccessToUsers({ itemId, itemType, targetUserIds });
    this.modalCopyResult = result;
} catch (error) {
    this.copyModalErrorMessage = this._extractError(error);
}

_extractError(error) {
    if (error?.body?.message) return error.body.message;
    if (error?.message) return error.message;
    return 'An unexpected error occurred. Please try again.';
}
```

### Server-Side (Apex)

```apex
// Input validation with clear error messages
if (String.isBlank(itemId)) {
    throw new AuraHandledException('itemId is required.');
}

// Type validation
if (!validTypes.contains(itemType)) {
    throw new AuraHandledException('Invalid itemType: "' + itemType + '".');
}

// DML error handling
try {
    insert toInsert;
} catch (DmlException e) {
    throw new AuraHandledException('Failed to copy: ' + e.getDmlMessage(0));
}
```

## Deployment Architecture

### Metadata Components

```
force-app/main/default/
├── classes/
│   ├── UserPermissionComparisonController.cls
│   ├── UserPermissionComparisonController.cls-meta.xml
│   ├── UserPermissionComparisonControllerTest.cls
│   └── UserPermissionComparisonControllerTest.cls-meta.xml
└── lwc/
    └── userPermissionComparison/
        ├── userPermissionComparison.js
        ├── userPermissionComparison.html
        ├── userPermissionComparison.css
        └── userPermissionComparison.js-meta.xml
```

### Deployment Checklist

1. ✅ **Pre-Deployment**
   - Run all tests locally
   - Verify 100% code coverage
   - Review security settings
   - Check governor limit compliance

2. ✅ **Deployment**
   - Deploy Apex classes first
   - Deploy LWC component
   - Verify no deployment errors

3. ✅ **Post-Deployment**
   - Run tests in target org
   - Verify component visibility
   - Add to Lightning page
   - Test with real user data

4. ✅ **Security Configuration**
   - Assign Apex class access to admin profiles
   - Configure Lightning page visibility
   - Test sharing rules
   - Verify audit trail logging

## Scalability Considerations

### Current Limits

| Operation | Limit | Reasoning |
|-----------|-------|-----------|
| **Users per comparison** | 2-5 | UI complexity, performance |
| **Copy targets** | Unlimited (governor-limited) | Bulk DML supports 10,000 rows |
| **Search results** | 5 | Keeps dropdown concise |
| **Concurrent operations** | 1 per user session | Modal-based UI prevents parallel ops |

### Future Scaling Options

1. **Increase user comparison limit** - Requires horizontal scrolling UI redesign
2. **Batch copy operations** - For 100+ target users, implement Queueable/Batch Apex
3. **Caching optimization** - Platform cache for frequently compared users
4. **Async refresh** - Platform Events to notify UI of background DML completion

## Integration Points

### Salesforce Platform

| Integration | Type | Purpose |
|-------------|------|---------|
| **Setup Audit Trail** | Automatic | Logs all DML operations |
| **Login History** | Indirect | Tracks admin access patterns |
| **Debug Logs** | Manual | Troubleshooting and monitoring |
| **Apex Test Framework** | Direct | Automated testing |

### Potential Extensions

```mermaid
graph LR
    A[User Permission Comparison] --> B[Permission Analytics]
    A --> C[Bulk User Provisioning]
    A --> D[Compliance Reports]
    A --> E[Access Review Workflow]
    
    B --> F[Dashboard]
    C --> G[CSV Import]
    D --> H[PDF Export]
    E --> I[Approval Process]
    
    style A fill:#0070d2,stroke:#005fb2,color:#fff
```

## Related Documentation

- **[Technical Reference](./TECHNICAL_REFERENCE.md)** - Implementation details and code examples
- **[API Reference](./API_REFERENCE.md)** - Complete Apex method signatures
- **[Security Model](./SECURITY.md)** - Detailed security architecture
- **[User Guide](./USER_GUIDE.md)** - End-user workflows and tutorials
- **[Troubleshooting](./TROUBLESHOOTING.md)** - Common issues and solutions

---

**Last Updated**: 2026  
**Version**: 1.0  
**Author**: Rahul Gupta

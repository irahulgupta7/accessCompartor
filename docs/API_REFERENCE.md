# API Reference

Complete Apex API documentation for the User Permission Comparison Tool.

## Table of Contents
- [Overview](#overview)
- [Public Methods](#public-methods)
- [Inner Classes](#inner-classes)
- [Error Handling](#error-handling)
- [Usage Examples](#usage-examples)

## Overview

**Class**: `UserPermissionComparisonController`  
**Type**: `public with sharing`  
**API Version**: 66.0  
**Purpose**: Backend controller for the User Permission Comparison LWC

### Security Model
- **Sharing**: `with sharing` enforces record-level security
- **Field-Level Security**: All queries use `WITH SECURITY_ENFORCED`
- **Intended Users**: System Administrators

---

## Public Methods

### getUserComparisonData

Retrieves permission comparison data for 2-5 users.

```apex
@AuraEnabled(cacheable=true)
public static List<UserComparisonResult> getUserComparisonData(List<String> userIds)
```

#### Parameters
| Name | Type | Required | Description |
|------|------|----------|-------------|
| `userIds` | `List<String>` | ✅ Yes | List of 2-5 Salesforce User IDs (15 or 18 characters) |

#### Returns
`List<UserComparisonResult>` - One result object per user containing:
- User summary (Id, Name, Username, Profile)
- Direct Permission Set assignments (excluding profile PS and PSG PS)
- Permission Set Group assignments
- Queue memberships
- Public Group memberships

#### Throws
- `AuraHandledException` - Invalid input (null, < 2 users, > 5 users, invalid IDs)

#### Behavior
- **Cacheable**: ✅ Yes - Results are cached by Lightning Wire Service
- **SOQL Queries**: 4 (User, PS, PSG, Groups)
- **Security**: `WITH SECURITY_ENFORCED` on all queries

#### Example
```javascript
// LWC: Wire service call
import getUserComparisonData from '@salesforce/apex/UserPermissionComparisonController.getUserComparisonData';

@wire(getUserComparisonData, { userIds: '$selectedUserIds' })
wiredData({ error, data }) {
    if (data) {
        this.comparisonData = data;
    } else if (error) {
        this.error = error;
    }
}
```

```apex
// Direct Apex call
List<String> userIds = new List<String>{ 
    '0051234567890ABC',
    '0051234567890DEF' 
};
List<UserPermissionComparisonController.UserComparisonResult> results = 
    UserPermissionComparisonController.getUserComparisonData(userIds);
```

---

### getUserComparisonDataRefresh

Non-cacheable version of `getUserComparisonData` for post-DML grid refresh.

```apex
@AuraEnabled
public static List<UserComparisonResult> getUserComparisonDataRefresh(List<String> userIds)
```

#### Parameters
| Name | Type | Required | Description |
|------|------|----------|-------------|
| `userIds` | `List<String>` | ✅ Yes | List of 2-5 Salesforce User IDs |

#### Returns
`List<UserComparisonResult>` - Fresh data from database (bypasses cache)

#### Throws
Same as `getUserComparisonData`

#### Behavior
- **Cacheable**: ❌ No - Always queries database
- **Use Case**: Called after copy/remove operations to show updated state
- **Implementation**: Delegates to `getUserComparisonData` internally

#### Example
```javascript
// LWC: Imperative call after DML
async _refreshGrid() {
    const refreshedData = await getUserComparisonDataRefresh({ 
        userIds: this.selectedUserIds 
    });
    this.comparisonData = this._enrichData(refreshedData);
}
```

---

### searchUsers

Typeahead search for active users by Name, Email, or Username.

```apex
@AuraEnabled(cacheable=true)
public static List<UserSearchResult> searchUsers(String searchTerm)
```

#### Parameters
| Name | Type | Required | Description |
|------|------|----------|-------------|
| `searchTerm` | `String` | ✅ Yes | Search string (minimum 2 characters recommended) |

#### Returns
`List<UserSearchResult>` - Max 5 active users matching search criteria, ordered by Name

#### Throws
- Returns empty list for blank/null search terms or terms < 2 characters

#### Behavior
- **Cacheable**: ✅ Yes
- **SOQL**: 1 query with LIKE wildcards (`%searchTerm%`)
- **Limit**: 5 results max
- **Filters**: `IsActive = true`, matches Name/Email/Username

#### Example
```javascript
// LWC: Debounced search
_debouncedSearch = debounce(async (searchTerm) => {
    const results = await searchUsers({ searchTerm });
    this.searchResults = results;
}, 300);

handleSearchInput(event) {
    const term = event.target.value;
    if (term.length >= 2) {
        this._debouncedSearch(term);
    }
}
```

---

### copyAccessToUsers

Copies a single Permission Set, PSG, Queue, or Public Group to one or more users.

```apex
@AuraEnabled
public static CopyResult copyAccessToUsers(
    String itemId,
    String itemType,
    List<String> targetUserIds
)
```

#### Parameters
| Name | Type | Required | Description |
|------|------|----------|-------------|
| `itemId` | `String` | ✅ Yes | Salesforce ID of the item to copy (PS, PSG, Queue, or Public Group) |
| `itemType` | `String` | ✅ Yes | One of: `'PermissionSet'`, `'PermissionSetGroup'`, `'Queue'`, `'PublicGroup'` |
| `targetUserIds` | `List<String>` | ✅ Yes | List of User IDs to copy the item to |

#### Returns
`CopyResult` - Contains:
- `success` (Boolean) - Overall operation success
- `message` (String) - Summary message
- `outcomes` (List<UserCopyOutcome>) - Per-user results with copied/skipped counts

#### Throws
- `AuraHandledException` - Invalid inputs, DML failures

#### Behavior
- **Atomic Transaction**: All assignments inserted in single DML statement
- **Pre-flight Deduplication**: Queries existing assignments before inserting
- **PSG Resolution**: Resolves PSG ID to internal mutable PermissionSet ID
- **Audit**: All assignments logged to Setup Audit Trail

#### Example
```javascript
// LWC: Copy single Permission Set
const result = await copyAccessToUsers({
    itemId: 'PS ID HERE',
    itemType: 'PermissionSet',
    targetUserIds: ['userId1', 'userId2']
});

if (result.success) {
    console.log(result.message); // "2 PermissionSet assignment(s) successfully copied."
    result.outcomes.forEach(outcome => {
        console.log(`${outcome.userName}: ${outcome.copiedCount} copied, ${outcome.skippedCount} skipped`);
    });
}
```

---

### copyMultipleAccessToUsers

Bulk copy of multiple items of the same type to target users.

```apex
@AuraEnabled
public static CopyResult copyMultipleAccessToUsers(
    List<String> itemIds,
    String itemType,
    List<String> targetUserIds
)
```

#### Parameters
| Name | Type | Required | Description |
|------|------|----------|-------------|
| `itemIds` | `List<String>` | ✅ Yes | List of item IDs to copy (all must be same type) |
| `itemType` | `String` | ✅ Yes | One of: `'PermissionSet'`, `'PermissionSetGroup'`, `'Queue'`, `'PublicGroup'` |
| `targetUserIds` | `List<String>` | ✅ Yes | List of User IDs to copy all items to |

#### Returns
`CopyResult` - Same structure as `copyAccessToUsers`

#### Throws
- `AuraHandledException` - Invalid inputs, mismatched types, DML failures

#### Behavior
- **Atomic Transaction**: All assignments inserted together
- **"Copy All" Feature**: Powers the "Copy All →" button in UI
- **Pre-flight Deduplication**: Per item-user combination

#### Example
```javascript
// LWC: Copy all Permission Sets from reference user
const result = await copyMultipleAccessToUsers({
    itemIds: ['PS1_ID', 'PS2_ID', 'PS3_ID'],
    itemType: 'PermissionSet',
    targetUserIds: ['userId1', 'userId2', 'userId3']
});

console.log(`${result.outcomes.length} users processed`);
result.outcomes.forEach(outcome => {
    console.log(`${outcome.userName}: ${outcome.detail}`);
});
```

---

### removeAccessFromUser

Removes a single Permission Set, PSG, Queue, or Public Group from a user.

```apex
@AuraEnabled
public static RemoveResult removeAccessFromUser(
    String itemId,
    String itemType,
    String userId
)
```

#### Parameters
| Name | Type | Required | Description |
|------|------|----------|-------------|
| `itemId` | `String` | ✅ Yes | Salesforce ID of the item to remove |
| `itemType` | `String` | ✅ Yes | One of: `'PermissionSet'`, `'PermissionSetGroup'`, `'Queue'`, `'PublicGroup'` |
| `userId` | `String` | ✅ Yes | User ID to remove the item from |

#### Returns
`RemoveResult` - Contains:
- `success` (Boolean) - Operation success
- `message` (String) - Result message

#### Throws
- `AuraHandledException` - Invalid inputs, managed package violation, DML failures

#### Behavior
- **Managed Package Guard**: Cannot remove managed package PS/PSG (IsCustom=false)
- **PSG Resolution**: Resolves PSG ID to internal mutable PermissionSet ID
- **Not Found Handling**: Returns success if item was already removed
- **Audit**: Deletion logged to Setup Audit Trail

#### Example
```javascript
// LWC: Remove Permission Set from user
const result = await removeAccessFromUser({
    itemId: 'PS_ID',
    itemType: 'PermissionSet',
    userId: 'USER_ID'
});

if (result.success) {
    console.log(result.message); // "PermissionSet successfully removed."
}
```

---

## Inner Classes

### UserComparisonResult

Top-level result object returned per user from `getUserComparisonData`.

```apex
public class UserComparisonResult {
    @AuraEnabled public UserSummary            user;
    @AuraEnabled public List<PermSetItem>      permissionSets;
    @AuraEnabled public List<PermSetGroupItem> permissionSetGroups;
    @AuraEnabled public List<GroupItem>        queues;
    @AuraEnabled public List<GroupItem>        publicGroups;
}
```

| Field | Type | Description |
|-------|------|-------------|
| `user` | `UserSummary` | Basic user information |
| `permissionSets` | `List<PermSetItem>` | Direct PS assignments (excludes profile & PSG PS) |
| `permissionSetGroups` | `List<PermSetGroupItem>` | PSG assignments |
| `queues` | `List<GroupItem>` | Queue memberships (Type='Queue') |
| `publicGroups` | `List<GroupItem>` | Public Group memberships (Type='Regular') |

---

### UserSummary

Basic user identifying information.

```apex
public class UserSummary {
    @AuraEnabled public String id;
    @AuraEnabled public String name;
    @AuraEnabled public String username;
    @AuraEnabled public String profileName;
}
```

| Field | Type | Description |
|-------|------|-------------|
| `id` | `String` | User Id (15 or 18 characters) |
| `name` | `String` | Full name (FirstName + LastName) |
| `username` | `String` | Username (email-like identifier) |
| `profileName` | `String` | Profile name (e.g., "System Administrator") |

---

### PermSetItem

A directly assigned Permission Set (not via PSG).

```apex
public class PermSetItem {
    @AuraEnabled public String  id;
    @AuraEnabled public String  label;
    @AuraEnabled public String  name;
    @AuraEnabled public String  description;
    @AuraEnabled public Boolean isCustom;
}
```

| Field | Type | Description |
|-------|------|-------------|
| `id` | `String` | PermissionSet Id |
| `label` | `String` | Display label |
| `name` | `String` | API name |
| `description` | `String` | Description (may be null) |
| `isCustom` | `Boolean` | `true` = org-created, removable; `false` = managed package, cannot remove |

---

### PermSetGroupItem

A Permission Set Group assignment.

```apex
public class PermSetGroupItem {
    @AuraEnabled public String  id;
    @AuraEnabled public String  masterLabel;
    @AuraEnabled public String  developerName;
    @AuraEnabled public String  description;
    @AuraEnabled public Boolean isCustom;
}
```

| Field | Type | Description |
|-------|------|-------------|
| `id` | `String` | PermissionSetGroup Id |
| `masterLabel` | `String` | Display label |
| `developerName` | `String` | API name |
| `description` | `String` | Description (may be null) |
| `isCustom` | `Boolean` | `true` if NamespacePrefix is blank (org-created, removable) |

---

### GroupItem

A Queue or Public Group membership.

```apex
public class GroupItem {
    @AuraEnabled public String id;
    @AuraEnabled public String name;
    @AuraEnabled public String developerName;
    @AuraEnabled public String type;
    @AuraEnabled public String email;
}
```

| Field | Type | Description |
|-------|------|-------------|
| `id` | `String` | Group Id |
| `name` | `String` | Group name |
| `developerName` | `String` | API name |
| `type` | `String` | `'Queue'` or `'Regular'` (Public Group) |
| `email` | `String` | Queue/Group email (may be null) |

---

### CopyResult

Result returned from copy operations.

```apex
public class CopyResult {
    @AuraEnabled public Boolean               success;
    @AuraEnabled public String                message;
    @AuraEnabled public List<UserCopyOutcome> outcomes;
}
```

| Field | Type | Description |
|-------|------|-------------|
| `success` | `Boolean` | Overall operation success |
| `message` | `String` | Summary message (e.g., "5 assignments successfully copied") |
| `outcomes` | `List<UserCopyOutcome>` | Per-user results |

---

### UserCopyOutcome

Per-user outcome inside a CopyResult.

```apex
public class UserCopyOutcome {
    @AuraEnabled public String  userId;
    @AuraEnabled public String  userName;
    @AuraEnabled public Integer copiedCount;
    @AuraEnabled public Integer skippedCount;
    @AuraEnabled public String  detail;
}
```

| Field | Type | Description |
|-------|------|-------------|
| `userId` | `String` | User Id |
| `userName` | `String` | User name |
| `copiedCount` | `Integer` | Number of items successfully copied |
| `skippedCount` | `Integer` | Number of items skipped (already assigned) |
| `detail` | `String` | Human-readable summary (e.g., "2 copied, 1 already assigned (skipped)") |

---

### RemoveResult

Result returned from remove operations.

```apex
public class RemoveResult {
    @AuraEnabled public Boolean success;
    @AuraEnabled public String  message;
}
```

| Field | Type | Description |
|-------|------|-------------|
| `success` | `Boolean` | Operation success |
| `message` | `String` | Result message (e.g., "PermissionSet successfully removed") |

---

### UserSearchResult

A single user record returned from `searchUsers`.

```apex
public class UserSearchResult {
    @AuraEnabled public String id;
    @AuraEnabled public String name;
    @AuraEnabled public String username;
    @AuraEnabled public String email;
    @AuraEnabled public String profileName;
    @AuraEnabled public String label;
    @AuraEnabled public String sublabel;
}
```

| Field | Type | Description |
|-------|------|-------------|
| `id` | `String` | User Id |
| `name` | `String` | Full name |
| `username` | `String` | Username |
| `email` | `String` | Email address |
| `profileName` | `String` | Profile name |
| `label` | `String` | Primary dropdown display: "Name · Username" |
| `sublabel` | `String` | Secondary dropdown display: Email |

---

## Error Handling

### Common Exceptions

#### Invalid Input
```apex
// Thrown when parameters are invalid
throw new AuraHandledException('Please provide between 2 and 5 valid User IDs.');
throw new AuraHandledException('itemId is required.');
throw new AuraHandledException('Invalid itemType: "BadType".');
```

#### ID Validation
```apex
// Thrown when ID format is invalid or wrong SObject type
throw new AuraHandledException('"notAnId" is not a valid Salesforce ID.');
throw new AuraHandledException('ID "001..." is not a User ID.');
```

#### Managed Package Protection
```apex
// Thrown when attempting to remove managed package PS/PSG
throw new AuraHandledException('Managed package Permission Sets cannot be removed.');
throw new AuraHandledException('Managed package Permission Set Groups cannot be removed.');
```

#### DML Errors
```apex
// Thrown on database operation failures
throw new AuraHandledException('Failed to copy PermissionSetAssignment: [DML error details]');
throw new AuraHandledException('Failed to remove group membership: [DML error details]');
```

### Client-Side Error Handling

```javascript
// LWC error extraction pattern
_extractError(error) {
    if (error?.body?.message) return error.body.message;
    if (error?.message) return error.message;
    return 'An unexpected error occurred. Please try again.';
}

// Usage
try {
    const result = await copyAccessToUsers({ ... });
} catch (error) {
    this.errorMessage = this._extractError(error);
}
```

---

## Usage Examples

### Complete Copy Workflow

```javascript
// 1. Search for users
const users = await searchUsers({ searchTerm: 'john' });

// 2. Compare selected users
const comparison = await getUserComparisonData({ 
    userIds: ['user1Id', 'user2Id', 'user3Id'] 
});

// 3. Copy single Permission Set
const copyResult = await copyAccessToUsers({
    itemId: comparison[0].permissionSets[0].id,
    itemType: 'PermissionSet',
    targetUserIds: ['user2Id', 'user3Id']
});

// 4. Refresh grid with latest data
const refreshed = await getUserComparisonDataRefresh({ 
    userIds: ['user1Id', 'user2Id', 'user3Id'] 
});
```

### Complete Remove Workflow

```javascript
// 1. Display current permissions
const comparison = await getUserComparisonData({ userIds: ['userId'] });

// 2. Show confirmation modal
// (User confirms in UI)

// 3. Remove Permission Set
const removeResult = await removeAccessFromUser({
    itemId: 'PS_ID',
    itemType: 'PermissionSet',
    userId: 'userId'
});

// 4. Refresh grid
const refreshed = await getUserComparisonDataRefresh({ userIds: ['userId'] });
```

### Bulk Copy All Permissions

```javascript
// Copy all Permission Sets from reference user to others
const referenceUser = comparison.find(c => c.isReference);
const psIds = referenceUser.permissionSets.map(ps => ps.id);
const targetUserIds = comparison
    .filter(c => !c.isReference)
    .map(c => c.user.id);

const result = await copyMultipleAccessToUsers({
    itemIds: psIds,
    itemType: 'PermissionSet',
    targetUserIds
});

console.log(`Total copied: ${result.outcomes.reduce((sum, o) => sum + o.copiedCount, 0)}`);
```

---

## Governor Limits

### SOQL Queries

| Method | Queries per Call | Notes |
|--------|------------------|-------|
| `getUserComparisonData` | 4 | User, PS, PSG, Groups (bulk query pattern) |
| `searchUsers` | 1 | Filtered LIKE query with LIMIT 5 |
| `copyAccessToUsers` | 2-3 | Validation + existing assignments + optional PSG resolution |
| `copyMultipleAccessToUsers` | 2-3 | Same as single copy |
| `removeAccessFromUser` | 2-4 | Validation + managed package check + existing assignment + optional PSG resolution |

### DML Rows

| Method | DML Rows | Notes |
|--------|----------|-------|
| `copyAccessToUsers` | Items × Target Users | Single atomic insert (max 10,000) |
| `copyMultipleAccessToUsers` | Items × Target Users | Single atomic insert (max 10,000) |
| `removeAccessFromUser` | 1 | Single delete operation |

### Heap Size

- Wrapper classes are lightweight (< 1KB per user)
- Supports 100+ users easily within 6MB heap limit
- Bulk operations follow Salesforce best practices

---

**Last Updated**: 2026  
**Version**: 1.0  
**Author**: Rahul Gupta

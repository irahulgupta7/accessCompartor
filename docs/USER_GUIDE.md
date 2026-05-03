# User Guide

A step-by-step guide for System Administrators using the User Permission Comparison Tool.

## Table of Contents
- [Getting Started](#getting-started)
- [Basic Workflow](#basic-workflow)
- [Searching for Users](#searching-for-users)
- [Comparing Users](#comparing-users)
- [Setting Reference User](#setting-reference-user)
- [Copying Permissions](#copying-permissions)
- [Removing Permissions](#removing-permissions)
- [Best Practices](#best-practices)
- [Common Use Cases](#common-use-cases)
- [Tips & Tricks](#tips--tricks)

## Getting Started

### Prerequisites
- System Administrator profile or equivalent permissions
- Access to Lightning Experience
- Permission to view and modify User permissions

### Accessing the Tool
1. Navigate to any Lightning App, Record, or Home page where the component is installed
2. Locate the **User Permission Comparison** card
3. If not visible, add it using the Lightning App Builder

---

## Basic Workflow

```mermaid
flowchart TD
    A[Start] --> B[Search for Users]
    B --> C[Select 2-5 Users]
    C --> D[Click Compare Users]
    D --> E{View Comparison Grid}
    E --> F[Set Reference User]
    F --> G{Choose Action}
    G -->|Copy| H[Copy Permissions]
    G -->|Remove| I[Remove Permissions]
    H --> J[Confirm Changes]
    I --> J
    J --> K[View Updated Grid]
    K --> L{Done?}
    L -->|No| G
    L -->|Yes| M[End]
    
    style A fill:#0070d2,color:#fff
    style M fill:#2e844a,color:#fff
```

---

## Searching for Users

### Step 1: Enter Search Terms

1. **Minimum 2 characters**: Type at least 2 characters to trigger search
2. **Search fields**: Matches Name, Email, OR Username
3. **Wait for results**: Dropdown appears after 300ms delay (debounced)

![User Search](./images/user-search.png)

### Step 2: Select from Results

1. Click on a user from the dropdown
2. User appears as a chip with clear identification
3. Repeat for 2-5 users total

**Example Searches:**
- `"john"` → Finds "John Smith", "johnny@company.com"
- `"@company.com"` → Finds all users with that email domain
- `"admin"` → Finds users with "admin" in name or username

### Adding/Removing Rows

- **Add User Row**: Click "+ Add User" button (max 5 rows)
- **Remove User Row**: Click delete icon next to search box (min 2 rows)
- **Clear Selection**: Click X on user chip to search again

---

## Comparing Users

### Running Comparison

1. **Validate**: Ensure 2-5 unique users are selected
2. **Click "Compare Users"**: Blue button below search section
3. **Wait for Grid**: Data loads and displays side-by-side

### Understanding the Grid

Each column represents one user and displays four permission types:

#### Permission Sets (Blue Header)
- Direct assignments only
- Excludes profile Permission Sets
- Excludes Permission Sets from Permission Set Groups
- Shows `isCustom` status (affects Remove button visibility)

#### Permission Set Groups (Purple Header)
- PSG assignments
- May contain multiple Permission Sets internally
- Shows `isCustom` status

#### Queues (Teal Header)
- Queue memberships
- Includes queue email if configured

#### Public Groups (Orange Header)
- Public Group memberships
- Standard groups for sharing and collaboration

### Collapsing/Expanding Sections

- Click the chevron icon next to any section header
- Each column's sections collapse independently
- Useful for focusing on specific permission types

### Summary Banner

At the bottom of the grid, view shared permissions:
- Number of Permission Sets shared by ALL compared users
- Number of PSGs shared by all
- Number of Queues shared by all
- Number of Public Groups shared by all

---

## Setting Reference User

### Why Set a Reference User?

The reference user serves as the "source of truth" for copy operations:
- Golden highlight makes them easy to identify
- "Copy All →" buttons appear on their sections
- "Copy to →" buttons appear on individual items

### How to Set Reference User

1. **Click "Set as Reference"** on any user's column header
2. **Column highlights in gold** with a star icon
3. **Copy buttons appear** in that column only

### Unsetting Reference User

- Click **"★ Reference (click to unset)"** on the reference column
- Golden highlight disappears
- Copy buttons hide
- Remove buttons remain visible on all columns

**Important**: Only ONE reference user at a time. Setting a new reference automatically unsets the previous one.

---

## Copying Permissions

### Single Item Copy

**Use Case**: Copy one Permission Set, PSG, Queue, or Public Group to selected users.

#### Steps:

1. **Set Reference User**: Click "Set as Reference" on source column
2. **Click "Copy to →"** on the specific item you want to copy
3. **Copy Modal Opens**:
   - **Step 1**: Select target users (checkboxes)
     - Users who already have the item show "Already assigned" badge
     - These users are auto-unchecked but can be re-selected
   - **Step 2**: Confirm the item to copy (pre-selected)
4. **Click "Apply"**: Executes the copy operation
5. **View Results**: Per-user summary shows:
   - Number of items copied
   - Number of items skipped (already assigned)
6. **Grid Refreshes**: Updated data displays automatically

**Example Result**:
```
John Smith — 1 copied
Jane Doe — 0 copied, 1 already assigned (skipped)
```

### Bulk Copy (Copy All)

**Use Case**: Copy ALL Permission Sets, PSGs, Queues, or Public Groups of one type to other users.

#### Steps:

1. **Set Reference User**: Click "Set as Reference"
2. **Click "Copy All →"** on a section header (e.g., Permission Sets)
3. **Copy Modal Opens**:
   - All items in that section are pre-selected
   - You can uncheck items you don't want to copy
   - Select target users
4. **Click "Apply"**: Bulk copy executes
5. **View Results**: Per-user breakdown of copied vs. skipped
6. **Grid Refreshes**: Shows updated state

### Copy Best Practices

✅ **DO:**
- Review the modal before clicking Apply
- Note which users already have items (they'll be skipped)
- Use bulk copy for new user onboarding
- Copy similar permissions together

❌ **DON'T:**
- Copy without checking target user list
- Assume all items will copy (some may be skipped)
- Copy managed package PS/PSG (they won't copy)

---

## Removing Permissions

### Single Item Removal

**Use Case**: Remove one Permission Set, PSG, Queue, or Public Group from a specific user.

#### Steps:

1. **Locate the item** in any column (reference user not required)
2. **Click "Remove"** button next to the item
3. **Confirmation Modal Opens**:
   - Item details displayed
   - Type shown
   - User name shown
   - Warning about audit trail
4. **Click "Yes, Remove"**: Executes deletion
5. **View Result**: Success message or error
6. **Grid Refreshes**: Item disappears from column

### Remove Restrictions

**Managed Package Protection**:
- Managed package Permission Sets (IsCustom = false) → No Remove button
- Managed package PSGs (NamespacePrefix ≠ null) → No Remove button
- Custom PS/PSG → Remove button visible

**Queues & Public Groups**:
- Always removable (no managed package concept)
- Remove button always visible

### Remove Best Practices

✅ **DO:**
- Review confirmation modal carefully
- Understand the audit trail records the deletion
- Remove item-by-item for precision control
- Verify user no longer needs access

❌ **DON'T:**
- Remove without confirming the right user
- Assume you can remove managed package items
- Bulk remove (not supported by design)

---

## Best Practices

### User Selection

1. **Start Specific**: Search with precise terms to reduce dropdown clutter
2. **Verify Identity**: Check email/username before selecting
3. **Unique Users Only**: Component prevents duplicate selections
4. **Active Users**: Only active users appear in search results

### Comparison Strategy

1. **Group Similar Users**: Compare users in the same role/department
2. **Reference User Selection**: Choose the user with "correct" permissions
3. **Focus Sections**: Collapse sections you're not reviewing
4. **Summary Check**: Use shared items banner to spot commonalities

### Copy Strategy

1. **New User Onboarding**:
   - Compare new user vs. similar existing user
   - Set existing user as reference
   - Copy All → for each permission type
   - Review results, verify new user has correct access

2. **Permission Audit**:
   - Compare multiple users in same role
   - Identify outliers (missing or extra permissions)
   - Use copy to standardize access

3. **Role Change**:
   - Compare user vs. someone in new role
   - Set new role user as reference
   - Copy missing permissions
   - Remove old role permissions separately

### Remove Strategy

1. **Security First**: Remove excessive permissions first
2. **Verify Impact**: Check if user currently uses the permission
3. **Document Changes**: Audit trail captures who/when/what
4. **Test Access**: Have user verify they can still work after removal

---

## Common Use Cases

### Use Case 1: Onboard New Sales Rep

**Scenario**: New sales rep Sarah needs same access as existing rep John.

**Steps**:
1. Search and select John and Sarah
2. Click "Compare Users"
3. Set John as Reference User
4. Click "Copy All →" on Permission Sets section
5. Uncheck Sarah from targets, click Apply
6. Repeat for PSGs, Queues, Public Groups as needed
7. Verify Sarah's column matches John's

### Use Case 2: Conduct Permission Audit

**Scenario**: Verify 5 support agents have consistent permissions.

**Steps**:
1. Search and select all 5 agents
2. Click "Compare Users"
3. Review Summary Banner at bottom
4. Note: "2 Permission Sets shared" (should be higher)
5. Set agent with correct permissions as Reference
6. Copy missing permissions to other agents
7. Re-run comparison to verify all match

### Use Case 3: User Transfers to New Department

**Scenario**: Marketing user moves to Sales department.

**Steps**:
1. Compare transferred user vs. typical Sales user
2. Set Sales user as Reference
3. Copy All → Sales Permission Sets to transferred user
4. Remove old Marketing permissions:
   - Click Remove on each Marketing PS
   - Confirm each removal
5. Verify transferred user has only Sales permissions

### Use Case 4: Remove Terminated User's Queue Memberships

**Scenario**: User left company, remove from all queues before deactivation.

**Steps**:
1. Search terminated user + 1 active user (for comparison min)
2. Click "Compare Users"
3. In terminated user's column, click Remove on each Queue
4. Confirm each removal
5. Verify Queues section shows "None assigned"
6. Deactivate user in Setup separately

### Use Case 5: Troubleshoot "Why Can't User See X?"

**Scenario**: User reports they can't access a feature.

**Steps**:
1. Compare reporting user vs. user who can access feature
2. Review Permission Sets differences
3. Identify missing Permission Set
4. Set working user as Reference
5. Copy missing PS to reporting user
6. Have user verify access is restored

---

## Tips & Tricks

### Efficiency Tips

💡 **Keyboard-Friendly**: Tab between search boxes, Enter to compare  
💡 **Collapse All**: Close sections you're not reviewing for cleaner view  
💡 **Reuse Comparison**: No need to re-search after copy/remove, grid auto-refreshes  
💡 **Copy Multiple Types**: Run Copy All for PS, then PSG, then Queues sequentially

### Visual Cues

🟦 **Blue Headers** = Permission Sets  
🟪 **Purple Headers** = Permission Set Groups  
🟩 **Teal Headers** = Queues  
🟧 **Orange Headers** = Public Groups  
🟨 **Golden Highlight** = Reference User  

### Button States

| Button | State | Meaning |
|--------|-------|---------|
| Copy to → | Enabled | Can copy to other users |
| Copy to → | Disabled | All users already have this item |
| Copy All → | Visible | Reference user set, items exist |
| Copy All → | Hidden | Not reference user or no items |
| Remove | Visible | Custom PS/PSG, or Queue/Public Group |
| Remove | Hidden | Managed package PS/PSG |

### Error Prevention

⚠️ **Duplicate User Error**: Clear chip and reselect if you need to change  
⚠️ **Min 2 Users**: Component enforces minimum for comparison  
⚠️ **Max 5 Users**: Limit prevents UI clutter and performance issues  
⚠️ **Managed Package**: Cannot remove → button won't appear

### Performance Tips

- **Start Fresh**: Click "Clear" button to reset if grid feels sluggish
- **Fewer Users**: Compare 2-3 at a time for fastest performance
- **Collapse Sections**: Reduces rendered DOM elements
- **Avoid Rapid Clicks**: Wait for modals to fully load before interacting

---

## Frequently Asked Questions

**Q: Can I compare inactive users?**  
A: No, search only returns active users. Reactivate the user temporarily if needed.

**Q: Why don't I see profile permissions?**  
A: Profile permissions are inherited and cannot be modified per-user. This tool focuses on additive permissions (PS, PSG, Queues, Groups).

**Q: Can I copy permissions from User A to B, then B to C?**  
A: Yes! After copying A→B, set B as reference and copy B→C.

**Q: What happens if I try to copy a Permission Set the user already has?**  
A: The system skips it gracefully. The result modal shows "0 copied, 1 already assigned (skipped)".

**Q: Can I undo a copy?**  
A: No automatic undo. Use the Remove button to manually revoke permissions. All actions are logged in Setup Audit Trail.

**Q: Why can't I remove a Permission Set?**  
A: It's likely from a managed package (IsCustom = false). Managed package permissions cannot be removed via this tool or Salesforce UI.

**Q: Can I export comparison results?**  
A: Not currently. Use browser screenshots or manually document in a spreadsheet.

**Q: Does this work in Salesforce Classic?**  
A: No, Lightning Experience only. The component uses Lightning Web Components framework.

**Q: What permissions do I need to use this tool?**  
A: System Administrator profile or equivalent permissions to view and modify user permission assignments.

**Q: Are changes logged anywhere?**  
A: Yes, all copy and remove operations are automatically logged in Setup → Setup Audit Trail.

---

## Related Documentation

- **[Architecture Overview](./ARCHITECTURE.md)** - System design and technical architecture
- **[API Reference](./API_REFERENCE.md)** - Apex method documentation for developers
- **[Security Model](./SECURITY.md)** - Security architecture and compliance
- **[Troubleshooting](./TROUBLESHOOTING.md)** - Common issues and solutions

---

**Need Help?** Contact your Salesforce Administrator or submit an issue on GitHub.

**Last Updated**: 2026  
**Version**: 1.0  
**Author**: Rahul Gupta

# Troubleshooting Guide

Common issues, solutions, and debugging techniques for the User Permission Comparison Tool.

## Table of Contents
- [Quick Diagnostics](#quick-diagnostics)
- [Search Issues](#search-issues)
- [Comparison Issues](#comparison-issues)
- [Copy Operation Issues](#copy-operation-issues)
- [Remove Operation Issues](#remove-operation-issues)
- [Performance Issues](#performance-issues)
- [Error Messages](#error-messages)
- [Debug Mode](#debug-mode)
- [Support Resources](#support-resources)

## Quick Diagnostics

Run through this checklist first:

| Check | Expected | Fix |
|-------|----------|-----|
| ✅ Lightning Experience | Must be enabled | Switch from Classic |
| ✅ System Admin Profile | Required | Contact org admin |
| ✅ Component Visible | Shows on page | Add via App Builder |
| ✅ Browser Console | No errors | Clear cache, reload |
| ✅ API Version | 61.0+ | Verify metadata files |

---

## Search Issues

### Issue: Search Dropdown Doesn't Appear

**Symptoms**:
- Type in search box
- No dropdown appears after 300ms

**Causes & Solutions**:

1. **Less than 2 characters typed**
   - ✅ **Solution**: Type at least 2 characters

2. **No matching active users**
   - ✅ **Solution**: Try different search term
   - ✅ **Verify**: Check users exist and are active

3. **JavaScript error**
   - ✅ **Solution**: Open browser console (F12)
   - ✅ **Look for**: Red errors in console
   - ✅ **Fix**: Clear cache, hard reload (Ctrl+Shift+R)

4. **Network timeout**
   - ✅ **Solution**: Check Network tab in browser DevTools
   - ✅ **Look for**: Failed Apex calls
   - ✅ **Retry**: Wait a moment and try again

**Debug Steps**:
```javascript
// Open browser console, run:
console.log('Search term length:', document.querySelector('.typeahead-native-input').value.length);
```

---

### Issue: Search Returns No Results

**Symptoms**:
- Dropdown appears but shows no users
- Message: "No results found" (if implemented)

**Causes & Solutions**:

1. **No active users match**
   - ✅ **Solution**: Broaden search term
   - ✅ **Example**: Search "john" instead of "john.smith@company.com"

2. **FLS/Sharing restrictions**
   - ✅ **Check**: Do you have access to view users?
   - ✅ **Test**: Try searching for yourself
   - ✅ **Fix**: Contact admin to grant User object access

3. **All matching users inactive**
   - ✅ **Solution**: Reactivate user temporarily or search for active user

**Debug Query**:
```sql
-- Run in Dev Console to verify users exist
SELECT Id, Name, Username, Email, IsActive
FROM User
WHERE IsActive = true
AND (Name LIKE '%john%' OR Email LIKE '%john%' OR Username LIKE '%john%')
LIMIT 5
```

---

## Comparison Issues

### Issue: "Please provide between 2 and 5 valid User IDs"

**Symptoms**:
- Click "Compare Users"
- Error message appears

**Causes & Solutions**:

1. **Only 1 user selected**
   - ✅ **Solution**: Select at least 2 users from search results

2. **More than 5 users selected**
   - ✅ **Solution**: Remove users until 5 or fewer remain

3. **Duplicate user selected**
   - ✅ **Solution**: Each user can only be selected once
   - ✅ **Fix**: Clear duplicate and select different user

4. **Search term entered but user not selected**
   - ✅ **Solution**: Click on user in dropdown to select
   - ✅ **Verify**: User chip appears after selection

---

### Issue: Comparison Grid Shows No Permissions

**Symptoms**:
- Grid loads but all sections show "None assigned"
- User definitely has permissions in Setup

**Causes & Solutions**:

1. **User only has Profile permissions**
   - ✅ **Explanation**: Tool shows additive permissions only (PS, PSG, Queues, Groups)
   - ✅ **Profile permissions are inherited**: Not shown in this tool

2. **User has PermissionSet Groups only**
   - ✅ **Check**: PSG section should show assignments
   - ✅ **Note**: Individual PS inside PSG are NOT shown in PS section

3. **FLS prevents field access**
   - ✅ **Check**: Do you have FLS on PermissionSet.Label field?
   - ✅ **Test**: Try with System Administrator profile

4. **Sharing rule prevents user visibility**
   - ✅ **Check**: Can you see this user in Setup → Users?
   - ✅ **Fix**: Grant OWD or sharing rule access

---

### Issue: Grid Doesn't Refresh After Copy/Remove

**Symptoms**:
- Copy or Remove succeeds
- Grid still shows old data

**Causes & Solutions**:

1. **Browser cache issue**
   - ✅ **Solution**: Hard reload (Ctrl+Shift+R / Cmd+Shift+R)
   - ✅ **Verify**: Check if data updates

2. **JavaScript error after DML**
   - ✅ **Check**: Browser console for errors
   - ✅ **Solution**: Click "Clear" and re-run comparison

3. **Async refresh failed silently**
   - ✅ **Workaround**: Click "Clear", re-select users, compare again
   - ✅ **Report**: Note this as potential bug

---

## Copy Operation Issues

### Issue: "All users already have this item"

**Symptoms**:
- Click "Copy to →"
- All target checkboxes show "Already assigned" badge
- Apply button has no effect

**Cause**: All compared users already have the item

**Solutions**:
- ✅ **Expected behavior**: Nothing to copy
- ✅ **Verify**: Check other users outside comparison
- ✅ **Alternative**: Use Setup → Permission Sets to assign to additional users

---

### Issue: Copy Fails with DML Error

**Symptoms**:
- Click "Apply" in copy modal
- Error message: "Failed to copy PermissionSetAssignment: [error]"

**Common DML Errors & Solutions**:

1. **INSUFFICIENT_ACCESS_ON_CROSS_REFERENCE_ENTITY**
   ```
   You don't have the required permissions to assign this Permission Set
   ```
   - ✅ **Cause**: You lack "Assign Permission Sets" permission
   - ✅ **Solution**: Contact admin to grant this permission
   - ✅ **Required**: "Manage Users" or "Assign Permission Sets" system permission

2. **DUPLICATE_VALUE**
   ```
   Duplicate assignment detected
   ```
   - ✅ **Cause**: Pre-flight dedup failed (rare race condition)
   - ✅ **Solution**: Refresh and try again
   - ✅ **Verify**: Check if assignment actually exists

3. **FIELD_INTEGRITY_EXCEPTION**
   ```
   Permission Set Group requires valid configuration
   ```
   - ✅ **Cause**: PSG is misconfigured
   - ✅ **Solution**: Contact admin to review PSG setup
   - ✅ **Check**: Setup → Permission Set Groups

---

### Issue: Copy Partially Succeeds

**Symptoms**:
- Modal shows mixed results: some users copied, some skipped
- Not all expected users received the permission

**Causes & Solutions**:

1. **Some users already had the item**
   - ✅ **Expected**: Skipped count > 0 is normal
   - ✅ **Review**: Check outcome details per user

2. **PSG resolution failed for some**
   - ✅ **Rare**: PSG internal state issue
   - ✅ **Solution**: Try copying individual items instead of bulk

3. **Governor limits hit mid-transaction**
   - ✅ **Check**: Total items × users < 10,000 DML rows
   - ✅ **Solution**: Reduce number of items or targets

---

## Remove Operation Issues

### Issue: Remove Button Not Visible

**Symptoms**:
- Permission Set or PSG listed
- No "Remove" button appears

**Cause**: Managed Package Permission Set/PSG

**Explanation**:
- `isCustom = false` or `NamespacePrefix != null`
- Managed package permissions cannot be removed
- This is Salesforce platform behavior, not tool limitation

**Solutions**:
- ✅ **Alternative**: Uninstall the package (removes all package PS/PSG)
- ✅ **Override**: Not possible - managed package provider controls permissions

---

### Issue: Remove Confirmation Modal Won't Close

**Symptoms**:
- Click "Yes, Remove"
- Modal stays open
- No success/error message

**Causes & Solutions**:

1. **Network timeout**
   - ✅ **Check**: Browser Network tab for failed request
   - ✅ **Solution**: Retry or check internet connection

2. **JavaScript error**
   - ✅ **Check**: Browser console for errors
   - ✅ **Solution**: Reload page and try again

3. **Apex exception not caught**
   - ✅ **Check**: Setup → Debug Logs
   - ✅ **Enable**: User Debug logging for your admin user
   - ✅ **Retry**: Operation and review logs

---

### Issue: Remove Succeeds But Item Still Appears

**Symptoms**:
- Success message shows
- Item still visible in grid

**Causes & Solutions**:

1. **Grid didn't refresh**
   - ✅ **Solution**: Click "Clear" and re-run comparison
   - ✅ **Verify**: Item should be gone

2. **User has item via multiple paths**
   - ✅ **Example**: Direct PS assignment AND PS inside a PSG
   - ✅ **Explanation**: Removed direct assignment, but PSG assignment remains
   - ✅ **Solution**: Remove the PSG as well

3. **Browser cache**
   - ✅ **Solution**: Hard reload (Ctrl+Shift+R)

---

## Performance Issues

### Issue: Search is Slow (>2 seconds)

**Symptoms**:
- Type in search box
- Long delay before dropdown appears

**Causes & Solutions**:

1. **Large User table (>10,000 users)**
   - ✅ **Expected**: Some delay with large datasets
   - ✅ **Optimization**: Search with more specific terms
   - ✅ **Debounce**: 300ms delay is intentional

2. **Network latency**
   - ✅ **Check**: Browser Network tab
   - ✅ **Solution**: Check internet connection
   - ✅ **Alternative**: Use wired connection instead of WiFi

3. **Complex sharing rules**
   - ✅ **Cause**: `WITH SECURITY_ENFORCED` evaluates sharing
   - ✅ **Expected**: Slight delay with complex org security
   - ✅ **Cannot fix**: Security enforcement is required

---

### Issue: Comparison Grid Slow to Load

**Symptoms**:
- Click "Compare Users"
- Spinner shows for >5 seconds

**Causes & Solutions**:

1. **Users have many permissions**
   - ✅ **Expected**: 100+ PS per user takes longer
   - ✅ **Workaround**: Compare fewer users (2-3 instead of 5)

2. **Complex PSG hierarchy**
   - ✅ **Cause**: PSG resolution requires additional queries
   - ✅ **Expected**: Slight delay is normal

3. **Governor limit warnings**
   - ✅ **Check**: Browser console for warnings
   - ✅ **Solution**: Reduce number of users compared

---

## Error Messages

### "The same user has been selected more than once"

**Cause**: Duplicate user selection

**Solution**:
1. Clear the duplicate selection
2. Select a different user

---

### "Invalid itemType"

**Cause**: Incorrect parameter passed to Apex (developer error)

**Solution**:
1. Clear browser cache
2. Reload page
3. If persists, report as bug

---

### "Managed package Permission Sets cannot be removed"

**Cause**: Attempted to remove managed package PS

**Solution**:
- This is intentional protection
- Cannot be bypassed
- Uninstall package if PS must be removed

---

### "Failed to copy: UNABLE_TO_LOCK_ROW"

**Cause**: Salesforce row locking conflict

**Solution**:
1. Wait 30 seconds
2. Retry the operation
3. If persists, check if user is being edited elsewhere

---

### "Action succeeded but grid refresh failed"

**Cause**: Copy/Remove succeeded, but refresh query failed

**Solution**:
1. Operation was successful (check Setup Audit Trail)
2. Click "Clear"
3. Re-run comparison to see updated data

---

## Debug Mode

### Enable Debug Logging

1. **Setup → Debug Logs**
2. **Click "New"** under User Trace Flags
3. **Select your user**
4. **Start Date**: Now
5. **Expiration**: +1 hour
6. **Debug Level**: SFDC_DevConsole (or create custom with Apex=FINEST)
7. **Save**

### Run Operation & Review Logs

1. Perform the failing operation
2. **Setup → Debug Logs**
3. **Find most recent log** (sorted by Start Time)
4. **Download** or view in Dev Console
5. **Search for**:
   - `USER_DEBUG` - Your debug statements
   - `EXCEPTION` - Errors
   - `FATAL_ERROR` - Critical failures

### Key Log Indicators

```
// Successful query
SOQL_EXECUTE_BEGIN|[line]|SELECT Id FROM...
SOQL_EXECUTE_END|[rows]|Rows:5

// Failed query
EXCEPTION_THROWN|System.QueryException

// DML success
DML_BEGIN|[line]
DML_END|Rows:1

// DML failure
EXCEPTION_THROWN|System.DmlException
```

### Common Debug Patterns

```apex
// Add to Apex for debugging
System.debug('UserIds: ' + userIds);
System.debug('Query result count: ' + results.size());
System.debug('Error: ' + e.getMessage());
```

---

## Support Resources

### Self-Service

1. **Review Documentation**
   - [User Guide](./USER_GUIDE.md) - Step-by-step workflows
   - [API Reference](./API_REFERENCE.md) - Apex method details
   - [Architecture](./ARCHITECTURE.md) - System design
   - [Security](./SECURITY.md) - Security model

2. **Check Setup Audit Trail**
   - Setup → Setup Audit Trail
   - Filter by date and action type
   - Verify operation succeeded at platform level

3. **Browser DevTools**
   - F12 to open
   - Console tab for JavaScript errors
   - Network tab for Apex call failures

### Community Support

1. **GitHub Issues**
   - Search existing issues
   - Create new issue with details
   - Include error messages and screenshots

2. **Salesforce Stack Exchange**
   - Tag: [lightning-web-components]
   - Tag: [apex]
   - Provide code samples

### Professional Support

1. **Salesforce Support**
   - For platform-level issues
   - Governor limit questions
   - Security concerns

2. **Custom Development**
   - For feature requests
   - Custom integrations
   - Org-specific modifications

---

## Known Limitations

### By Design

| Limitation | Reason | Workaround |
|------------|--------|------------|
| **Max 5 users** | UI complexity, performance | Compare in batches |
| **No bulk remove** | Safety, precision control | Remove item-by-item |
| **Active users only** | Users must be functional | Reactivate temporarily |
| **No export** | Security, data sensitivity | Screenshot or manual notes |
| **Admin-only** | Privilege escalation risk | Grant admin access if needed |

### Platform Limitations

| Limitation | Reason | Workaround |
|------------|--------|------------|
| **Cannot remove managed PS/PSG** | Salesforce platform | Uninstall package |
| **Audit trail 6 months** | Standard retention | Enable Event Monitoring |
| **Lightning only** | LWC framework | Use Lightning Experience |
| **Profile PS not shown** | Not additive permissions | View in Setup → Users |

---

## Reporting Bugs

### Before Reporting

1. ✅ Check this troubleshooting guide
2. ✅ Search existing GitHub issues
3. ✅ Try in a scratch org (if possible)
4. ✅ Collect error messages and logs

### Bug Report Template

```markdown
**Component Version**: 1.0
**Salesforce API Version**: 66.0
**Browser**: Chrome 120 / Firefox 115 / etc.
**Org Type**: Production / Sandbox / Scratch

**Steps to Reproduce**:
1. Navigate to...
2. Select users...
3. Click...

**Expected Behavior**:
[What should happen]

**Actual Behavior**:
[What actually happens]

**Error Message** (if any):
```
[Paste error message here]
```

**Screenshots**:
[Attach screenshots]

**Debug Log** (if applicable):
[Attach or paste relevant log sections]

**Additional Context**:
[Any other relevant information]
```

---

## FAQ - Troubleshooting Edition

**Q: Component won't load at all**  
A: Check Lightning Experience is enabled, clear browser cache, verify API version 61.0+

**Q: Search works but comparison fails**  
A: Verify FLS on PermissionSet and Group objects, check SOQL query limits

**Q: Copy succeeds but user still can't access feature**  
A: Check Profile permissions, field-level security, sharing rules, and object-level permissions

**Q: Remove button visible but remove fails**  
A: Check Setup Audit Trail to see if operation actually failed or succeeded

**Q: Performance is terrible with 2 users**  
A: Check if users have 100+ permissions each, review org's sharing rule complexity

**Q: Modal won't open**  
A: Clear browser cache, check console for JavaScript errors, reload page

**Q: Data seems stale after refresh**  
A: Hard reload (Ctrl+Shift+R), clear all Salesforce cache, try incognito mode

**Q: Getting "UNKNOWN_EXCEPTION"**  
A: Enable debug logs, reproduce issue, review logs for actual error

---

## Advanced Debugging

### Using Salesforce Inspector

1. Install [Salesforce Inspector Chrome Extension](https://chrome.google.com/webstore)
2. Navigate to component page
3. Click Inspector icon
4. Use "Data Export" to query permissions directly
5. Compare with component results

### Using Dev Console

```apex
// Anonymous Apex to test getUserComparisonData
List<String> userIds = new List<String>{'005...', '005...'};
List<UserPermissionComparisonController.UserComparisonResult> results = 
    UserPermissionComparisonController.getUserComparisonData(userIds);
System.debug(JSON.serializePretty(results));
```

### Using Workbench

1. Navigate to [workbench.developerforce.com](https://workbench.developerforce.com)
2. Login to your org
3. **Queries → SOQL Query**
4. Test queries directly:

```sql
SELECT Id, AssigneeId, PermissionSetId, PermissionSet.Label
FROM PermissionSetAssignment
WHERE AssigneeId = '005...'
```

---

**Still having issues?** Open a GitHub issue with full details including error messages, screenshots, and debug logs.

**Last Updated**: 2026  
**Version**: 1.0  
**Author**: Rahul Gupta

/**
 * @description Controller for the User Permission Comparison LWC.
 *
 *              Public methods:
 *              1. getUserComparisonData       — reads PS, PSG, Queue, and Public Group
 *                                              assignments for 2–5 users (read-only).
 *              2. copyAccessToUsers           — copies a SINGLE item to one or more users.
 *              3. copyMultipleAccessToUsers   — copies MULTIPLE items of the same type
 *                                              to one or more users (Copy All section).
 *              4. removeAccessFromUser        — removes a SINGLE PS, PSG, Queue, or
 *                                              Public Group from a single user.
 *
 *              Security model:
 *              - with sharing           : respects running user's record visibility.
 *              - WITH SECURITY_ENFORCED : enforces FLS + CRUD at DB layer on every query.
 *              - Intended for System Administrators only.
 *
 *              Remove design decisions:
 *              - Item by item only — no bulk remove.
 *              - Managed package PS/PSG assignments are blocked in the LWC (IsCustom = false)
 *                so Apex never receives them. A guard is included here as a safety net.
 *              - Audit trail relies on Salesforce Setup Audit Trail — no custom object.
 *
 * @author      Rahul Gupta
 * @date        2026
 */
public with sharing class UserPermissionComparisonController {

    // =========================================================================
    // Inner wrapper classes
    // =========================================================================

    /** @description Top-level result object returned per user from getUserComparisonData. */
    public class UserComparisonResult {
        @AuraEnabled public UserSummary            user;
        @AuraEnabled public List<PermSetItem>      permissionSets      = new List<PermSetItem>();
        @AuraEnabled public List<PermSetGroupItem> permissionSetGroups = new List<PermSetGroupItem>();
        @AuraEnabled public List<GroupItem>        queues              = new List<GroupItem>();
        @AuraEnabled public List<GroupItem>        publicGroups        = new List<GroupItem>();
    }

    /** @description Basic user identifying information. */
    public class UserSummary {
        @AuraEnabled public String id;
        @AuraEnabled public String name;
        @AuraEnabled public String username;
        @AuraEnabled public String profileName;
    }

    /**
     * @description A directly assigned Permission Set (not via a PSG).
     *              isCustom = true means it is not from a managed package
     *              and can be removed. The LWC uses this to show/hide Remove button.
     */
    public class PermSetItem {
        @AuraEnabled public String  id;
        @AuraEnabled public String  label;
        @AuraEnabled public String  name;
        @AuraEnabled public String  description;
        @AuraEnabled public Boolean isCustom;   // false = managed package, Remove hidden in LWC
    }

    /**
     * @description A Permission Set Group assignment.
     *              isCustom = true means it can be removed.
     */
    public class PermSetGroupItem {
        @AuraEnabled public String  id;
        @AuraEnabled public String  masterLabel;
        @AuraEnabled public String  developerName;
        @AuraEnabled public String  description;
        @AuraEnabled public Boolean isCustom;
    }

    /** @description A Queue or Public Group membership. */
    public class GroupItem {
        @AuraEnabled public String id;
        @AuraEnabled public String name;
        @AuraEnabled public String developerName;
        @AuraEnabled public String type;    // 'Queue' or 'Regular'
        @AuraEnabled public String email;
    }

    /**
     * @description Result returned from both copy methods.
     *              Per-user outcomes allow the modal to show exactly what happened.
     */
    public class CopyResult {
        @AuraEnabled public Boolean               success;
        @AuraEnabled public String                message;
        @AuraEnabled public List<UserCopyOutcome> outcomes = new List<UserCopyOutcome>();
    }

    /** @description Per-user outcome inside a CopyResult. */
    public class UserCopyOutcome {
        @AuraEnabled public String  userId;
        @AuraEnabled public String  userName;
        @AuraEnabled public Integer copiedCount;
        @AuraEnabled public Integer skippedCount;
        @AuraEnabled public String  detail;
    }

    /**
     * @description Result returned from removeAccessFromUser.
     *              Simple success/message — remove is always a single record.
     */
    public class RemoveResult {
        @AuraEnabled public Boolean success;
        @AuraEnabled public String  message;
    }

    /**
     * @description A single user record returned from searchUsers.
     *              label and sublabel drive the typeahead dropdown display.
     */
    public class UserSearchResult {
        @AuraEnabled public String id;
        @AuraEnabled public String name;
        @AuraEnabled public String username;
        @AuraEnabled public String email;
        @AuraEnabled public String profileName;
        @AuraEnabled public String label;     // "Name · Username" — primary dropdown line
        @AuraEnabled public String sublabel;  // Email — secondary dropdown line
    }

    // =========================================================================
    // PUBLIC METHOD 1 — Read user comparison data
    // =========================================================================

    /**
     * @description Returns permission comparison data for 2–5 users.
     *              Marked cacheable=true — read only, no DML.
     *
     *              isCustom is now included on PS and PSG items so the LWC
     *              can hide the Remove button on managed package assignments.
     *
     * @param  userIds  List of 2–5 Salesforce User Ids (15 or 18 char).
     * @return          One UserComparisonResult per supplied User Id.
     * @throws AuraHandledException on invalid input.
     */
    @AuraEnabled(cacheable=true)
    public static List<UserComparisonResult> getUserComparisonData(List<String> userIds) {

        // ── Input validation ──────────────────────────────────────────────────
        if (userIds == null || userIds.size() < 2 || userIds.size() > 5) {
            throw new AuraHandledException(
                'Please provide between 2 and 5 valid User IDs for comparison.'
            );
        }

        Set<Id> validatedIds = new Set<Id>();
        for (String rawId : userIds) {
            try {
                Id sfId = (Id) rawId;
                if (sfId.getSObjectType() != Schema.User.SObjectType) {
                    throw new AuraHandledException('ID "' + rawId + '" is not a User ID.');
                }
                validatedIds.add(sfId);
            } catch (System.StringException e) {
                throw new AuraHandledException('"' + rawId + '" is not a valid Salesforce ID.');
            }
        }

        // ── Query 1: User base information ────────────────────────────────────
        Map<Id, User> usersMap = new Map<Id, User>([
            SELECT Id, Name, Username, Profile.Name
            FROM   User
            WHERE  Id IN :validatedIds
            WITH   SECURITY_ENFORCED
        ]);

        // ── Query 2: Direct Permission Set assignments ────────────────────────
        // IsCustom is included so the LWC can suppress Remove on managed package PS.
        // Exclude IsOwnedByProfile = true  → synthetic profile PS.
        // Exclude PermissionSetGroupId != null → PS pulled in via a PSG.
        Map<Id, List<PermSetItem>> psMap = new Map<Id, List<PermSetItem>>();
        for (PermissionSetAssignment psa : [
            SELECT AssigneeId,
                   PermissionSetId,
                   PermissionSet.Label,
                   PermissionSet.Name,
                   PermissionSet.Description,
                   PermissionSet.IsCustom
            FROM   PermissionSetAssignment
            WHERE  AssigneeId                         IN :validatedIds
            AND    PermissionSet.IsOwnedByProfile      = false
            AND    PermissionSet.PermissionSetGroupId  = null
            WITH   SECURITY_ENFORCED
            ORDER BY PermissionSet.Label ASC
        ]) {
            if (!psMap.containsKey(psa.AssigneeId)) {
                psMap.put(psa.AssigneeId, new List<PermSetItem>());
            }
            PermSetItem item = new PermSetItem();
            item.id          = psa.PermissionSetId;
            item.label       = psa.PermissionSet.Label;
            item.name        = psa.PermissionSet.Name;
            item.description = psa.PermissionSet.Description;
            item.isCustom    = psa.PermissionSet.IsCustom;
            psMap.get(psa.AssigneeId).add(item);
        }

        // ── Query 3: Permission Set Group assignments ─────────────────────────
        // PermissionSetGroup has no IsCustom field. We use NamespacePrefix instead:
        // a null NamespacePrefix means it is a custom (org-created) PSG that can
        // be removed. A non-null value means it belongs to a managed package.
        Map<Id, List<PermSetGroupItem>> psgMap = new Map<Id, List<PermSetGroupItem>>();
        for (PermissionSetAssignment psa : [
            SELECT AssigneeId,
                   PermissionSet.PermissionSetGroupId,
                   PermissionSet.PermissionSetGroup.MasterLabel,
                   PermissionSet.PermissionSetGroup.DeveloperName,
                   PermissionSet.PermissionSetGroup.Description,
                   PermissionSet.PermissionSetGroup.NamespacePrefix
            FROM   PermissionSetAssignment
            WHERE  AssigneeId                        IN :validatedIds
            AND    PermissionSet.IsOwnedByProfile     = false
            AND    PermissionSet.PermissionSetGroupId != null
            WITH   SECURITY_ENFORCED
            ORDER BY PermissionSet.PermissionSetGroup.MasterLabel ASC
        ]) {
            if (!psgMap.containsKey(psa.AssigneeId)) {
                psgMap.put(psa.AssigneeId, new List<PermSetGroupItem>());
            }
            PermSetGroupItem item = new PermSetGroupItem();
            item.id              = psa.PermissionSet.PermissionSetGroupId;
            item.masterLabel     = psa.PermissionSet.PermissionSetGroup.MasterLabel;
            item.developerName   = psa.PermissionSet.PermissionSetGroup.DeveloperName;
            item.description     = psa.PermissionSet.PermissionSetGroup.Description;
            // isCustom = true when NamespacePrefix is blank (org-created, removable)
            item.isCustom        = String.isBlank(psa.PermissionSet.PermissionSetGroup.NamespacePrefix);
            psgMap.get(psa.AssigneeId).add(item);
        }

        // ── Query 4: Queue and Public Group memberships ───────────────────────
        Map<Id, List<GroupItem>> groupMap = new Map<Id, List<GroupItem>>();
        for (GroupMember gm : [
            SELECT UserOrGroupId,
                   Group.Id,
                   Group.Name,
                   Group.DeveloperName,
                   Group.Type,
                   Group.Email
            FROM   GroupMember
            WHERE  UserOrGroupId IN :validatedIds
            AND    Group.Type    IN ('Queue', 'Regular')
            WITH   SECURITY_ENFORCED
            ORDER BY Group.Name ASC
        ]) {
            if (!groupMap.containsKey(gm.UserOrGroupId)) {
                groupMap.put(gm.UserOrGroupId, new List<GroupItem>());
            }
            GroupItem item     = new GroupItem();
            item.id            = gm.Group.Id;
            item.name          = gm.Group.Name;
            item.developerName = gm.Group.DeveloperName;
            item.type          = gm.Group.Type;
            item.email         = gm.Group.Email;
            groupMap.get(gm.UserOrGroupId).add(item);
        }

        // ── Assemble one result object per user ───────────────────────────────
        List<UserComparisonResult> results = new List<UserComparisonResult>();
        for (Id uid : validatedIds) {
            UserComparisonResult res = new UserComparisonResult();

            UserSummary summary = new UserSummary();
            if (usersMap.containsKey(uid)) {
                User u              = usersMap.get(uid);
                summary.id          = u.Id;
                summary.name        = u.Name;
                summary.username    = u.Username;
                summary.profileName = u.Profile != null ? u.Profile.Name : '';
            } else {
                summary.id   = uid;
                summary.name = 'User Not Found';
            }
            res.user = summary;

            res.permissionSets      = psMap.containsKey(uid)  ? psMap.get(uid)  : new List<PermSetItem>();
            res.permissionSetGroups = psgMap.containsKey(uid) ? psgMap.get(uid) : new List<PermSetGroupItem>();

            if (groupMap.containsKey(uid)) {
                for (GroupItem gi : groupMap.get(uid)) {
                    if (gi.type == 'Queue') {
                        res.queues.add(gi);
                    } else {
                        res.publicGroups.add(gi);
                    }
                }
            }

            results.add(res);
        }

        return results;
    }

    // =========================================================================
    // PUBLIC METHOD 1b — Non-cacheable refresh (used after copy / remove DML)
    // =========================================================================

    /**
     * @description Identical to getUserComparisonData but WITHOUT cacheable=true.
     *
     *              Why this exists:
     *              @AuraEnabled(cacheable=true) causes Salesforce to return a cached
     *              response when called with the same parameters. After a copy or
     *              remove operation the grid must show fresh data, so _refreshGrid()
     *              in the LWC calls this method instead of the cached one.
     *
     * @param  userIds  List of 2–5 Salesforce User Ids.
     * @return          One UserComparisonResult per supplied User Id.
     */
    @AuraEnabled
    public static List<UserComparisonResult> getUserComparisonDataRefresh(List<String> userIds) {
        // Delegate entirely to the shared read logic — no duplication
        return getUserComparisonData(userIds);
    }

    // =========================================================================
    // PUBLIC METHOD 1c — User typeahead search
    // =========================================================================

    /**
     * @description Searches active users by Name, Email, or Username.
     *              Called on every keystroke (debounced in LWC) to power the
     *              typeahead lookup that replaces the raw ID input fields.
     *
     *              Search rules:
     *              - Matches Name, Email, OR Username containing the search term
     *                (case-insensitive LIKE with leading + trailing wildcard).
     *              - Returns at most 5 results to keep the dropdown concise.
     *              - Only active users (IsActive = true) are returned.
     *              - Results ordered by Name ascending for predictable display.
     *
     * @param  searchTerm  The string the admin typed — min 2 chars enforced
     *                     in the LWC before this method is called.
     * @return             List of UserSearchResult — max 5 records.
     */
    @AuraEnabled(cacheable=true)
    public static List<UserSearchResult> searchUsers(String searchTerm) {
        if (String.isBlank(searchTerm) || searchTerm.trim().length() < 2) {
            return new List<UserSearchResult>();
        }

        // Wrap term in wildcards for a contains-style LIKE match
        String term = '%' + String.escapeSingleQuotes(searchTerm.trim()) + '%';

        // Running user is included — admins may legitimately compare their
        // own access against other users. No exclusion needed here.
        List<User> users = [
            SELECT Id, Name, Username, Email, Profile.Name
            FROM   User
            WHERE  IsActive = true
            AND    (
                Name     LIKE :term
                OR Email    LIKE :term
                OR Username LIKE :term
            )
            WITH   SECURITY_ENFORCED
            ORDER BY Name ASC
            LIMIT  5
        ];

        List<UserSearchResult> results = new List<UserSearchResult>();
        for (User u : users) {
            UserSearchResult r = new UserSearchResult();
            r.id          = u.Id;
            r.name        = u.Name;
            r.username    = u.Username;
            r.email       = u.Email;
            r.profileName = u.Profile != null ? u.Profile.Name : '';
            // Display label shown in the dropdown — name + username for clarity
            r.label       = u.Name + ' · ' + u.Username;
            r.sublabel    = u.Email;
            results.add(r);
        }
        return results;
    }

    // =========================================================================
    // PUBLIC METHOD 2 — Copy a SINGLE access item to target users
    // =========================================================================

    /**
     * @description Copies one PS, PSG, Queue, or Public Group to one or more
     *              target users using an atomic transaction with pre-flight dedup.
     *
     * @param  itemId         Id of the item to copy.
     * @param  itemType       'PermissionSet' | 'PermissionSetGroup' | 'Queue' | 'PublicGroup'.
     * @param  targetUserIds  List of User Ids to copy the item to.
     * @return                CopyResult with per-user outcomes.
     */
    @AuraEnabled
    public static CopyResult copyAccessToUsers(
        String       itemId,
        String       itemType,
        List<String> targetUserIds
    ) {
        validateCopyInput(itemId, itemType, targetUserIds);
        Set<Id>         targetIds = castAndValidateUserIds(targetUserIds);
        Map<Id, String> nameMap   = fetchUserNames(targetIds);

        if (itemType == 'PermissionSet' || itemType == 'PermissionSetGroup') {
            return handlePermSetCopy(new List<String>{ itemId }, itemType, targetIds, nameMap);
        }
        return handleGroupMemberCopy(new List<String>{ itemId }, targetIds, nameMap);
    }

    // =========================================================================
    // PUBLIC METHOD 3 — Copy MULTIPLE access items to target users (Copy All)
    // =========================================================================

    /**
     * @description Copies multiple items of the same type to one or more target
     *              users in a single atomic transaction.
     *
     * @param  itemIds        List of Ids of the items to copy (all same type).
     * @param  itemType       'PermissionSet' | 'PermissionSetGroup' | 'Queue' | 'PublicGroup'.
     * @param  targetUserIds  List of User Ids to copy all items to.
     * @return                CopyResult with per-user outcomes.
     */
    @AuraEnabled
    public static CopyResult copyMultipleAccessToUsers(
        List<String> itemIds,
        String       itemType,
        List<String> targetUserIds
    ) {
        if (itemIds == null || itemIds.isEmpty()) {
            throw new AuraHandledException('At least one item ID is required.');
        }
        if (String.isBlank(itemType)) {
            throw new AuraHandledException('itemType is required.');
        }

        Set<String> validTypes = new Set<String>{
            'PermissionSet', 'PermissionSetGroup', 'Queue', 'PublicGroup'
        };
        if (!validTypes.contains(itemType)) {
            throw new AuraHandledException('Invalid itemType: "' + itemType + '".');
        }
        if (targetUserIds == null || targetUserIds.isEmpty()) {
            throw new AuraHandledException('At least one target User ID is required.');
        }

        Set<Id>         targetIds = castAndValidateUserIds(targetUserIds);
        Map<Id, String> nameMap   = fetchUserNames(targetIds);

        if (itemType == 'PermissionSet' || itemType == 'PermissionSetGroup') {
            return handlePermSetCopy(itemIds, itemType, targetIds, nameMap);
        }
        return handleGroupMemberCopy(itemIds, targetIds, nameMap);
    }

    // =========================================================================
    // PUBLIC METHOD 4 — Remove a SINGLE access item from a user
    // =========================================================================

    /**
     * @description Removes one PS, PSG, Queue, or Public Group from a single user.
     *
     *              Flow:
     *              1. Validate inputs.
     *              2. Guard against managed package PS/PSG removal attempts.
     *              3. Query the existing assignment/membership record.
     *              4. If not found, return a clear "already removed" message.
     *              5. Atomic delete — single record.
     *              6. Return RemoveResult with success flag and message.
     *
     *              Audit trail: Salesforce Setup Audit Trail records every
     *              PermissionSetAssignment and GroupMember deletion automatically.
     *              No custom object is required.
     *
     * @param  itemId    Id of the PS, PSG, Queue, or Public Group to remove.
     * @param  itemType  'PermissionSet' | 'PermissionSetGroup' | 'Queue' | 'PublicGroup'.
     * @param  userId    Id of the User to remove the item from.
     * @return           RemoveResult with success flag and message.
     * @throws AuraHandledException on invalid input, managed package guard, or DML failure.
     */
    @AuraEnabled
    public static RemoveResult removeAccessFromUser(
        String itemId,
        String itemType,
        String userId
    ) {
        // ── Input validation ──────────────────────────────────────────────────
        if (String.isBlank(itemId) || String.isBlank(itemType) || String.isBlank(userId)) {
            throw new AuraHandledException('itemId, itemType, and userId are all required.');
        }

        Set<String> validTypes = new Set<String>{
            'PermissionSet', 'PermissionSetGroup', 'Queue', 'PublicGroup'
        };
        if (!validTypes.contains(itemType)) {
            throw new AuraHandledException('Invalid itemType: "' + itemType + '".');
        }

        // Cast and validate the user ID
        Id targetUserId;
        try {
            targetUserId = (Id) userId;
            if (targetUserId.getSObjectType() != Schema.User.SObjectType) {
                throw new AuraHandledException('userId "' + userId + '" is not a User ID.');
            }
        } catch (System.StringException e) {
            throw new AuraHandledException('"' + userId + '" is not a valid Salesforce ID.');
        }

        // ── Managed package guard ─────────────────────────────────────────────
        // Managed package PS and PSG assignments (IsCustom = false) cannot be
        // removed via DML — Salesforce throws a MIXED_DML or package error.
        // The LWC hides the Remove button for these, but we guard here as a
        // safety net in case the method is called directly via API.
        if (itemType == 'PermissionSet' || itemType == 'PermissionSetGroup') {
            guardAgainstManagedPackageRemoval(itemId, itemType);
        }

        // ── Delegate to the correct remove handler ────────────────────────────
        if (itemType == 'PermissionSet' || itemType == 'PermissionSetGroup') {
            return handlePermSetRemove(itemId, itemType, targetUserId);
        }
        return handleGroupMemberRemove(itemId, targetUserId);
    }

    // =========================================================================
    // PRIVATE METHOD — Handle Permission Set / PSG remove
    // =========================================================================

    /**
     * @description Removes a PS or PSG assignment from a single user.
     *              For PSGs, resolves the internal mutable PS ID first.
     *
     * @param  itemId        PS Id or PSG Id.
     * @param  itemType      'PermissionSet' or 'PermissionSetGroup'.
     * @param  targetUserId  User to remove the assignment from.
     * @return               RemoveResult.
     */
    private static RemoveResult handlePermSetRemove(
        String itemId,
        String itemType,
        Id     targetUserId
    ) {
        // Resolve PSG to its internal mutable PS — same logic as copy
        Id permSetIdToRemove;
        if (itemType == 'PermissionSetGroup') {
            permSetIdToRemove = resolvePermSetIdForPSG(itemId);
            if (permSetIdToRemove == null) {
                throw new AuraHandledException(
                    'Could not resolve the internal Permission Set for this PSG. ' +
                    'Ensure the PSG exists and is active.'
                );
            }
        } else {
            permSetIdToRemove = (Id) itemId;
        }

        // Query the existing assignment record
        List<PermissionSetAssignment> existing = [
            SELECT Id
            FROM   PermissionSetAssignment
            WHERE  AssigneeId      = :targetUserId
            AND    PermissionSetId = :permSetIdToRemove
            WITH   SECURITY_ENFORCED
            LIMIT  1
        ];

        RemoveResult result = new RemoveResult();

        // Assignment not found — already removed or never existed
        if (existing.isEmpty()) {
            result.success = true;
            result.message = 'This ' + itemType + ' was not assigned to this user. No changes made.';
            return result;
        }

        // Atomic delete — single record
        try {
            delete existing[0];
            result.success = true;
            result.message = itemType + ' successfully removed.';
        } catch (DmlException e) {
            throw new AuraHandledException(
                'Failed to remove ' + itemType + ': ' + e.getDmlMessage(0)
            );
        }

        return result;
    }

    // =========================================================================
    // PRIVATE METHOD — Handle Queue / Public Group membership remove
    // =========================================================================

    /**
     * @description Removes a Queue or Public Group membership from a single user.
     *
     * @param  groupId       Id of the Queue or Public Group.
     * @param  targetUserId  User to remove from the group.
     * @return               RemoveResult.
     */
    private static RemoveResult handleGroupMemberRemove(
        String groupId,
        Id     targetUserId
    ) {
        Id groupIdCast = (Id) groupId;

        // Query the existing GroupMember record
        List<GroupMember> existing = [
            SELECT Id
            FROM   GroupMember
            WHERE  UserOrGroupId = :targetUserId
            AND    GroupId       = :groupIdCast
            WITH   SECURITY_ENFORCED
            LIMIT  1
        ];

        RemoveResult result = new RemoveResult();

        if (existing.isEmpty()) {
            result.success = true;
            result.message = 'This user is not a member of this group. No changes made.';
            return result;
        }

        try {
            delete existing[0];
            result.success = true;
            result.message = 'Group membership successfully removed.';
        } catch (DmlException e) {
            throw new AuraHandledException(
                'Failed to remove group membership: ' + e.getDmlMessage(0)
            );
        }

        return result;
    }

    // =========================================================================
    // PRIVATE METHOD — Managed package removal guard
    // =========================================================================

    /**
     * @description Throws AuraHandledException if the PS or PSG being removed
     *              belongs to a managed package (IsCustom = false).
     *              The LWC already hides the Remove button for these, but this
     *              guard ensures the method cannot be abused via direct API calls.
     *
     * @param  itemId    PS Id or PSG Id.
     * @param  itemType  'PermissionSet' or 'PermissionSetGroup'.
     */
    private static void guardAgainstManagedPackageRemoval(String itemId, String itemType) {
        if (itemType == 'PermissionSet') {
            List<PermissionSet> ps = [
                SELECT Id, IsCustom
                FROM   PermissionSet
                WHERE  Id = :itemId
                WITH   SECURITY_ENFORCED
                LIMIT  1
            ];
            if (!ps.isEmpty() && !ps[0].IsCustom) {
                throw new AuraHandledException(
                    'Managed package Permission Sets cannot be removed via this tool.'
                );
            }
        } else if (itemType == 'PermissionSetGroup') {
            // PermissionSetGroup has no IsCustom field — use NamespacePrefix instead.
            // A non-blank NamespacePrefix means it belongs to a managed package.
            List<PermissionSetGroup> psg = [
                SELECT Id, NamespacePrefix
                FROM   PermissionSetGroup
                WHERE  Id = :itemId
                WITH   SECURITY_ENFORCED
                LIMIT  1
            ];
            if (!psg.isEmpty() && String.isNotBlank(psg[0].NamespacePrefix)) {
                throw new AuraHandledException(
                    'Managed package Permission Set Groups cannot be removed via this tool.'
                );
            }
        }
    }

    // =========================================================================
    // PRIVATE METHOD — Handle Permission Set / PSG copy (single or multiple)
    // =========================================================================

    /**
     * @description Handles copy logic for PS and PSG.
     *              Accepts a list so it serves both copyAccessToUsers (list of 1)
     *              and copyMultipleAccessToUsers (list of N).
     */
    private static CopyResult handlePermSetCopy(
        List<String>    itemIds,
        String          itemType,
        Set<Id>         targetIds,
        Map<Id, String> userNameMap
    ) {
        // Resolve PSG IDs to their internal mutable PS IDs
        List<Id> permSetIdsToAssign = new List<Id>();
        for (String rawId : itemIds) {
            if (itemType == 'PermissionSetGroup') {
                Id resolved = resolvePermSetIdForPSG(rawId);
                if (resolved == null) {
                    throw new AuraHandledException(
                        'Could not resolve internal PS for PSG ID: ' + rawId
                    );
                }
                permSetIdsToAssign.add(resolved);
            } else {
                permSetIdsToAssign.add((Id) rawId);
            }
        }

        Set<Id> permSetIdSet = new Set<Id>(permSetIdsToAssign);

        // Pre-flight: composite key "userId|permSetId" for O(1) dedup lookup
        Set<String> existingKeys = new Set<String>();
        for (PermissionSetAssignment existing : [
            SELECT AssigneeId, PermissionSetId
            FROM   PermissionSetAssignment
            WHERE  AssigneeId      IN :targetIds
            AND    PermissionSetId IN :permSetIdSet
            WITH   SECURITY_ENFORCED
        ]) {
            existingKeys.add(existing.AssigneeId + '|' + existing.PermissionSetId);
        }

        Map<Id, Integer> copiedPerUser  = initCountMap(targetIds);
        Map<Id, Integer> skippedPerUser = initCountMap(targetIds);

        List<PermissionSetAssignment> toInsert = new List<PermissionSetAssignment>();
        for (Id uid : targetIds) {
            for (Id psId : permSetIdsToAssign) {
                String key = uid + '|' + psId;
                if (existingKeys.contains(key)) {
                    skippedPerUser.put(uid, skippedPerUser.get(uid) + 1);
                } else {
                    toInsert.add(new PermissionSetAssignment(
                        AssigneeId      = uid,
                        PermissionSetId = psId
                    ));
                    copiedPerUser.put(uid, copiedPerUser.get(uid) + 1);
                }
            }
        }

        return executeInsertAndBuildResult(
            toInsert, targetIds, copiedPerUser, skippedPerUser,
            userNameMap, itemType, 'PermissionSetAssignment'
        );
    }

    // =========================================================================
    // PRIVATE METHOD — Handle Queue / Public Group copy (single or multiple)
    // =========================================================================

    /**
     * @description Handles copy logic for Queue and Public Group memberships.
     *              Both types use GroupMember — logic is identical for both.
     */
    private static CopyResult handleGroupMemberCopy(
        List<String>    groupIds,
        Set<Id>         targetIds,
        Map<Id, String> userNameMap
    ) {
        Set<Id> groupIdSet = new Set<Id>();
        for (String rawId : groupIds) {
            groupIdSet.add((Id) rawId);
        }

        Set<String> existingKeys = new Set<String>();
        for (GroupMember existing : [
            SELECT UserOrGroupId, GroupId
            FROM   GroupMember
            WHERE  UserOrGroupId IN :targetIds
            AND    GroupId       IN :groupIdSet
            WITH   SECURITY_ENFORCED
        ]) {
            existingKeys.add(existing.UserOrGroupId + '|' + existing.GroupId);
        }

        Map<Id, Integer> copiedPerUser  = initCountMap(targetIds);
        Map<Id, Integer> skippedPerUser = initCountMap(targetIds);

        List<GroupMember> toInsert = new List<GroupMember>();
        for (Id uid : targetIds) {
            for (Id gId : groupIdSet) {
                String key = uid + '|' + gId;
                if (existingKeys.contains(key)) {
                    skippedPerUser.put(uid, skippedPerUser.get(uid) + 1);
                } else {
                    toInsert.add(new GroupMember(
                        UserOrGroupId = uid,
                        GroupId       = gId
                    ));
                    copiedPerUser.put(uid, copiedPerUser.get(uid) + 1);
                }
            }
        }

        return executeInsertAndBuildResult(
            toInsert, targetIds, copiedPerUser, skippedPerUser,
            userNameMap, 'Group Membership', 'GroupMember'
        );
    }

    // =========================================================================
    // PRIVATE METHOD — Execute atomic insert and build CopyResult
    // =========================================================================

    private static CopyResult executeInsertAndBuildResult(
        List<SObject>    toInsert,
        Set<Id>          targetIds,
        Map<Id, Integer> copiedPerUser,
        Map<Id, Integer> skippedPerUser,
        Map<Id, String>  userNameMap,
        String           itemTypeLabel,
        String           objectLabel
    ) {
        CopyResult result = new CopyResult();
        result.outcomes   = buildOutcomes(targetIds, copiedPerUser, skippedPerUser, userNameMap);

        if (toInsert.isEmpty()) {
            result.success = true;
            result.message = 'All selected users already have all selected items. No changes were made.';
            return result;
        }

        try {
            insert toInsert;
            Integer totalCopied = 0;
            for (Integer c : copiedPerUser.values()) { totalCopied += c; }
            result.success = true;
            result.message = totalCopied + ' ' + itemTypeLabel + ' assignment(s) successfully copied.';
        } catch (DmlException e) {
            throw new AuraHandledException(
                'Failed to copy ' + objectLabel + ': ' + e.getDmlMessage(0)
            );
        }

        return result;
    }

    // =========================================================================
    // PRIVATE METHOD — Resolve internal mutable PS for a PSG
    // =========================================================================

    /**
     * @description Salesforce requires assigning/removing the internal mutable
     *              PermissionSet owned by a PSG — not the PSG Id itself.
     *
     * @param  psgId  PermissionSetGroup Id.
     * @return        Internal mutable PermissionSet Id, or null if not found.
     */
    private static Id resolvePermSetIdForPSG(String psgId) {
        List<PermissionSet> owned = [
            SELECT Id
            FROM   PermissionSet
            WHERE  PermissionSetGroupId = :psgId
            AND    IsOwnedByProfile     = false
            WITH   SECURITY_ENFORCED
            LIMIT  1
        ];
        return owned.isEmpty() ? null : owned[0].Id;
    }

    // =========================================================================
    // PRIVATE HELPERS — shared utilities
    // =========================================================================

    /** @description Initialises a userId → 0 count map for outcome tracking. */
    private static Map<Id, Integer> initCountMap(Set<Id> ids) {
        Map<Id, Integer> m = new Map<Id, Integer>();
        for (Id id : ids) { m.put(id, 0); }
        return m;
    }

    /** @description Builds per-user outcome objects for the CopyResult. */
    private static List<UserCopyOutcome> buildOutcomes(
        Set<Id>          targetIds,
        Map<Id, Integer> copiedPerUser,
        Map<Id, Integer> skippedPerUser,
        Map<Id, String>  userNameMap
    ) {
        List<UserCopyOutcome> outcomes = new List<UserCopyOutcome>();
        for (Id uid : targetIds) {
            Integer copied  = copiedPerUser.containsKey(uid)  ? copiedPerUser.get(uid)  : 0;
            Integer skipped = skippedPerUser.containsKey(uid) ? skippedPerUser.get(uid) : 0;
            UserCopyOutcome o = new UserCopyOutcome();
            o.userId       = uid;
            o.userName     = userNameMap.containsKey(uid) ? userNameMap.get(uid) : String.valueOf(uid);
            o.copiedCount  = copied;
            o.skippedCount = skipped;
            o.detail       = copied + ' copied' +
                             (skipped > 0 ? ', ' + skipped + ' already assigned (skipped)' : '');
            outcomes.add(o);
        }
        return outcomes;
    }

    /** @description Shared input validation for copyAccessToUsers. */
    private static void validateCopyInput(
        String       itemId,
        String       itemType,
        List<String> targetUserIds
    ) {
        if (String.isBlank(itemId)) {
            throw new AuraHandledException('itemId is required.');
        }
        if (String.isBlank(itemType)) {
            throw new AuraHandledException('itemType is required.');
        }
        Set<String> validTypes = new Set<String>{
            'PermissionSet', 'PermissionSetGroup', 'Queue', 'PublicGroup'
        };
        if (!validTypes.contains(itemType)) {
            throw new AuraHandledException('Invalid itemType: "' + itemType + '".');
        }
        if (targetUserIds == null || targetUserIds.isEmpty()) {
            throw new AuraHandledException('At least one target User ID is required.');
        }
    }

    /** @description Casts and validates a list of raw ID strings to Set<Id>. */
    private static Set<Id> castAndValidateUserIds(List<String> rawIds) {
        Set<Id> result = new Set<Id>();
        for (String rawId : rawIds) {
            try {
                Id sfId = (Id) rawId;
                if (sfId.getSObjectType() != Schema.User.SObjectType) {
                    throw new AuraHandledException('ID "' + rawId + '" is not a User ID.');
                }
                result.add(sfId);
            } catch (System.StringException e) {
                throw new AuraHandledException('"' + rawId + '" is not a valid Salesforce ID.');
            }
        }
        return result;
    }

    /** @description Fetches User Name for each Id in one SOQL query. */
    private static Map<Id, String> fetchUserNames(Set<Id> userIds) {
        Map<Id, String> nameMap = new Map<Id, String>();
        for (User u : [
            SELECT Id, Name
            FROM   User
            WHERE  Id IN :userIds
            WITH   SECURITY_ENFORCED
        ]) {
            nameMap.put(u.Id, u.Name);
        }
        return nameMap;
    }
}
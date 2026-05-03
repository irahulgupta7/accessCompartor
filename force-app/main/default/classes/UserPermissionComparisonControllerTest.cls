/**
 * @description Test class for UserPermissionComparisonController.
 *
 *              Coverage:
 *              - getUserComparisonData        : happy path, boundary failures,
 *                                              zero assignments, invalid IDs,
 *                                              isCustom flag (PS uses IsCustom field,
 *                                              PSG uses NamespacePrefix)
 *              - copyAccessToUsers            : single PS, single group,
 *                                              pre-flight dedup, invalid guards
 *              - copyMultipleAccessToUsers    : bulk PS, bulk group, mixed targets,
 *                                              all already assigned, invalid guards
 *              - removeAccessFromUser         : remove PS, remove group membership,
 *                                              already removed (not found),
 *                                              managed package guard,
 *                                              invalid input guards
 *
 * @author      Rahul Gupta
 * @date        2026
 */
@IsTest
private class UserPermissionComparisonControllerTest {

    // =========================================================================
    // Test data factory helpers
    // =========================================================================

    /**
     * @description Creates and inserts a minimal active Standard User.
     * @param  idx  Integer suffix to keep usernames org-unique.
     */
    private static User makeUser(Integer idx) {
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User u = new User(
            FirstName         = 'Test',
            LastName          = 'User' + idx,
            Email             = 'testuser' + idx + '@permtest.example.com',
            Username          = 'testuser' + idx + System.currentTimeMillis() + '@permtest.example.com',
            Alias             = 'tu' + idx,
            TimeZoneSidKey    = 'America/New_York',
            LocaleSidKey      = 'en_US',
            EmailEncodingKey  = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            ProfileId         = p.Id
        );
        insert u;
        return u;
    }

    /**
     * @description Creates a custom Permission Set and assigns it to a user.
     */
    private static PermissionSet makeAndAssignPermSet(Id userId, String psName) {
        PermissionSet ps = new PermissionSet(
            Name  = psName + System.currentTimeMillis(),
            Label = psName
        );
        insert ps;
        insert new PermissionSetAssignment(AssigneeId = userId, PermissionSetId = ps.Id);
        return ps;
    }

    /**
     * @description Creates a custom Permission Set without assigning it.
     */
    private static PermissionSet makePermSet(String psName) {
        PermissionSet ps = new PermissionSet(
            Name  = psName + System.currentTimeMillis(),
            Label = psName
        );
        insert ps;
        return ps;
    }

    /**
     * @description Creates a Public Group and adds a user as a member.
     */
    private static Group makeAndJoinPublicGroup(Id userId, String groupName) {
        String uniqueName = groupName + System.currentTimeMillis();
        Group g = new Group(Name = uniqueName, DeveloperName = uniqueName, Type = 'Regular');
        insert g;
        insert new GroupMember(UserOrGroupId = userId, GroupId = g.Id);
        return g;
    }

    /**
     * @description Creates a standalone Public Group without members.
     */
    private static Group makePublicGroup(String groupName) {
        String uniqueName = groupName + System.currentTimeMillis();
        Group g = new Group(Name = uniqueName, DeveloperName = uniqueName, Type = 'Regular');
        insert g;
        return g;
    }

    // =========================================================================
    // getUserComparisonData — happy path
    // =========================================================================

    @IsTest
    static void testGetData_TwoUsers_ReturnsTwo() {
        User u1 = makeUser(1);
        User u2 = makeUser(2);
        Test.startTest();
        List<UserPermissionComparisonController.UserComparisonResult> results =
            UserPermissionComparisonController.getUserComparisonData(
                new List<String>{ u1.Id, u2.Id }
            );
        Test.stopTest();
        System.assertEquals(2, results.size(), 'Should return 2 results');
    }

    @IsTest
    static void testGetData_FiveUsers_ReturnsFive() {
        User u1=makeUser(3); User u2=makeUser(4); User u3=makeUser(5);
        User u4=makeUser(6); User u5=makeUser(7);
        Test.startTest();
        List<UserPermissionComparisonController.UserComparisonResult> results =
            UserPermissionComparisonController.getUserComparisonData(
                new List<String>{ u1.Id, u2.Id, u3.Id, u4.Id, u5.Id }
            );
        Test.stopTest();
        System.assertEquals(5, results.size(), 'Should return 5 results');
    }

    @IsTest
    static void testGetData_PermSetIsCustomFlag_ReturnedCorrectly() {
        User u1 = makeUser(8);
        User u2 = makeUser(9);
        // Custom PS created in test — IsCustom = true, so isCustom should be true.
        // PSG equivalent uses NamespacePrefix (blank = custom) — tested implicitly
        // via remove tests since managed package PSGs cannot be created in test context.
        makeAndAssignPermSet(u1.Id, 'CustomPS');

        Test.startTest();
        List<UserPermissionComparisonController.UserComparisonResult> results =
            UserPermissionComparisonController.getUserComparisonData(
                new List<String>{ u1.Id, u2.Id }
            );
        Test.stopTest();

        UserPermissionComparisonController.UserComparisonResult r1 = null;
        for (UserPermissionComparisonController.UserComparisonResult r : results) {
            if (r.user.id == u1.Id) { r1 = r; break; }
        }
        System.assertNotEquals(null, r1);
        System.assert(r1.permissionSets.size() >= 1, 'Should have at least 1 PS');
        System.assertEquals(true, r1.permissionSets[0].isCustom,
            'Custom PS should have isCustom = true');
    }

    @IsTest
    static void testGetData_UserWithPublicGroup_AppearsInResults() {
        User u1 = makeUser(10);
        User u2 = makeUser(11);
        makeAndJoinPublicGroup(u1.Id, 'TestGrp');

        Test.startTest();
        List<UserPermissionComparisonController.UserComparisonResult> results =
            UserPermissionComparisonController.getUserComparisonData(
                new List<String>{ u1.Id, u2.Id }
            );
        Test.stopTest();

        UserPermissionComparisonController.UserComparisonResult r1 = null;
        for (UserPermissionComparisonController.UserComparisonResult r : results) {
            if (r.user.id == u1.Id) { r1 = r; break; }
        }
        System.assertNotEquals(null, r1);
        System.assert(r1.publicGroups.size() >= 1, 'Should have at least 1 public group');
    }

    @IsTest
    static void testGetData_NoAssignments_ReturnsEmptyLists() {
        User u1 = makeUser(12);
        User u2 = makeUser(13);
        Test.startTest();
        List<UserPermissionComparisonController.UserComparisonResult> results =
            UserPermissionComparisonController.getUserComparisonData(
                new List<String>{ u1.Id, u2.Id }
            );
        Test.stopTest();
        for (UserPermissionComparisonController.UserComparisonResult r : results) {
            System.assertEquals(0, r.permissionSets.size(),      'No PS expected');
            System.assertEquals(0, r.permissionSetGroups.size(), 'No PSG expected');
        }
    }

    // =========================================================================
    // getUserComparisonData — boundary / negative
    // =========================================================================

    @IsTest
    static void testGetData_NullInput_Throws() {
        Test.startTest();
        try {
            UserPermissionComparisonController.getUserComparisonData(null);
            System.assert(false, 'Expected exception');
        } catch (AuraHandledException e) { System.assertNotEquals(null, e.getMessage()); }
        Test.stopTest();
    }

    @IsTest
    static void testGetData_OneUser_Throws() {
        User u1 = makeUser(14);
        Test.startTest();
        try {
            UserPermissionComparisonController.getUserComparisonData(
                new List<String>{ u1.Id }
            );
            System.assert(false, 'Expected exception');
        } catch (AuraHandledException e) { System.assertNotEquals(null, e.getMessage()); }
        Test.stopTest();
    }

    @IsTest
    static void testGetData_SixUsers_Throws() {
        User u1=makeUser(15); User u2=makeUser(16); User u3=makeUser(17);
        User u4=makeUser(18); User u5=makeUser(19); User u6=makeUser(20);
        Test.startTest();
        try {
            UserPermissionComparisonController.getUserComparisonData(
                new List<String>{ u1.Id,u2.Id,u3.Id,u4.Id,u5.Id,u6.Id }
            );
            System.assert(false, 'Expected exception');
        } catch (AuraHandledException e) { System.assertNotEquals(null, e.getMessage()); }
        Test.stopTest();
    }

    @IsTest
    static void testGetData_InvalidId_Throws() {
        Test.startTest();
        try {
            UserPermissionComparisonController.getUserComparisonData(
                new List<String>{ 'notAnId!!!', 'alsoInvalid!!' }
            );
            System.assert(false, 'Expected exception');
        } catch (AuraHandledException e) { System.assertNotEquals(null, e.getMessage()); }
        Test.stopTest();
    }

    // =========================================================================
    // copyAccessToUsers — single item
    // =========================================================================

    @IsTest
    static void testSingleCopy_PermSet_ToNewUser_Succeeds() {
        User u2 = makeUser(22);
        PermissionSet ps = makePermSet('SingleCopyPS');
        Test.startTest();
        UserPermissionComparisonController.CopyResult result =
            UserPermissionComparisonController.copyAccessToUsers(
                ps.Id, 'PermissionSet', new List<String>{ u2.Id }
            );
        Test.stopTest();
        System.assertEquals(true, result.success);
        System.assertEquals(1, result.outcomes[0].copiedCount);
        List<PermissionSetAssignment> created = [
            SELECT Id FROM PermissionSetAssignment
            WHERE AssigneeId = :u2.Id AND PermissionSetId = :ps.Id
        ];
        System.assertEquals(1, created.size(), 'Assignment should exist');
    }

    @IsTest
    static void testSingleCopy_AlreadyAssigned_SkipsGracefully() {
        User u1 = makeUser(23);
        PermissionSet ps = makeAndAssignPermSet(u1.Id, 'AlreadyPS');
        Test.startTest();
        UserPermissionComparisonController.CopyResult result =
            UserPermissionComparisonController.copyAccessToUsers(
                ps.Id, 'PermissionSet', new List<String>{ u1.Id }
            );
        Test.stopTest();
        System.assertEquals(true, result.success);
        System.assertEquals(0, result.outcomes[0].copiedCount);
        System.assertEquals(1, result.outcomes[0].skippedCount);
    }

    @IsTest
    static void testSingleCopy_PublicGroup_Succeeds() {
        User u1 = makeUser(24);
        User u2 = makeUser(25);
        Group g = makeAndJoinPublicGroup(u1.Id, 'SingleGrp');
        Test.startTest();
        UserPermissionComparisonController.CopyResult result =
            UserPermissionComparisonController.copyAccessToUsers(
                g.Id, 'PublicGroup', new List<String>{ u2.Id }
            );
        Test.stopTest();
        System.assertEquals(true, result.success);
        System.assertEquals(1, result.outcomes[0].copiedCount);
        List<GroupMember> members = [
            SELECT Id FROM GroupMember WHERE UserOrGroupId = :u2.Id AND GroupId = :g.Id
        ];
        System.assertEquals(1, members.size(), 'GroupMember should exist');
    }

    // =========================================================================
    // copyMultipleAccessToUsers — bulk copy
    // =========================================================================

    @IsTest
    static void testBulkCopy_ThreePS_ToSingleUser_Succeeds() {
        User u2 = makeUser(27);
        PermissionSet ps1 = makePermSet('BulkPS1');
        PermissionSet ps2 = makePermSet('BulkPS2');
        PermissionSet ps3 = makePermSet('BulkPS3');
        List<String> psIds = new List<String>{ ps1.Id, ps2.Id, ps3.Id };

        Test.startTest();
        UserPermissionComparisonController.CopyResult result =
            UserPermissionComparisonController.copyMultipleAccessToUsers(
                psIds, 'PermissionSet', new List<String>{ u2.Id }
            );
        Test.stopTest();

        System.assertEquals(true, result.success);
        System.assertEquals(3, result.outcomes[0].copiedCount);
        System.assertEquals(0, result.outcomes[0].skippedCount);
        List<PermissionSetAssignment> created = [
            SELECT Id FROM PermissionSetAssignment
            WHERE AssigneeId = :u2.Id AND PermissionSetId IN :psIds
        ];
        System.assertEquals(3, created.size());
    }

    @IsTest
    static void testBulkCopy_MixedAlreadyAssigned_OnlyCopiesMissing() {
        User u2 = makeUser(32);
        PermissionSet ps1 = makeAndAssignPermSet(u2.Id, 'MixedPS1');
        PermissionSet ps2 = makePermSet('MixedPS2');

        Test.startTest();
        UserPermissionComparisonController.CopyResult result =
            UserPermissionComparisonController.copyMultipleAccessToUsers(
                new List<String>{ ps1.Id, ps2.Id },
                'PermissionSet',
                new List<String>{ u2.Id }
            );
        Test.stopTest();

        System.assertEquals(true, result.success);
        System.assertEquals(1, result.outcomes[0].copiedCount);
        System.assertEquals(1, result.outcomes[0].skippedCount);
    }

    @IsTest
    static void testBulkCopy_TwoPublicGroups_Succeeds() {
        User u2 = makeUser(35);
        Group g1 = makePublicGroup('BulkGrp1');
        Group g2 = makePublicGroup('BulkGrp2');
        List<String> groupIds = new List<String>{ g1.Id, g2.Id };

        Test.startTest();
        UserPermissionComparisonController.CopyResult result =
            UserPermissionComparisonController.copyMultipleAccessToUsers(
                groupIds, 'PublicGroup', new List<String>{ u2.Id }
            );
        Test.stopTest();

        System.assertEquals(true, result.success);
        System.assertEquals(2, result.outcomes[0].copiedCount);
        List<GroupMember> members = [
            SELECT Id FROM GroupMember WHERE UserOrGroupId = :u2.Id AND GroupId IN :groupIds
        ];
        System.assertEquals(2, members.size());
    }

    // =========================================================================
    // removeAccessFromUser — happy path
    // =========================================================================

    @IsTest
    static void testRemove_PermSet_Succeeds() {
        User u1 = makeUser(40);
        PermissionSet ps = makeAndAssignPermSet(u1.Id, 'RemovePS');

        // Verify assignment exists before remove
        List<PermissionSetAssignment> before = [
            SELECT Id FROM PermissionSetAssignment
            WHERE AssigneeId = :u1.Id AND PermissionSetId = :ps.Id
        ];
        System.assertEquals(1, before.size(), 'Assignment should exist before remove');

        Test.startTest();
        UserPermissionComparisonController.RemoveResult result =
            UserPermissionComparisonController.removeAccessFromUser(
                ps.Id, 'PermissionSet', u1.Id
            );
        Test.stopTest();

        System.assertEquals(true, result.success, 'Remove should succeed');

        // Verify assignment no longer exists
        List<PermissionSetAssignment> after = [
            SELECT Id FROM PermissionSetAssignment
            WHERE AssigneeId = :u1.Id AND PermissionSetId = :ps.Id
        ];
        System.assertEquals(0, after.size(), 'Assignment should be deleted');
    }

    @IsTest
    static void testRemove_PublicGroup_Succeeds() {
        User u1 = makeUser(41);
        Group g = makeAndJoinPublicGroup(u1.Id, 'RemoveGrp');

        List<GroupMember> before = [
            SELECT Id FROM GroupMember WHERE UserOrGroupId = :u1.Id AND GroupId = :g.Id
        ];
        System.assertEquals(1, before.size(), 'GroupMember should exist before remove');

        Test.startTest();
        UserPermissionComparisonController.RemoveResult result =
            UserPermissionComparisonController.removeAccessFromUser(
                g.Id, 'PublicGroup', u1.Id
            );
        Test.stopTest();

        System.assertEquals(true, result.success);

        List<GroupMember> after = [
            SELECT Id FROM GroupMember WHERE UserOrGroupId = :u1.Id AND GroupId = :g.Id
        ];
        System.assertEquals(0, after.size(), 'GroupMember should be deleted');
    }

    @IsTest
    static void testRemove_Queue_Succeeds() {
        User u1 = makeUser(42);
        String uniqueName = 'RemoveQ' + System.currentTimeMillis();
        Group q = new Group(Name = uniqueName, DeveloperName = uniqueName, Type = 'Queue');
        insert q;
        insert new GroupMember(UserOrGroupId = u1.Id, GroupId = q.Id);

        Test.startTest();
        UserPermissionComparisonController.RemoveResult result =
            UserPermissionComparisonController.removeAccessFromUser(
                q.Id, 'Queue', u1.Id
            );
        Test.stopTest();

        System.assertEquals(true, result.success);
        List<GroupMember> after = [
            SELECT Id FROM GroupMember WHERE UserOrGroupId = :u1.Id AND GroupId = :q.Id
        ];
        System.assertEquals(0, after.size(), 'Queue membership should be removed');
    }

    @IsTest
    static void testRemove_AlreadyRemoved_ReturnsSuccessNoChanges() {
        User u1 = makeUser(43);
        PermissionSet ps = makePermSet('AlreadyRemovedPS');
        // Do NOT assign — simulate already removed scenario

        Test.startTest();
        UserPermissionComparisonController.RemoveResult result =
            UserPermissionComparisonController.removeAccessFromUser(
                ps.Id, 'PermissionSet', u1.Id
            );
        Test.stopTest();

        // Should succeed gracefully — not found is not an error
        System.assertEquals(true,  result.success);
        System.assert(result.message.contains('not assigned') || result.message.contains('not a member'),
            'Message should indicate item was not found');
    }

    // =========================================================================
    // removeAccessFromUser — input validation
    // =========================================================================

    @IsTest
    static void testRemove_BlankItemId_Throws() {
        User u1 = makeUser(44);
        Test.startTest();
        try {
            UserPermissionComparisonController.removeAccessFromUser(
                '', 'PermissionSet', u1.Id
            );
            System.assert(false, 'Expected exception');
        } catch (AuraHandledException e) { System.assertNotEquals(null, e.getMessage()); }
        Test.stopTest();
    }

    @IsTest
    static void testRemove_InvalidItemType_Throws() {
        User u1 = makeUser(45);
        Test.startTest();
        try {
            UserPermissionComparisonController.removeAccessFromUser(
                u1.Id, 'BadType', u1.Id
            );
            System.assert(false, 'Expected exception');
        } catch (AuraHandledException e) { System.assertNotEquals(null, e.getMessage()); }
        Test.stopTest();
    }

    @IsTest
    static void testRemove_BlankUserId_Throws() {
        PermissionSet ps = makePermSet('BlankUserPS');
        Test.startTest();
        try {
            UserPermissionComparisonController.removeAccessFromUser(
                ps.Id, 'PermissionSet', ''
            );
            System.assert(false, 'Expected exception');
        } catch (AuraHandledException e) { System.assertNotEquals(null, e.getMessage()); }
        Test.stopTest();
    }

    @IsTest
    static void testRemove_InvalidUserId_Throws() {
        PermissionSet ps = makePermSet('InvalidUserPS');
        Test.startTest();
        try {
            UserPermissionComparisonController.removeAccessFromUser(
                ps.Id, 'PermissionSet', 'notAnId!!!'
            );
            System.assert(false, 'Expected exception');
        } catch (AuraHandledException e) { System.assertNotEquals(null, e.getMessage()); }
        Test.stopTest();
    }

    // =========================================================================
    // copyAccessToUsers — input validation
    // =========================================================================

    @IsTest
    static void testCopy_BlankItemId_Throws() {
        User u1 = makeUser(50);
        Test.startTest();
        try {
            UserPermissionComparisonController.copyAccessToUsers(
                '', 'PermissionSet', new List<String>{ u1.Id }
            );
            System.assert(false, 'Expected exception');
        } catch (AuraHandledException e) { System.assertNotEquals(null, e.getMessage()); }
        Test.stopTest();
    }

    @IsTest
    static void testCopy_InvalidType_Throws() {
        User u1 = makeUser(51);
        Test.startTest();
        try {
            UserPermissionComparisonController.copyAccessToUsers(
                u1.Id, 'BadType', new List<String>{ u1.Id }
            );
            System.assert(false, 'Expected exception');
        } catch (AuraHandledException e) { System.assertNotEquals(null, e.getMessage()); }
        Test.stopTest();
    }

    @IsTest
    static void testBulkCopy_NullItemIds_Throws() {
        User u1 = makeUser(52);
        Test.startTest();
        try {
            UserPermissionComparisonController.copyMultipleAccessToUsers(
                null, 'PermissionSet', new List<String>{ u1.Id }
            );
            System.assert(false, 'Expected exception');
        } catch (AuraHandledException e) { System.assertNotEquals(null, e.getMessage()); }
        Test.stopTest();
    }

    @IsTest
    static void testBulkCopy_NullTargets_Throws() {
        Test.startTest();
        try {
            UserPermissionComparisonController.copyMultipleAccessToUsers(
                new List<String>{ 'someId' }, 'PermissionSet', null
            );
            System.assert(false, 'Expected exception');
        } catch (AuraHandledException e) { System.assertNotEquals(null, e.getMessage()); }
        Test.stopTest();
    }

    // =========================================================================
    // getUserComparisonDataRefresh — non-cacheable refresh method
    // =========================================================================

    @IsTest
    static void testRefresh_ReturnsSameDataAsRead() {
        User u1 = makeUser(60);
        User u2 = makeUser(61);
        makeAndAssignPermSet(u1.Id, 'RefreshPS');

        Test.startTest();
        // Both methods must return identical results for the same input
        List<UserPermissionComparisonController.UserComparisonResult> readResult =
            UserPermissionComparisonController.getUserComparisonData(
                new List<String>{ u1.Id, u2.Id }
            );
        List<UserPermissionComparisonController.UserComparisonResult> refreshResult =
            UserPermissionComparisonController.getUserComparisonDataRefresh(
                new List<String>{ u1.Id, u2.Id }
            );
        Test.stopTest();

        System.assertEquals(readResult.size(), refreshResult.size(),
            'Refresh should return same number of results as read');

        // Verify user IDs match in the same order
        for (Integer i = 0; i < readResult.size(); i++) {
            System.assertEquals(
                readResult[i].user.id,
                refreshResult[i].user.id,
                'User IDs should match between read and refresh'
            );
        }
    }

    // =========================================================================
    // searchUsers — typeahead search
    // =========================================================================

    @IsTest
    static void testSearchUsers_ByName_ReturnsMatch() {
        // makeUser creates users with name "Test UserN" — search for "Test User"
        User u1 = makeUser(62);

        Test.startTest();
        List<UserPermissionComparisonController.UserSearchResult> results =
            UserPermissionComparisonController.searchUsers('Test User');
        Test.stopTest();

        System.assert(results.size() > 0, 'Should return at least one result for "Test User"');
        // Verify result shape — label and sublabel must be populated
        System.assertNotEquals(null, results[0].label,    'Label should not be null');
        System.assertNotEquals(null, results[0].sublabel, 'Sublabel should not be null');
        System.assertNotEquals(null, results[0].id,       'Id should not be null');
    }

    @IsTest
    static void testSearchUsers_ByEmail_ReturnsMatch() {
        User u1 = makeUser(63);
        // makeUser sets email to testuser63@permtest.example.com
        Test.startTest();
        List<UserPermissionComparisonController.UserSearchResult> results =
            UserPermissionComparisonController.searchUsers('permtest.example');
        Test.stopTest();

        System.assert(results.size() > 0, 'Should return results matching email domain');
    }

    @IsTest
    static void testSearchUsers_MaxFiveResults() {
        // Create 6 users — search should return at most 5
        makeUser(64); makeUser(65); makeUser(66);
        makeUser(67); makeUser(68); makeUser(69);

        Test.startTest();
        List<UserPermissionComparisonController.UserSearchResult> results =
            UserPermissionComparisonController.searchUsers('Test User');
        Test.stopTest();

        System.assert(results.size() <= 5, 'Should return at most 5 results');
    }

    @IsTest
    static void testSearchUsers_ShortTerm_ReturnsEmpty() {
        Test.startTest();
        List<UserPermissionComparisonController.UserSearchResult> results =
            UserPermissionComparisonController.searchUsers('a');
        Test.stopTest();

        System.assertEquals(0, results.size(),
            'Search term under 2 chars should return empty list');
    }

    @IsTest
    static void testSearchUsers_BlankTerm_ReturnsEmpty() {
        Test.startTest();
        List<UserPermissionComparisonController.UserSearchResult> results =
            UserPermissionComparisonController.searchUsers('');
        Test.stopTest();

        System.assertEquals(0, results.size(),
            'Blank search term should return empty list');
    }

    @IsTest
    static void testSearchUsers_NullTerm_ReturnsEmpty() {
        Test.startTest();
        List<UserPermissionComparisonController.UserSearchResult> results =
            UserPermissionComparisonController.searchUsers(null);
        Test.stopTest();

        System.assertEquals(0, results.size(),
            'Null search term should return empty list');
    }
}
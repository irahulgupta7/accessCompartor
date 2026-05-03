/**
 * @description JavaScript controller for the User Permission Comparison LWC.
 *
 *              Key responsibilities:
 *              1. Manage 2–5 user ID input rows.
 *              2. Call getUserComparisonData and enrich results for rendering.
 *              3. Track the active reference user (only one at a time).
 *              4. Manage independent per-column section collapse state.
 *              5. Copy modal — single item (Copy to →) and bulk (Copy All →).
 *              6. Remove modal — confirmation before delete, result display,
 *                 grid refresh after successful remove.
 *
 *              Remove design decisions applied:
 *              - Remove button appears on EVERY column (D1 = B).
 *              - Modal confirmation required before DML fires (D2 = B).
 *              - Item by item only — no bulk remove (D3).
 *              - Audit trail via Salesforce Setup Audit Trail (D4 = A).
 *              - Managed package PS/PSG: Remove button hidden via isCustom flag (D5 = B).
 */

import { LightningElement, track } from 'lwc';
import getUserComparisonData        from '@salesforce/apex/UserPermissionComparisonController.getUserComparisonData';
import getUserComparisonDataRefresh from '@salesforce/apex/UserPermissionComparisonController.getUserComparisonDataRefresh';
import searchUsers                  from '@salesforce/apex/UserPermissionComparisonController.searchUsers';
import copyAccessToUsers            from '@salesforce/apex/UserPermissionComparisonController.copyAccessToUsers';
import copyMultipleAccessToUsers    from '@salesforce/apex/UserPermissionComparisonController.copyMultipleAccessToUsers';
import removeAccessFromUser         from '@salesforce/apex/UserPermissionComparisonController.removeAccessFromUser';

// ─── Constants ────────────────────────────────────────────────────────────────
const MIN_USERS = 2;
const MAX_USERS = 5;

const SECTION_PS    = 'ps';
const SECTION_PSG   = 'psg';
const SECTION_QUEUE = 'queue';
const SECTION_PG    = 'pg';

const SECTION_TYPE_MAP = {
    [SECTION_PS]:    'PermissionSet',
    [SECTION_PSG]:   'PermissionSetGroup',
    [SECTION_QUEUE]: 'Queue',
    [SECTION_PG]:    'PublicGroup'
};

const SECTION_LABEL_MAP = {
    [SECTION_PS]:    'Permission Sets',
    [SECTION_PSG]:   'Permission Set Groups',
    [SECTION_QUEUE]: 'Queues',
    [SECTION_PG]:    'Public Groups'
};

// ─── Utility: IDs present in every array ─────────────────────────────────────
function sharedIds(arrays) {
    if (!arrays || arrays.length === 0) return new Set();
    const sets           = arrays.map(arr => new Set(arr));
    const [first, ...rest] = sets;
    const result         = new Set();
    for (const id of first) {
        if (rest.every(s => s.has(id))) result.add(id);
    }
    return result;
}

// ─── Utility: debounce — delays fn execution until after `wait` ms of silence ─
function debounce(fn, wait) {
    let timer;
    return function (...args) {
        clearTimeout(timer);
        timer = setTimeout(() => fn.apply(this, args), wait);
    };
}

/**
 * @description Creates a blank user input row.
 *              selectedUser holds the resolved { id, name, username, email }
 *              once the admin picks from the dropdown.
 */
function makeInput(index) {
    return {
        key:          'u' + index,
        index,
        label:        'User ' + (index + 1),
        searchTerm:   '',       // what the admin typed in the search box
        selectedUser: null,     // resolved user object after selection
        dropdownOpen: false,    // whether the result dropdown is visible
        searchResults: [],      // array of UserSearchResult from Apex
        isSearching:  false     // spinner while Apex call is in flight
    };
}

export default class UserPermissionComparison extends LightningElement {

    // ── Input section ─────────────────────────────────────────────────────────
    @track userInputs = [makeInput(0), makeInput(1)];

    // ── Comparison grid ───────────────────────────────────────────────────────
    @track comparisonData = [];
    @track summary        = {};
    @track hasResults     = false;
    @track isLoading      = false;
    @track errorMessage   = '';

    // ── Reference user ────────────────────────────────────────────────────────
    referenceUserId   = null;
    referenceUserName = '';

    // ── Per-column collapse state ─────────────────────────────────────────────
    collapseState = {};

    // ── Copy modal state ──────────────────────────────────────────────────────
    @track showCopyModal         = false;
    @track modalTitle            = '';
    @track modalTargetUsers      = [];
    @track modalSections         = [];
    @track modalCopyResult       = null;
    @track copyModalErrorMessage = '';
    @track isCopying             = false;

    _modalMode  = 'single';
    _singleItem = null;

    // ── Remove modal state ────────────────────────────────────────────────────
    @track showRemoveModal         = false;
    @track removeContext           = {};
    @track removeResult            = null;
    @track removeModalErrorMessage = '';
    @track isRemoving              = false;

    // ── Debounced search — created once, reused for all input rows ────────────
    // 300ms delay prevents an Apex call on every single keystroke
    _debouncedSearch = debounce(this._executeSearch.bind(this), 300);

    // =========================================================================
    // Computed getters
    // =========================================================================

    get canAddUser()     { return this.userInputs.length < MAX_USERS; }
    get canRemoveUser()  { return this.userInputs.length > MIN_USERS; }
    get addButtonLabel() { return `+ Add User (${this.userInputs.length}/${MAX_USERS})`; }
    get hasReferenceUser() { return !!this.referenceUserId; }

    // Copy modal
    get showApplyButton()    { return !this.modalCopyResult; }
    get modalCopyResultClass() {
        if (!this.modalCopyResult) return '';
        return this.modalCopyResult.success
            ? 'modal-result modal-result_success slds-m-top_small slds-p-around_small'
            : 'modal-result modal-result_error slds-m-top_small slds-p-around_small';
    }

    // Remove modal
    // Show the confirmation detail block only before Confirm is clicked
    get showRemoveConfirmView() { return !this.removeResult; }
    get removeResultClass() {
        if (!this.removeResult) return '';
        return this.removeResult.success
            ? 'modal-result modal-result_success slds-m-top_small slds-p-around_small'
            : 'modal-result modal-result_error slds-m-top_small slds-p-around_small';
    }

    // =========================================================================
    // Input section handlers — typeahead
    // =========================================================================

    /**
     * @description Fires on every keystroke in a search input.
     *              Updates searchTerm on the matching row, clears any existing
     *              selection (since the admin is searching again), then triggers
     *              the debounced Apex search after 300ms of silence.
     */
    handleSearchInput(event) {
        const idx        = parseInt(event.target.dataset.index, 10);
        const searchTerm = event.target.value || '';

        this.userInputs = this.userInputs.map(inp => {
            if (inp.index !== idx) return inp;
            return {
                ...inp,
                searchTerm,
                selectedUser:  searchTerm ? inp.selectedUser : null,
                dropdownOpen:  false,
                searchResults: searchTerm.length >= 2 ? inp.searchResults : []
            };
        });

        // Only search if 2+ characters typed — prevents unnecessary Apex calls
        if (searchTerm.trim().length >= 2) {
            this._debouncedSearch(idx, searchTerm.trim());
        }
    }

    /**
     * @description Called by the debounced handler after the keystroke delay.
     *              Calls searchUsers Apex, updates the matching row's results,
     *              and opens the dropdown.
     *
     * @param  idx         Index of the input row that triggered the search.
     * @param  searchTerm  The current search string.
     */
    async _executeSearch(idx, searchTerm) {
        // Mark row as searching so the spinner shows
        this.userInputs = this.userInputs.map(inp =>
            inp.index === idx ? { ...inp, isSearching: true } : inp
        );

        try {
            const results = await searchUsers({ searchTerm });
            this.userInputs = this.userInputs.map(inp => {
                if (inp.index !== idx) return inp;
                return {
                    ...inp,
                    searchResults: results,
                    dropdownOpen:  results.length > 0,
                    isSearching:   false
                };
            });
        } catch (error) {
            // Search failure is non-blocking — just close dropdown silently
            this.userInputs = this.userInputs.map(inp =>
                inp.index === idx
                    ? { ...inp, isSearching: false, dropdownOpen: false }
                    : inp
            );
        }
    }

    /**
     * @description Handles clicking a user from the dropdown result list.
     *              Stores the full user object on the row and closes the dropdown.
     *              The search term is updated to show the user's name so the
     *              admin can see who they selected.
     */
    handleSelectUser(event) {
        const idx      = parseInt(event.currentTarget.dataset.index, 10);
        const userId   = event.currentTarget.dataset.userid;
        const userName = event.currentTarget.dataset.username;
        const userEmail = event.currentTarget.dataset.useremail;
        const userUsername = event.currentTarget.dataset.userusername;

        this.userInputs = this.userInputs.map(inp => {
            if (inp.index !== idx) return inp;
            return {
                ...inp,
                searchTerm:    userName,   // show name in input after selection
                selectedUser:  { id: userId, name: userName, email: userEmail, username: userUsername },
                dropdownOpen:  false,
                searchResults: []
            };
        });
    }

    /**
     * @description Clears the selection on a row so the admin can search again.
     */
    handleClearSelection(event) {
        const idx = parseInt(event.target.dataset.index, 10);
        this.userInputs = this.userInputs.map(inp =>
            inp.index === idx
                ? { ...inp, searchTerm: '', selectedUser: null,
                    dropdownOpen: false, searchResults: [] }
                : inp
        );
    }

    addUser() {
        if (!this.canAddUser) return;
        const nextIndex = this.userInputs.reduce((max, inp) => Math.max(max, inp.index), -1) + 1;
        this.userInputs = [...this.userInputs, makeInput(nextIndex)];
    }

    removeUser(event) {
        if (!this.canRemoveUser) return;
        const idx = parseInt(event.target.dataset.index, 10);
        this.userInputs = this.userInputs.filter(inp => inp.index !== idx);
    }

    handleClear() {
        this.userInputs        = [makeInput(0), makeInput(1)];
        this.comparisonData    = [];
        this.summary           = {};
        this.hasResults        = false;
        this.errorMessage      = '';
        this.referenceUserId   = null;
        this.referenceUserName = '';
        this.collapseState     = {};
    }

    // =========================================================================
    // Compare handler
    // =========================================================================

    async handleCompare() {
        this.errorMessage = '';

        // Collect IDs from resolved selectedUser objects — not raw text input
        const resolvedUsers = this.userInputs
            .filter(inp => inp.selectedUser && inp.selectedUser.id)
            .map(inp => inp.selectedUser);

        const filledIds = resolvedUsers.map(u => u.id);

        // Validation 1: minimum 2 users must be selected (not just typed)
        if (filledIds.length < MIN_USERS) {
            this.errorMessage = 'Please select at least 2 users from the search results.';
            return;
        }

        // Validation 2: duplicate user selected in more than one row
        if (new Set(filledIds).size !== filledIds.length) {
            this.errorMessage = 'The same user has been selected more than once. Please select unique users.';
            return;
        }

        this.referenceUserId   = null;
        this.referenceUserName = '';
        this.collapseState     = {};
        this.hasResults        = false;
        this.isLoading         = true;

        try {
            const rawData       = await getUserComparisonData({ userIds: filledIds });
            this._initCollapseState(rawData);
            this.comparisonData = this._enrichData(rawData);
            this.summary        = this._buildSummary(rawData);
            this.hasResults     = true;
        } catch (error) {
            this.errorMessage = this._extractError(error);
        } finally {
            this.isLoading = false;
        }
    }

    // =========================================================================
    // Reference user handler
    // =========================================================================

    handleSetReference(event) {
        const clickedUserId   = event.target.dataset.userid;
        const clickedUserName = event.target.dataset.username;
        this.referenceUserId   = this.referenceUserId === clickedUserId ? null : clickedUserId;
        this.referenceUserName = this.referenceUserId ? clickedUserName : '';
        this.comparisonData    = this._applyReferenceState(this.comparisonData);
    }

    // =========================================================================
    // Section collapse handler
    // =========================================================================

    handleToggleSection(event) {
        const userId  = event.currentTarget.dataset.userid;
        const section = event.currentTarget.dataset.section;
        const newState = JSON.parse(JSON.stringify(this.collapseState));
        if (newState[userId]) {
            newState[userId][section] = !newState[userId][section];
        }
        this.collapseState  = newState;
        this.comparisonData = this._applyCollapseState(this.comparisonData);
    }

    // =========================================================================
    // Copy modal handlers
    // =========================================================================

    handleOpenCopyModal(event) {
        const itemId    = event.target.dataset.itemId;
        const itemLabel = event.target.dataset.itemLabel;
        const itemType  = event.target.dataset.itemType;

        this._modalMode  = 'single';
        this._singleItem = { id: itemId, label: itemLabel, type: itemType };
        this.modalTitle  = 'Copy Access To Other Users';

        this.modalTargetUsers = this._buildModalTargetUsers(
            [{ id: itemId, type: itemType }]
        );
        this.modalSections = this._buildModalSections(
            itemType, [{ id: itemId, label: itemLabel, checked: true }]
        );
        this._resetCopyModalState();
        this.showCopyModal = true;
    }

    handleOpenCopyAllModal(event) {
        const sectionKey = event.target.dataset.section;
        const itemType   = SECTION_TYPE_MAP[sectionKey];
        const refCol     = this.comparisonData.find(c => c.isReference);
        if (!refCol) return;

        const sectionItems = this._getSectionItems(refCol, sectionKey);

        this._modalMode  = 'bulk';
        this._singleItem = null;
        this.modalTitle  = `Copy All ${SECTION_LABEL_MAP[sectionKey]} →`;

        this.modalTargetUsers = this._buildModalTargetUsers(
            sectionItems.map(item => ({ id: item.id, type: itemType }))
        );
        this.modalSections = this._buildModalSections(
            itemType,
            sectionItems.map(item => ({
                id:      item.id,
                label:   item.label || item.masterLabel || item.name,
                checked: true
            }))
        );
        this._resetCopyModalState();
        this.showCopyModal = true;
    }

    handleModalUserCheckboxChange(event) {
        const userId  = event.target.dataset.userid;
        const checked = event.target.checked;
        this.modalTargetUsers = this.modalTargetUsers.map(t =>
            t.userId === userId ? { ...t, checked } : t
        );
    }

    handleModalItemCheckboxChange(event) {
        const itemId      = event.target.dataset.itemId;
        const sectionType = event.target.dataset.sectionType;
        const checked     = event.target.checked;
        this.modalSections = this.modalSections.map(section => {
            if (section.type !== sectionType) return section;
            const updatedItems = section.items.map(item =>
                item.id === itemId ? { ...item, checked } : item
            );
            return { ...section, items: updatedItems,
                     selectedCount: updatedItems.filter(i => i.checked).length };
        });
    }

    handleModalSectionToggle(event) {
        const sectionType = event.currentTarget.dataset.sectionType;
        this.modalSections = this.modalSections.map(section => {
            if (section.type !== sectionType) return section;
            const expanded = !section.expanded;
            return { ...section, expanded,
                     collapseIcon: expanded ? 'utility:chevrondown' : 'utility:chevronright' };
        });
    }

    async handleApplyCopy() {
        this.copyModalErrorMessage = '';

        const targetIds = this.modalTargetUsers
            .filter(t => t.checked && !t.allAlreadyAssigned)
            .map(t => t.userId);

        if (targetIds.length === 0) {
            this.copyModalErrorMessage = 'Please select at least one target user.';
            return;
        }

        const checkedItems = this.modalSections.flatMap(s =>
            s.items.filter(i => i.checked).map(i => ({ id: i.id, type: s.type }))
        );

        if (checkedItems.length === 0) {
            this.copyModalErrorMessage = 'Please select at least one item to copy.';
            return;
        }

        this.isCopying = true;

        try {
            let result;
            if (this._modalMode === 'single' && checkedItems.length === 1) {
                result = await copyAccessToUsers({
                    itemId:        checkedItems[0].id,
                    itemType:      checkedItems[0].type,
                    targetUserIds: targetIds
                });
            } else {
                result = await copyMultipleAccessToUsers({
                    itemIds:       checkedItems.map(i => i.id),
                    itemType:      checkedItems[0].type,
                    targetUserIds: targetIds
                });
            }

            result.outcomes = (result.outcomes || []).map(o => ({
                ...o,
                iconName: o.copiedCount > 0 ? 'utility:success' : 'utility:info'
            }));

            this.modalCopyResult = result;
            await this._refreshGrid();

        } catch (error) {
            this.copyModalErrorMessage = this._extractError(error);
        } finally {
            this.isCopying = false;
        }
    }

    handleCloseCopyModal() {
        this.showCopyModal         = false;
        this.modalTitle            = '';
        this.modalTargetUsers      = [];
        this.modalSections         = [];
        this.modalCopyResult       = null;
        this.copyModalErrorMessage = '';
        this.isCopying             = false;
        this._modalMode            = 'single';
        this._singleItem           = null;
    }

    // =========================================================================
    // Remove modal handlers
    // =========================================================================

    /**
     * @description Opens the remove confirmation modal with context about
     *              what will be removed and from whom.
     */
    handleOpenRemoveModal(event) {
        const itemId   = event.target.dataset.itemId;
        const itemLabel = event.target.dataset.itemLabel;
        const itemType = event.target.dataset.itemType;
        const userId   = event.target.dataset.userId;
        const userName = event.target.dataset.userName;

        // Store context for display in modal and for the Apex call on confirm
        this.removeContext = { itemId, itemLabel, itemType, userId, userName };

        // Reset any previous result state
        this.removeResult            = null;
        this.removeModalErrorMessage = '';
        this.isRemoving              = false;
        this.showRemoveModal         = true;
    }

    /**
     * @description Fires removeAccessFromUser Apex method after admin confirms.
     *              On success: shows result message in modal, then refreshes grid.
     *              On error:   shows error in modal without closing it.
     */
    async handleConfirmRemove() {
        this.removeModalErrorMessage = '';
        this.isRemoving              = true;

        try {
            const result = await removeAccessFromUser({
                itemId:   this.removeContext.itemId,
                itemType: this.removeContext.itemType,
                userId:   this.removeContext.userId
            });

            this.removeResult = result;

            // Refresh grid so the removed item disappears from the column.
            // Reference resets per Q3 — consistent with copy behaviour.
            await this._refreshGrid();

        } catch (error) {
            this.removeModalErrorMessage = this._extractError(error);
        } finally {
            this.isRemoving = false;
        }
    }

    /** @description Resets all remove modal state and closes the modal. */
    handleCloseRemoveModal() {
        this.showRemoveModal         = false;
        this.removeContext           = {};
        this.removeResult            = null;
        this.removeModalErrorMessage = '';
        this.isRemoving              = false;
    }

    // =========================================================================
    // Private helpers — collapse state
    // =========================================================================

    _initCollapseState(rawData) {
        const state = {};
        for (const col of rawData) {
            state[col.user.id] = {
                [SECTION_PS]:    true,
                [SECTION_PSG]:   true,
                [SECTION_QUEUE]: true,
                [SECTION_PG]:    true
            };
        }
        this.collapseState = state;
    }

    // =========================================================================
    // Private helpers — data enrichment
    // =========================================================================

    _enrichData(rawData) {
        const allPsIds  = rawData.map(c => c.permissionSets.map(p => p.id));
        const allPsgIds = rawData.map(c => c.permissionSetGroups.map(p => p.id));
        const allQIds   = rawData.map(c => c.queues.map(q => q.id));
        const allPgIds  = rawData.map(c => c.publicGroups.map(g => g.id));

        return rawData.map((col, colIndex) => {
            const isRef    = col.user.id === this.referenceUserId;
            const colState = this.collapseState[col.user.id] || {
                [SECTION_PS]: true, [SECTION_PSG]: true,
                [SECTION_QUEUE]: true, [SECTION_PG]: true
            };

            const otherPsIds  = allPsIds.filter((_, i)  => i !== colIndex);
            const otherPsgIds = allPsgIds.filter((_, i) => i !== colIndex);
            const otherQIds   = allQIds.filter((_, i)   => i !== colIndex);
            const otherPgIds  = allPgIds.filter((_, i)  => i !== colIndex);

            const psCount    = col.permissionSets.length;
            const psgCount   = col.permissionSetGroups.length;
            const queueCount = col.queues.length;
            const pgCount    = col.publicGroups.length;

            return {
                ...col,
                isReference:  isRef,
                columnClass:  isRef ? 'slds-col comparison-column comparison-column_reference'
                                    : 'slds-col comparison-column',
                headerClass:  isRef ? 'user-header user-header_reference slds-p-around_small slds-m-bottom_small'
                                    : 'user-header slds-p-around_small slds-m-bottom_small',
                referenceButtonLabel:   isRef ? '★ Reference (click to unset)' : 'Set as Reference',
                referenceButtonVariant: isRef ? 'brand' : 'neutral',
                referenceButtonIcon:    isRef ? 'utility:pinned' : 'utility:pin',

                psCount, psgCount, queueCount, pgCount,
                hasPermissionSets:      psCount > 0,
                hasPermissionSetGroups: psgCount > 0,
                hasQueues:              queueCount > 0,
                hasPublicGroups:        pgCount > 0,

                psExpanded:    colState[SECTION_PS],
                psgExpanded:   colState[SECTION_PSG],
                queueExpanded: colState[SECTION_QUEUE],
                pgExpanded:    colState[SECTION_PG],

                psCollapseIcon:    colState[SECTION_PS]    ? 'utility:chevrondown' : 'utility:chevronright',
                psgCollapseIcon:   colState[SECTION_PSG]   ? 'utility:chevrondown' : 'utility:chevronright',
                queueCollapseIcon: colState[SECTION_QUEUE] ? 'utility:chevrondown' : 'utility:chevronright',
                pgCollapseIcon:    colState[SECTION_PG]    ? 'utility:chevrondown' : 'utility:chevronright',

                showPsCopyAll:    isRef && psCount > 0,
                showPsgCopyAll:   isRef && psgCount > 0,
                showQueueCopyAll: isRef && queueCount > 0,
                showPgCopyAll:    isRef && pgCount > 0,

                // isCustom is passed through from Apex — drives Remove button visibility
                permissionSets: col.permissionSets.map(ps => ({
                    ...ps,
                    allOthersHaveIt:   this._allOthersHaveItem(ps.id, otherPsIds),
                    copyButtonTooltip: this._allOthersHaveItem(ps.id, otherPsIds)
                                       ? 'All users already have this Permission Set'
                                       : 'Copy to other users'
                })),
                permissionSetGroups: col.permissionSetGroups.map(psg => ({
                    ...psg,
                    allOthersHaveIt:   this._allOthersHaveItem(psg.id, otherPsgIds),
                    copyButtonTooltip: this._allOthersHaveItem(psg.id, otherPsgIds)
                                       ? 'All users already have this Permission Set Group'
                                       : 'Copy to other users'
                })),
                queues: col.queues.map(q => ({
                    ...q,
                    allOthersHaveIt:   this._allOthersHaveItem(q.id, otherQIds),
                    copyButtonTooltip: this._allOthersHaveItem(q.id, otherQIds)
                                       ? 'All users already have this Queue'
                                       : 'Copy to other users'
                })),
                publicGroups: col.publicGroups.map(pg => ({
                    ...pg,
                    allOthersHaveIt:   this._allOthersHaveItem(pg.id, otherPgIds),
                    copyButtonTooltip: this._allOthersHaveItem(pg.id, otherPgIds)
                                       ? 'All users already have this Public Group'
                                       : 'Copy to other users'
                }))
            };
        });
    }

    _applyReferenceState(currentData) {
        return currentData.map(col => {
            const isRef = col.user.id === this.referenceUserId;
            return {
                ...col,
                isReference:            isRef,
                columnClass:            isRef ? 'slds-col comparison-column comparison-column_reference' : 'slds-col comparison-column',
                headerClass:            isRef ? 'user-header user-header_reference slds-p-around_small slds-m-bottom_small' : 'user-header slds-p-around_small slds-m-bottom_small',
                referenceButtonLabel:   isRef ? '★ Reference (click to unset)' : 'Set as Reference',
                referenceButtonVariant: isRef ? 'brand' : 'neutral',
                referenceButtonIcon:    isRef ? 'utility:pinned' : 'utility:pin',
                showPsCopyAll:    isRef && col.psCount > 0,
                showPsgCopyAll:   isRef && col.psgCount > 0,
                showQueueCopyAll: isRef && col.queueCount > 0,
                showPgCopyAll:    isRef && col.pgCount > 0
            };
        });
    }

    _applyCollapseState(currentData) {
        return currentData.map(col => {
            const colState = this.collapseState[col.user.id];
            if (!colState) return col;
            return {
                ...col,
                psExpanded:    colState[SECTION_PS],
                psgExpanded:   colState[SECTION_PSG],
                queueExpanded: colState[SECTION_QUEUE],
                pgExpanded:    colState[SECTION_PG],
                psCollapseIcon:    colState[SECTION_PS]    ? 'utility:chevrondown' : 'utility:chevronright',
                psgCollapseIcon:   colState[SECTION_PSG]   ? 'utility:chevrondown' : 'utility:chevronright',
                queueCollapseIcon: colState[SECTION_QUEUE] ? 'utility:chevrondown' : 'utility:chevronright',
                pgCollapseIcon:    colState[SECTION_PG]    ? 'utility:chevrondown' : 'utility:chevronright'
            };
        });
    }

    // =========================================================================
    // Private helpers — modal building
    // =========================================================================

    _buildModalTargetUsers(itemsToCheck) {
        return this.comparisonData
            .filter(col => col.user.id !== this.referenceUserId)
            .map(col => {
                const allAlreadyAssigned = itemsToCheck.every(item =>
                    this._userHasItem(col, item.id, item.type)
                );
                return {
                    userId:           col.user.id,
                    userName:         col.user.name,
                    allAlreadyAssigned,
                    checked:          !allAlreadyAssigned
                };
            });
    }

    _buildModalSections(itemType, items) {
        const sectionKey = Object.keys(SECTION_TYPE_MAP).find(
            k => SECTION_TYPE_MAP[k] === itemType
        );
        return [{
            type:          itemType,
            label:         SECTION_LABEL_MAP[sectionKey] || itemType,
            items,
            expanded:      true,
            collapseIcon:  'utility:chevrondown',
            totalCount:    items.length,
            selectedCount: items.filter(i => i.checked).length
        }];
    }

    _getSectionItems(col, sectionKey) {
        switch (sectionKey) {
            case SECTION_PS:    return col.permissionSets;
            case SECTION_PSG:   return col.permissionSetGroups;
            case SECTION_QUEUE: return col.queues;
            case SECTION_PG:    return col.publicGroups;
            default:            return [];
        }
    }

    _resetCopyModalState() {
        this.modalCopyResult       = null;
        this.copyModalErrorMessage = '';
        this.isCopying             = false;
    }

    // =========================================================================
    // Private helpers — checks, summary, refresh, error
    // =========================================================================

    _allOthersHaveItem(itemId, otherIdSets) {
        if (!otherIdSets || otherIdSets.length === 0) return false;
        return otherIdSets.every(ids => ids.includes(itemId));
    }

    _userHasItem(col, itemId, itemType) {
        switch (itemType) {
            case 'PermissionSet':      return col.permissionSets.some(ps  => ps.id  === itemId);
            case 'PermissionSetGroup': return col.permissionSetGroups.some(psg => psg.id === itemId);
            case 'Queue':              return col.queues.some(q  => q.id  === itemId);
            case 'PublicGroup':        return col.publicGroups.some(pg => pg.id === itemId);
            default:                   return false;
        }
    }

    _buildSummary(rawData) {
        return {
            sharedPS:     sharedIds(rawData.map(c => c.permissionSets.map(p => p.id))).size,
            sharedPSG:    sharedIds(rawData.map(c => c.permissionSetGroups.map(p => p.id))).size,
            sharedQueues: sharedIds(rawData.map(c => c.queues.map(q => q.id))).size,
            sharedPG:     sharedIds(rawData.map(c => c.publicGroups.map(g => g.id))).size
        };
    }

    /**
     * @description Re-fetches comparison data after a copy or remove operation.
     *
     *              IMPORTANT: Uses getUserComparisonDataRefresh (non-cacheable)
     *              instead of getUserComparisonData (cacheable=true).
     *              Calling the cached version with the same user IDs would return
     *              stale cached data — the grid would appear unchanged after DML.
     *
     *              Reference user resets after every refresh — admin re-selects
     *              once they see the updated grid (Q3 from original spec).
     */
    async _refreshGrid() {
        // Read IDs from resolved selectedUser objects — same source as handleCompare
        const filledIds = this.userInputs
            .filter(inp => inp.selectedUser && inp.selectedUser.id)
            .map(inp => inp.selectedUser.id);

        if (filledIds.length < MIN_USERS) return;

        this.referenceUserId   = null;
        this.referenceUserName = '';

        try {
            // Non-cacheable call — always returns fresh data from the database
            const rawData       = await getUserComparisonDataRefresh({ userIds: filledIds });
            this._initCollapseState(rawData);
            this.comparisonData = this._enrichData(rawData);
            this.summary        = this._buildSummary(rawData);
        } catch (error) {
            this.errorMessage = 'Action succeeded but grid refresh failed. Click Compare again to see updated data.';
        }
    }

    _extractError(error) {
        if (error?.body?.message) return error.body.message;
        if (error?.message)       return error.message;
        return 'An unexpected error occurred. Please try again.';
    }
}
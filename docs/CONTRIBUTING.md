# Contributing Guidelines

Thank you for your interest in contributing to the User Permission Comparison Tool! This document provides guidelines for contributing code, documentation, and bug reports.

## Table of Contents
- [Code of Conduct](#code-of-conduct)
- [Getting Started](#getting-started)
- [Development Setup](#development-setup)
- [How to Contribute](#how-to-contribute)
- [Coding Standards](#coding-standards)
- [Testing Requirements](#testing-requirements)
- [Documentation](#documentation)
- [Pull Request Process](#pull-request-process)
- [Release Process](#release-process)

## Code of Conduct

### Our Pledge

We pledge to make participation in this project a harassment-free experience for everyone, regardless of age, body size, disability, ethnicity, gender identity and expression, level of experience, nationality, personal appearance, race, religion, or sexual identity and orientation.

### Our Standards

**Examples of behavior that contributes to a positive environment:**
- Using welcoming and inclusive language
- Being respectful of differing viewpoints
- Gracefully accepting constructive criticism
- Focusing on what is best for the community
- Showing empathy towards other community members

**Unacceptable behavior includes:**
- Trolling, insulting/derogatory comments, personal or political attacks
- Public or private harassment
- Publishing others' private information without permission
- Other conduct which could reasonably be considered inappropriate

### Enforcement

Instances of abusive, harassing, or otherwise unacceptable behavior may be reported by contacting the project team. All complaints will be reviewed and investigated promptly and fairly.

---

## Getting Started

### Prerequisites

- Salesforce Developer Edition org or Scratch org
- Salesforce CLI (sf) installed
- Git installed
- Node.js 18+ (for local development tools)
- VS Code with Salesforce Extension Pack (recommended)

### Fork and Clone

1. **Fork** the repository on GitHub
2. **Clone** your fork locally:
   ```bash
   git clone https://github.com/YOUR_USERNAME/user-permission-comparison.git
   cd user-permission-comparison
   ```
3. **Add upstream remote**:
   ```bash
   git remote add upstream https://github.com/ORIGINAL_OWNER/user-permission-comparison.git
   ```

---

## Development Setup

### 1. Create Scratch Org

```bash
sf org create scratch -f config/project-scratch-def.json -a permission-comp-dev -d -y 7
```

### 2. Deploy Metadata

```bash
sf project deploy start --source-path force-app/main/default
```

### 3. Assign Permissions

```bash
sf org assign permset -n UserPermissionComparisonAdmin
```

### 4. Open Org

```bash
sf org open
```

### 5. Add Component to Page

1. Navigate to Setup → Lightning App Builder
2. Edit an App, Home, or Record page
3. Drag **User Permission Comparison** from component list
4. Save and activate

---

## How to Contribute

### Reporting Bugs

**Before creating a bug report:**
- Check existing issues to avoid duplicates
- Test in a scratch org if possible
- Collect error messages and logs

**Bug report should include:**
- Clear, descriptive title
- Steps to reproduce
- Expected vs. actual behavior
- Screenshots if applicable
- Salesforce API version
- Browser and version
- Debug logs (if applicable)

**Use this template:**
```markdown
**Environment**:
- API Version: 66.0
- Org Type: Scratch / Sandbox / Production
- Browser: Chrome 120

**Steps to Reproduce**:
1. Go to...
2. Click on...
3. See error

**Expected Behavior**:
[What should happen]

**Actual Behavior**:
[What actually happens]

**Screenshots/Logs**:
[Attach here]
```

### Suggesting Features

**Before creating a feature request:**
- Check if feature already exists
- Review existing enhancement issues
- Consider if it fits project scope

**Feature request should include:**
- Use case description
- Proposed solution
- Alternative solutions considered
- Impact on existing functionality

### Contributing Code

**Types of contributions welcome:**
- Bug fixes
- Feature enhancements
- Performance improvements
- Documentation improvements
- Test coverage increases
- Code refactoring

---

## Coding Standards

### Apex Guidelines

```apex
// 1. Use descriptive naming
public static List<UserComparisonResult> getUserComparisonData(List<String> userIds) {
    // Good: Clear intent
}

// 2. Document public methods
/**
 * @description Retrieves permission comparison data for 2-5 users.
 * @param userIds List of User IDs
 * @return List of UserComparisonResult objects
 */

// 3. Use WITH SECURITY_ENFORCED
SELECT Id, Name FROM User WHERE Id IN :userIds WITH SECURITY_ENFORCED

// 4. Handle errors gracefully
try {
    insert assignments;
} catch (DmlException e) {
    throw new AuraHandledException('Failed to copy: ' + e.getDmlMessage(0));
}

// 5. Follow bulk patterns
// DON'T: Query inside loop
for (Id userId : userIds) {
    User u = [SELECT Id FROM User WHERE Id = :userId];
}

// DO: Single query, process in memory
Map<Id, User> users = new Map<Id, User>([
    SELECT Id, Name FROM User WHERE Id IN :userIds
]);
```

### JavaScript/LWC Guidelines

```javascript
// 1. Use descriptive variable names
const selectedUserIds = this.userInputs
    .filter(inp => inp.selectedUser)
    .map(inp => inp.selectedUser.id);

// 2. Handle async operations properly
async handleCompare() {
    try {
        const data = await getUserComparisonData({ userIds });
        this.comparisonData = data;
    } catch (error) {
        this.errorMessage = this._extractError(error);
    }
}

// 3. Use @track for reactive properties
@track comparisonData = [];

// 4. Extract private helper methods
_extractError(error) {
    if (error?.body?.message) return error.body.message;
    return 'An unexpected error occurred.';
}

// 5. Comment complex logic
// Debounce prevents excessive Apex calls during typing
_debouncedSearch = debounce(this._executeSearch.bind(this), 300);
```

### CSS Guidelines

```css
/* 1. Use BEM-like naming */
.comparison-column { }
.comparison-column_reference { }

/* 2. Use CSS variables when appropriate */
.user-header {
    background: var(--lwc-colorBackground);
}

/* 3. Follow SLDS conventions */
.slds-m-top_small { margin-top: 0.5rem; }

/* 4. Mobile-first responsive design */
@media (min-width: 768px) {
    .comparison-grid { flex-direction: row; }
}
```

---

## Testing Requirements

### Apex Test Coverage

**Minimum**: 75% (Salesforce requirement)  
**Target**: 100% (project standard)  
**Current**: 100%

### Test Class Structure

```apex
@IsTest
private class UserPermissionComparisonControllerTest {
    
    // Test data factory methods
    private static User makeUser(Integer idx) { }
    
    // Happy path tests
    @IsTest
    static void testGetData_TwoUsers_ReturnsTwo() { }
    
    // Edge case tests
    @IsTest
    static void testGetData_FiveUsers_ReturnsFive() { }
    
    // Negative tests
    @IsTest
    static void testGetData_InvalidInput_Throws() { }
    
    // Bulk tests (>200 records)
    @IsTest
    static void testBulkCopy_LargeDataset() { }
}
```

### Test Best Practices

1. **Use Test Data Factory Methods**
   - Consistent test data
   - Reduces code duplication
   - Makes tests maintainable

2. **Test All Scenarios**
   - Happy path
   - Edge cases
   - Error conditions
   - Boundary values

3. **Use Assertions Effectively**
   ```apex
   System.assertEquals(2, results.size(), 'Should return 2 results');
   System.assertNotEquals(null, result.user);
   System.assert(result.permissionSets.size() > 0);
   ```

4. **Isolate Tests**
   - Each test should be independent
   - Use `Test.startTest()` and `Test.stopTest()`
   - Reset governor limits between logical sections

### Running Tests

```bash
# Run all tests
sf apex run test --class-names UserPermissionComparisonControllerTest --result-format human

# Run with code coverage
sf apex run test --class-names UserPermissionComparisonControllerTest --code-coverage --result-format human

# View coverage
sf apex get test --code-coverage --test-run-id YOUR_RUN_ID
```

---

## Documentation

### When to Update Documentation

- Adding a new feature
- Changing existing behavior
- Fixing a bug that affects user experience
- Updating API signatures
- Changing security model

### Documentation Files to Update

| File | Update When |
|------|-------------|
| README.md | Major feature additions, installation changes |
| ARCHITECTURE.md | Design changes, new components |
| USER_GUIDE.md | New workflows, UI changes |
| API_REFERENCE.md | New methods, parameter changes |
| SECURITY.md | Security model changes |
| TROUBLESHOOTING.md | New error scenarios discovered |
| CHANGELOG.md | Every change (following Keep a Changelog format) |

### Documentation Standards

1. **Use Clear Language**: Write for administrators, not developers
2. **Include Examples**: Code samples, screenshots, step-by-step guides
3. **Update Diagrams**: Keep Mermaid diagrams in sync with code
4. **Link Between Docs**: Cross-reference related documentation
5. **Version Changes**: Note which version introduced a feature

---

## Pull Request Process

### Before Submitting

1. ✅ **Create feature branch**
   ```bash
   git checkout -b feature/your-feature-name
   ```

2. ✅ **Write/update tests**
   - Add tests for new functionality
   - Update tests for changed behavior
   - Ensure 100% coverage

3. ✅ **Run all tests**
   ```bash
   sf apex run test --class-names UserPermissionComparisonControllerTest
   ```

4. ✅ **Update documentation**
   - README if user-facing changes
   - API_REFERENCE if method signatures changed
   - CHANGELOG for all changes

5. ✅ **Lint and format code**
   ```bash
   # If eslint configured
   npm run lint
   ```

6. ✅ **Test in scratch org**
   - Create clean scratch org
   - Deploy your changes
   - Manually test all affected functionality

### Submitting Pull Request

1. **Push to your fork**
   ```bash
   git push origin feature/your-feature-name
   ```

2. **Create PR on GitHub**
   - Use descriptive title
   - Fill out PR template completely
   - Link related issues

3. **PR Title Format**
   ```
   [Type] Brief description
   
   Types: feat, fix, docs, style, refactor, test, chore
   Examples:
   - [feat] Add export to CSV functionality
   - [fix] Resolve cache refresh issue after copy
   - [docs] Update troubleshooting guide
   ```

4. **PR Description Template**
   ```markdown
   ## Description
   Brief description of changes
   
   ## Type of Change
   - [ ] Bug fix (non-breaking)
   - [ ] New feature (non-breaking)
   - [ ] Breaking change
   - [ ] Documentation update
   
   ## Related Issue
   Closes #123
   
   ## Testing
   - [ ] Added/updated unit tests
   - [ ] Manually tested in scratch org
   - [ ] All tests passing
   - [ ] Code coverage maintained/improved
   
   ## Checklist
   - [ ] Code follows project style guidelines
   - [ ] Self-review completed
   - [ ] Comments added to complex code
   - [ ] Documentation updated
   - [ ] CHANGELOG.md updated
   
   ## Screenshots (if applicable)
   [Add screenshots]
   ```

### Review Process

1. **Automated Checks**
   - Tests must pass
   - Code coverage must be maintained
   - No merge conflicts

2. **Code Review**
   - At least one approval required
   - Address all review comments
   - Update PR based on feedback

3. **Final Steps**
   - Squash commits if requested
   - Update PR description if needed
   - Maintainer will merge when ready

---

## Release Process

### Version Numbering

Follow [Semantic Versioning](https://semver.org/):

- **MAJOR.MINOR.PATCH** (e.g., 1.2.3)
- **MAJOR**: Breaking changes
- **MINOR**: New features (backwards compatible)
- **PATCH**: Bug fixes (backwards compatible)

### Creating a Release

1. **Update CHANGELOG.md**
   ```markdown
   ## [1.1.0] - 2026-04-15
   
   ### Added
   - Export to CSV functionality
   
   ### Fixed
   - Cache refresh issue after copy operation
   ```

2. **Update Version in Metadata**
   ```xml
   <!-- Update API version if needed -->
   <ApexClass xmlns="http://soap.sforce.com/2006/04/metadata">
       <apiVersion>67.0</apiVersion>
   </ApexClass>
   ```

3. **Create Git Tag**
   ```bash
   git tag -a v1.1.0 -m "Release version 1.1.0"
   git push origin v1.1.0
   ```

4. **Create GitHub Release**
   - Go to Releases on GitHub
   - Draft new release
   - Select tag v1.1.0
   - Copy changelog entries
   - Publish release

5. **Announce Release**
   - Update README badges if needed
   - Notify users via preferred channels
   - Update documentation links

---

## Development Workflow

### Feature Development

```bash
# 1. Sync with upstream
git fetch upstream
git checkout main
git merge upstream/main

# 2. Create feature branch
git checkout -b feature/my-new-feature

# 3. Make changes, commit frequently
git add .
git commit -m "feat: Add new feature"

# 4. Push and create PR
git push origin feature/my-new-feature
```

### Bug Fix Workflow

```bash
# 1. Create bug fix branch
git checkout -b fix/issue-123

# 2. Fix bug, add test
# ... make changes ...

# 3. Commit with issue reference
git commit -m "fix: Resolve cache issue (fixes #123)"

# 4. Push and create PR
git push origin fix/issue-123
```

---

## Questions?

- **General Questions**: Open a GitHub Discussion
- **Bug Reports**: Create a GitHub Issue
- **Security Issues**: Email maintainer directly (don't open public issue)
- **Feature Requests**: Open a GitHub Issue with [Feature Request] tag

---

## License

By contributing, you agree that your contributions will be licensed under the same license as the project (MIT License).

---

**Thank you for contributing!** 🎉

Your contributions help make this tool better for the entire Salesforce admin community.

**Last Updated**: 2026  
**Version**: 1.0  
**Maintainer**: Rahul Gupta

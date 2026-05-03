# Changelog

All notable changes to the User Permission Comparison Tool will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Planned Features
- Export comparison results to CSV
- Bulk remove operation (with confirmation)
- Permission Set Group member expansion view
- Dark mode support
- Keyboard shortcuts for power users

---

## [1.0.0] - 2026-03-05

### Added
- **Initial Release** of User Permission Comparison Tool
- Smart user typeahead search (Name, Email, Username)
- Side-by-side comparison for 2-5 users
- Four permission types: Permission Sets, Permission Set Groups, Queues, Public Groups
- Reference user designation with golden highlight
- Single item copy with target user selection modal
- Bulk "Copy All" for each permission type
- Item-by-item remove with confirmation modal
- Managed package protection (cannot remove managed PS/PSG)
- Automatic grid refresh after copy/remove operations
- Per-column independent section collapse
- Shared permissions summary banner
- Debounced search (300ms) for performance
- Pre-flight deduplication to prevent duplicate assignments
- Per-user outcome tracking in copy operations
- Comprehensive error handling with user-friendly messages
- Full test coverage (100%) with `UserPermissionComparisonControllerTest`
- Security enforcement: `with sharing` + `WITH SECURITY_ENFORCED`
- Setup Audit Trail integration for all DML operations

### Security
- Multi-layer security model implementation
- Field-Level Security enforcement on all queries
- Record-Level Security via `with sharing`
- Managed package protection guards
- Admin-only access recommended

### Documentation
- Complete README with badges and quick start
- Architecture documentation with Mermaid diagrams
- Technical reference guide
- User guide with step-by-step workflows
- API reference for all Apex methods
- Security model documentation
- Troubleshooting guide
- Contributing guidelines
- Changelog (this file)

### Technical Details
- **API Version**: 66.0
- **LWC API Version**: 61.0
- **Apex Class**: `UserPermissionComparisonController` (with sharing)
- **LWC Component**: `userPermissionComparison`
- **Test Class**: `UserPermissionComparisonControllerTest`
- **Test Coverage**: 100%

---

## Version History

### Version Number Format

`MAJOR.MINOR.PATCH`

- **MAJOR**: Breaking changes that require migration
- **MINOR**: New features, backwards compatible
- **PATCH**: Bug fixes, backwards compatible

### Support Policy

- **Current Version (1.x)**: Full support, all updates
- **Previous Major Version**: Security patches only for 6 months
- **End of Life**: No support after 6 months of new major release

---

## Upgrade Guide

### From Future Versions

When upgrading to a new version:

1. **Review Changelog**: Read breaking changes section
2. **Backup**: Export current configuration if applicable
3. **Deploy**: Use Salesforce CLI or change sets
4. **Test**: Verify functionality in sandbox first
5. **Migrate**: Deploy to production
6. **Monitor**: Check Setup Audit Trail for issues

### Breaking Changes Policy

Breaking changes will:
- Increment MAJOR version
- Be documented clearly in changelog
- Include migration guide
- Be announced in advance when possible

---

## Contributing

See [CONTRIBUTING.md](./CONTRIBUTING.md) for guidelines on proposing changes.

---

## Release Notes Format

Each release includes:

### Added
New features and capabilities

### Changed
Changes to existing functionality

### Deprecated
Features marked for removal in future versions

### Removed
Features removed in this version

### Fixed
Bug fixes

### Security
Security-related changes and fixes

---

**Maintained by**: Rahul Gupta  
**Repository**: [GitHub URL]  
**License**: MIT
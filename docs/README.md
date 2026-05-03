# User Permission Comparison Tool

![Salesforce](https://img.shields.io/badge/Salesforce-00A1E0?style=for-the-badge&logo=salesforce&logoColor=white)
![Lightning Web Components](https://img.shields.io/badge/LWC-0070D2?style=for-the-badge&logo=salesforce&logoColor=white)
![Apex](https://img.shields.io/badge/Apex-00A1E0?style=for-the-badge&logo=salesforce&logoColor=white)

[![API Version](https://img.shields.io/badge/API%20Version-66.0-blue.svg)](https://developer.salesforce.com/)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![Test Coverage](https://img.shields.io/badge/Test%20Coverage-100%25-brightgreen.svg)](force-app/main/default/classes/UserPermissionComparisonControllerTest.cls)

A powerful Salesforce Lightning Web Component that enables System Administrators to compare, copy, and manage user permissions across multiple users in a visual, side-by-side interface.

## 🎯 Overview

The User Permission Comparison Tool streamlines permission management by allowing admins to:
- **Compare** permissions for 2-5 users simultaneously
- **Visualize** differences in Permission Sets, Permission Set Groups, Queues, and Public Groups
- **Copy** permissions from a reference user to other users with a few clicks
- **Remove** permissions with confirmation and audit trail
- **Search** users with intelligent typeahead by name, email, or username

Perfect for onboarding new users, conducting permission audits, standardizing access across teams, or troubleshooting access issues.

## ✨ Key Features

### 🔍 Smart User Search
- **Intelligent Typeahead**: Search by name, email, or username with debounced search (300ms)
- **Visual Selection**: Selected users appear as chips with clear identification
- **Flexible Input**: Add or remove user rows dynamically (2-5 users)

### 📊 Side-by-Side Comparison
- **Four Permission Types**: Permission Sets, Permission Set Groups, Queues, Public Groups
- **Reference User**: Designate one user as the baseline for comparisons
- **Collapsible Sections**: Independently collapse/expand each permission type per column
- **Visual Indicators**: Golden highlight for reference user, shared items highlighted

### 📋 Copy Operations
- **Single Item Copy**: Copy any permission to selected users with one click
- **Bulk Copy All**: Copy all permissions of a specific type from reference user
- **Smart Targeting**: Automatically excludes users who already have the item
- **Result Summary**: Per-user outcome showing copied vs. skipped items

### 🗑️ Remove Operations
- **Confirmation Required**: Modal confirmation before any deletion
- **Item-by-Item**: Focused removal with clear context display
- **Managed Package Protection**: Cannot remove managed package PS/PSG
- **Audit Trail**: All removals logged in Salesforce Setup Audit Trail

### 🔒 Security & Compliance
- **Sharing Enforced**: Respects record-level security (`with sharing`)
- **Field-Level Security**: All queries use `WITH SECURITY_ENFORCED`
- **Admin-Only**: Intended for System Administrator profiles
- **Audit Trail**: Automatic logging of all permission changes

## 📸 Screenshots

### Main Comparison View
![Comparison Grid](./images/comparison-grid.png)
*Side-by-side permission comparison with reference user highlighted*

### Copy Modal
![Copy Modal](./images/copy-modal.png)
*Select target users and items to copy with visual feedback*

### Remove Confirmation
![Remove Modal](./images/remove-modal.png)
*Confirmation dialog with details before removing access*

## 🚀 Quick Start

### Prerequisites
- Salesforce org with API version 61.0 or higher
- System Administrator profile or equivalent permissions
- Lightning Experience enabled

### Installation

1. **Clone the repository**
   ```bash
   git clone https://github.com/yourusername/user-permission-comparison.git
   cd user-permission-comparison
   ```

2. **Deploy to your org**
   ```bash
   sf project deploy start --source-path force-app/main/default
   ```

3. **Assign permissions**
   - Ensure users have access to the `UserPermissionComparisonController` Apex class
   - System Administrators have implicit access

4. **Add to Lightning Page**
   - Edit any App Page, Record Page, or Home Page
   - Drag the **User Permission Comparison** component from the component palette
   - Save and activate the page

### First Use

1. **Search for users**: Type at least 2 characters to trigger search
2. **Select 2-5 users**: Click on search results to add users
3. **Click Compare Users**: View side-by-side permission comparison
4. **Set Reference User**: Click "Set as Reference" on any column
5. **Copy or Remove**: Use action buttons to manage permissions

## 📚 Documentation

- **[Architecture Overview](./ARCHITECTURE.md)** - System design, component structure, and diagrams
- **[Technical Reference](./TECHNICAL_REFERENCE.md)** - Deep-dive into Apex controller and LWC implementation
- **[User Guide](./USER_GUIDE.md)** - Step-by-step workflows and best practices
- **[API Reference](./API_REFERENCE.md)** - Complete Apex method documentation
- **[Security Model](./SECURITY.md)** - Security architecture and compliance
- **[Troubleshooting](./TROUBLESHOOTING.md)** - Common issues and solutions

## 🏗️ Architecture

```mermaid
graph TB
    A[Lightning Web Component] -->|Wire Service| B[Apex Controller]
    B -->|WITH SECURITY_ENFORCED| C[Salesforce Database]
    C -->|PermissionSetAssignment| D[Permission Sets]
    C -->|GroupMember| E[Queues & Groups]
    C -->|User Profile| F[User Data]
    
    A -->|User Actions| G[Copy Modal]
    A -->|User Actions| H[Remove Modal]
    G -->|DML| B
    H -->|DML| B
    
    style A fill:#0070d2,stroke:#005fb2,color:#fff
    style B fill:#f4bc25,stroke:#c59617,color:#000
    style C fill:#16325c,stroke:#0b1a2e,color:#fff
```

For detailed architecture diagrams, see [ARCHITECTURE.md](./ARCHITECTURE.md).

## 🔧 Technical Stack

| Component | Technology | Version |
|-----------|-----------|---------|
| Frontend | Lightning Web Components | 61.0+ |
| Backend | Apex | 66.0 |
| Styling | Salesforce Lightning Design System | Latest |
| Security | `with sharing` + `WITH SECURITY_ENFORCED` | - |
| Testing | Apex Test Classes | 100% coverage |

## 🧪 Testing

The component includes comprehensive test coverage:

```bash
# Run all tests
sf apex run test --class-names UserPermissionComparisonControllerTest --result-format human

# View code coverage
sf apex get test --code-coverage --result-format human
```

**Test Coverage**: 100% (all methods and branches covered)

See [UserPermissionComparisonControllerTest.cls](../force-app/main/default/classes/UserPermissionComparisonControllerTest.cls) for test implementation details.

## 📊 Performance

- **Debounced Search**: 300ms delay reduces unnecessary Apex calls
- **Cacheable Reads**: Initial data fetch is cached for performance
- **Atomic DML**: All copy/remove operations use single transactions
- **Pre-flight Deduplication**: Prevents duplicate assignments before DML

## 🛡️ Security Considerations

- **Sharing Mode**: `with sharing` enforces record-level security
- **Field-Level Security**: All SOQL queries include `WITH SECURITY_ENFORCED`
- **Managed Package Protection**: Cannot remove managed package PS/PSG
- **Audit Trail**: All operations logged in Setup Audit Trail
- **Admin-Only**: Component should be restricted to System Administrators

See [SECURITY.md](./SECURITY.md) for detailed security architecture.

## 🤝 Contributing

We welcome contributions! Please see [CONTRIBUTING.md](./CONTRIBUTING.md) for guidelines.

### Development Setup

1. Fork the repository
2. Create a feature branch: `git checkout -b feature/my-new-feature`
3. Make your changes with tests
4. Commit with meaningful messages: `git commit -am 'Add new feature'`
5. Push to the branch: `git push origin feature/my-new-feature`
6. Submit a pull request

## 📝 Changelog

See [CHANGELOG.md](./CHANGELOG.md) for version history and release notes.

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](../LICENSE) file for details.

## 👥 Authors

- **Rahul Gupta** - Initial development (2026)

## 🙏 Acknowledgments

- Salesforce Lightning Design System for UI components
- Salesforce Developer Community for best practices
- Contributors and testers

## 📧 Support

For issues, questions, or contributions:
- **GitHub Issues**: [Report a bug](https://github.com/yourusername/user-permission-comparison/issues)
- **Discussions**: [Ask a question](https://github.com/yourusername/user-permission-comparison/discussions)
- **Documentation**: [View detailed docs](./ARCHITECTURE.md)

## 🔗 Resources

- [Salesforce Developer Documentation](https://developer.salesforce.com/)
- [Lightning Web Components Guide](https://developer.salesforce.com/docs/component-library/documentation/en/lwc)
- [Apex Developer Guide](https://developer.salesforce.com/docs/atlas.en-us.apexcode.meta/apexcode/)
- [Salesforce Security Best Practices](https://developer.salesforce.com/docs/atlas.en-us.securityImplGuide.meta/securityImplGuide/)

---

**Made with ❤️ for Salesforce Administrators**
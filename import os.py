import os

# Define the folder structure
folder_structure = {
    "🔧 Architecture": [
        "System Architecture",
        "Network Layouts",
        "Data Flow Diagrams",
        "Access Diagrams",
        "Infrastructure Overview",
        "Cloud Environment Design"
    ],
    "⚙️ Configuration": [
        "Environment Setup",
        "Parameter Lists",
        "Module Configurations",
        "Security Settings",
        "Naming Conventions",
        "Tenant Refresh & Copy Procedures",
        "Environment Variables",
        "Feature Flags",
        "System Settings"
    ],
    "🔗 Integrations": [
        "API Documentation",
        "Middleware Setup",
        "Interface Specs",
        "SSO Configuration",
        "AD Sync Documentation",
        "ERP to Payroll Integration",
        "Cross-System Data Mapping",
        "Integration Testing Plans"
    ],
    "🔄 Workflows & Processes": [
        "Business Process Flows",
        "Onboarding Flows",
        "Approval Chains",
        "Operational Workflows",
        "Automation Scripts",
        "Scheduled Jobs",
        "Manual Task Guides"
    ],
    "🛠️ Troubleshooting": [
        "Known Issues",
        "Error Resolution Guides",
        "FAQ Pages",
        "Logs & Diagnostics",
        "Incident Reports",
        "Root Cause Analysis",
        "Support Escalation Paths"
    ],
    "📦 Release Notes": [
        "Version History",
        "Patch Notes",
        "Upgrade Logs",
        "Deployment Records",
        "Feature Release Summaries",
        "Rollback Procedures"
    ],
    "📜 SOPs (Standard Operating Procedures)": [
        "User Management SOPs",
        "Maintenance SOPs",
        "Access Provisioning",
        "Backup & Restore SOPs",
        "Change Management SOPs",
        "Incident Response SOPs",
        "Documentation Standards"
    ],
    "📁 Templates": [
        "SOP Template",
        "Report Template",
        "Meeting Notes Template",
        "Integration Checklist Template",
        "Configuration Template",
        "Vendor Forms",
        "Reference PDFs"
    ],
    "🗃️ Archive": [
        "Retired Procedures",
        "Superseded Documents",
        "Legacy Configs",
        "Historical Reports",
        "Old Meeting Notes",
        "Deprecated Workflows"
    ],
    "🧩 General": [
        "Cross-System Standards",
        "IT Policies",
        "Compliance Checklists",
        "Training Materials",
        "Onboarding Guides",
        "Meeting Notes",
        "Shared Services Documentation",
        "Naming Conventions",
        "Shared Troubleshooting Guides"
    ]
}

# Get the Downloads folder path
downloads_path = os.path.join(os.path.expanduser("~"), "Downloads")
base_folder = os.path.join(downloads_path, "Documentation_Categories")

# Create the base folder
os.makedirs(base_folder, exist_ok=True)

# Create folders and subfolders
for main_folder, subfolders in folder_structure.items():
    main_folder_path = os.path.join(base_folder, main_folder)
    os.makedirs(main_folder_path, exist_ok=True)
    for subfolder in subfolders:
        subfolder_path = os.path.join(main_folder_path, subfolder)
        os.makedirs(subfolder_path, exist_ok=True)

print(f"All folders have been created in: {base_folder}")

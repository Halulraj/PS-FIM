# PS-FIM (PowerShell File Integrity Monitor)

A lightweight, professional-grade Host-based Intrusion Detection System (HIDS) developed in PowerShell. This tool monitors directory integrity using cryptographic hashing and tracks unauthorized changes with user-action attribution.

## 🚀 Features
- **SHA-256 Integrity Verification:** Detects even single-bit changes in file content.
- **Real-time Monitoring:** Continuous scanning with configurable intervals.
- **Security Hardening:** Automatically protects the baseline database with 'Read-Only' and 'Hidden' attributes.
- **User Attribution:** Identifies the specific Windows user responsible for file modifications via ACL lookups.
- **Detailed Logging:** Generates security-event logs for auditing.

## 🛠️ Configuration
Edit the `config.json` file to customize your environment:
- `MonitorPath`: The directory to secure.
- `ScanInterval`: Frequency of checks (in seconds).
- `Exclusions`: Define specific file types or names to ignore.

## 📋 Requirements
- Windows PowerShell 5.1+
- Administrator privileges (required for retrieving Owner/ACL information)
-
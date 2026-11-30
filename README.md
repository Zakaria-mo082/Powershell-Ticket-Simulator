# Powershell-Ticket-Simulator

# Jira Service Management (JSM) Help Desk Automation with PowerShell

A hands-on IT support and automation lab using **PowerShell** and the **Jira Cloud REST API v3** to authenticate securely, inspect workflow transitions, audit ticket state, post resolution notes, and transition issues in project **`ZIS`** on `https://zakariamo082.atlassian.net`.

## Overview & Scope

* **Target Environment:** Jira Cloud (`https://zakariamo082.atlassian.net`), project key `ZIS`
* **Authentication:** Atlassian API token paired with account email (`zakaria.mo082@gmail.com`) and encoded as Base64 for HTTP `Authorization: Basic` headers
* **Tickets in Scope:** `ZIS-1`, `ZIS-3`, `ZIS-4`, and `ZIS-5`
* **Workflow Findings:** Valid workflow transition IDs vary by issue type and current status (for example, using transition ID `761` where supported, and diagnosing HTTP `400` responses when an invalid transition ID is sent)

## Security & Credential Handling

* **Base64 vs. Encryption:** Base64 encoding (`[Convert]::ToBase64String(...)`) formats credentials for the HTTP Basic Auth header—it is **encoding, not encryption**, and can be decoded back to plain text.
* **No Hardcoded Secrets:** API tokens and encoded auth headers are never hardcoded in scripts or committed to source control.
* **Runtime & Local Protection:** Tokens are read at runtime (`Read-Host -AsSecureString` / zeroed `BSTR` or environment variables) or protected locally on Windows via DPAPI (`ConvertFrom-SecureString` / `ConvertTo-SecureString`).

## Core PowerShell Workflow


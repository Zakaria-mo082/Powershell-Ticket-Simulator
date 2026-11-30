#Requires -Version 5.1
<#
.SYNOPSIS
    All-in-One Jira Service Management (JSM) Help Desk Automation Script
.DESCRIPTION
    Authenticates to Jira Cloud REST API v3, inspects ticket workflows/transitions,
    updates ticket fields/comments, and transitions tickets to Resolved.
#>

# ==========================================
# 1. AUTHENTICATION FUNCTION
# ==========================================
function Connect-JSM {
    param(
        [string]$SiteUrl = "https://zakariamo082.atlassian.net",
        [string]$Email   = "zakaria.mo082@gmail.com"
    )

    $secToken = Read-Host "Enter Atlassian API Token" -AsSecureString
    $bstr = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($secToken)
    try {
        $token = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($bstr).Trim()
    }
    finally {
        [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
    }

    $b64 = [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes("${Email}:${token}"))
    $script:Headers = @{
        Authorization  = "Basic $b64"
        "Content-Type" = "application/json"
        Accept         = "application/json"
    }
    $script:SiteUrl = $SiteUrl

    $script:Me = Invoke-RestMethod "$SiteUrl/rest/api/3/myself" -Headers $script:Headers
    Write-Host "`nConnected as $($script:Me.displayName) ($($script:Me.emailAddress)) on $SiteUrl" -ForegroundColor Cyan
}

# ==========================================
# 2. INSPECT TRANSITIONS & AUDIT TICKETS
# ==========================================
function Get-JSMTicketTransitions {
    param([Parameter(Mandatory)][string]$IssueKey)

    $t = Invoke-RestMethod "$script:SiteUrl/rest/api/3/issue/$IssueKey/transitions" -Headers $script:Headers
    Write-Host "`n=== Available Transitions for $IssueKey ===" -ForegroundColor Yellow
    $t.transitions | ForEach-Object {
        [PSCustomObject]@{
            Id       = $_.id
            Name     = $_.name
            ToStatus = $_.to.name
        }
    } | Format-Table -AutoSize
}

function Get-JSMAuditReport {
    param([string[]]$IssueKeys = @("ZIS-1", "ZIS-3", "ZIS-4", "ZIS-5"))

    Write-Host "`n=== JSM Ticket Audit Report ===" -ForegroundColor Cyan
    $IssueKeys | ForEach-Object {
        $issue = Invoke-RestMethod "$script:SiteUrl/rest/api/3/issue/$_" -Headers $script:Headers
        [PSCustomObject]@{
            Key      = $issue.key
            Summary  = $issue.fields.summary
            Status   = $issue.fields.status.name
            Priority = $issue.fields.priority.name
            Assignee = if ($issue.fields.assignee) { $issue.fields.assignee.displayName } else { "Unassigned" }
        }
    } | Format-Table -AutoSize
}

# ==========================================
# 3. UPDATE, COMMENT & RESOLVE TICKET
# ==========================================
function Update-JSMTicket {
    param(
        [Parameter(Mandatory)][string]$IssueKey,
        [string]$Priority,
        [string]$Comment,
        [string]$TransitionId
    )

    # Update Assignee & Priority
    $fields = @{ assignee = @{ accountId = $script:Me.accountId } }
    if ($Priority) { $fields["priority"] = @{ name = $Priority } }

    Invoke-RestMethod "$script:SiteUrl/rest/api/3/issue/$IssueKey" `
        -Method Put `
        -Headers $script:Headers `
        -Body (@{ fields = $fields } | ConvertTo-Json -Depth 5)
    Write-Host "Updated fields on $IssueKey." -ForegroundColor Green

    # Add Comment (Atlassian Document Format)
    if ($Comment) {
        $commentBody = @{
            body = @{
                type    = "doc"
                version = 1
                content = @(
                    @{
                        type    = "paragraph"
                        content = @(@{ type = "text"; text = $Comment })
                    }
                )
            }
        } | ConvertTo-Json -Depth 6

        $res = Invoke-RestMethod "$script:SiteUrl/rest/api/3/issue/$IssueKey/comment" `
            -Method Post `
            -Headers $script:Headers `
            -Body $commentBody
        Write-Host "Added comment $($res.id) to $IssueKey." -ForegroundColor Green
    }

    # Transition Workflow Status
    if ($TransitionId) {
        Invoke-RestMethod "$script:SiteUrl/rest/api/3/issue/$IssueKey/transitions" `
            -Method Post `
            -Headers $script:Headers `
            -Body (@{ transition = @{ id = $TransitionId } } | ConvertTo-Json -Depth 3)
        Write-Host "Transitioned $IssueKey using ID $TransitionId." -ForegroundColor Green
    }
}

# ==========================================
# 4. INTERACTIVE EXECUTION MENU
# ==========================================
Connect-JSM

do {
    Write-Host "`n--- JSM Automation Menu ---" -ForegroundColor Cyan
    Write-Host "1. Audit All Tickets (ZIS-1, ZIS-3, ZIS-4, ZIS-5)"
    Write-Host "2. Check Valid Transition IDs for a Ticket"
    Write-Host "3. Update, Comment & Resolve a Ticket"
    Write-Host "4. Exit & Clear Session Secrets"
    $choice = Read-Host "Select an option (1-4)"

    switch ($choice) {
        "1" { Get-JSMAuditReport }
        "2" {
            $key = Read-Host "Enter Issue Key (e.g., ZIS-1)"
            Get-JSMTicketTransitions -IssueKey $key
        }
        "3" {
            $key   = Read-Host "Enter Issue Key (e.g., ZIS-1)"
            $prio  = Read-Host "Enter Priority (Low / Medium / High) or press Enter to skip"
            $comm  = Read-Host "Enter Resolution Comment or press Enter to skip"
            $trans = Read-Host "Enter Transition ID (e.g., 761) or press Enter to skip"
            Update-JSMTicket -IssueKey $key -Priority $prio -Comment $comm -TransitionId $trans
        }
        "4" {
            Remove-Variable Headers, Me, SiteUrl -Scope Script -ErrorAction SilentlyContinue
            Write-Host "Session cleared. Goodbye!" -ForegroundColor Yellow
        }
    }
} while ($choice -ne "4")
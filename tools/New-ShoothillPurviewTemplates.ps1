#Requires -Version 7.0

<#
.SYNOPSIS
    Generates the Microsoft Purview templates: four sensitivity labels, one DLP policy
    and two retention policies.
.DESCRIPTION
    Each file is a CIPP template row: CIPP writes it to its templates table under the
    file's own RowKey, so the RowKeys below must never change. A changed RowKey would
    leave the old template behind in CIPP next to the new one.

    The names inside the templates must not change either. CIPP finds a label, a policy
    or a rule in a tenant by its name, so a renamed template makes a second one next to
    the first in every tenant that already has it.

    Nothing here encrypts, blocks or deletes. The labels carry no encryption, the DLP
    policy runs in simulation and its rules take no action, and the retention policies
    only keep.
#>
[CmdletBinding()]
param(
    [string]$RepositoryRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'
$labelRoot = Join-Path $RepositoryRoot 'SensitivityLabelTemplate'
$dlpRoot = Join-Path $RepositoryRoot 'DlpCompliancePolicyTemplate'
$retentionRoot = Join-Path $RepositoryRoot 'RetentionCompliancePolicyTemplate'
New-Item -ItemType Directory -Path $labelRoot, $dlpRoot, $retentionRoot -Force | Out-Null

function Write-TemplateRow {
    param(
        [Parameter(Mandatory)][string]$Folder,
        [Parameter(Mandatory)][string]$PartitionKey,
        [Parameter(Mandatory)][string]$Guid,
        [Parameter(Mandatory)][string]$FileName,
        [Parameter(Mandatory)][System.Collections.IDictionary]$Body
    )
    # The three columns CIPP itself writes when one of these templates is saved from its
    # own pages. JSON is kept as an object, not a string, so a change shows up readably in
    # a diff. CIPP's importer accepts either form.
    $row = [ordered]@{
        PartitionKey = $PartitionKey
        RowKey       = $Guid
        JSON         = $Body
    }
    $row | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath (Join-Path $Folder $FileName) -Encoding utf8
}

# ---------------------------------------------------------------------------------------
# Sensitivity labels
# ---------------------------------------------------------------------------------------

# Each label is published by a policy of its own, to everyone, with no default label and
# no mandatory labelling. One shared policy would be tidier, but CIPP would then have to
# add the second, third and fourth label to a policy that already exists, and it sends
# the policy's location again whenever it does that. Whether Microsoft accepts "everyone"
# for a policy that already covers everyone has not been seen, and a refusal would leave
# three labels unpublished. With a policy each, a label's first deployment only ever
# creates things, so the four can be created in any order.

function Write-LabelTemplate {
    param(
        [Parameter(Mandatory)][string]$Guid,
        [Parameter(Mandatory)][string]$FileName,
        [Parameter(Mandatory)][string]$DisplayName,
        [Parameter(Mandatory)][int]$Priority,
        [Parameter(Mandatory)][string]$Tooltip,
        [string]$Footer
    )
    $body = [ordered]@{
        # What people see in Word, Excel, PowerPoint and Outlook.
        DisplayName = $DisplayName
        # The label's own fixed name in the tenant. The prefix keeps it apart from a label
        # the customer already has: CIPP looks a label up by this name, and updates the
        # one it finds.
        Name        = "Shoothill - $DisplayName"
        Comment     = "Shoothill starter label $($Priority + 1) of 4. No encryption. Deployed by CIPP, which writes these settings again on every run."
        Tooltip     = $Tooltip
        # Files and email only: not meetings, sites, groups or Teams.
        ContentType = 'File, Email'
        # The order in the Sensitivity menu, least sensitive first. Microsoft counts from 0.
        Priority    = $Priority
    }
    if ($Footer) {
        # A footer on the document or message, in the wording Microsoft's own default
        # labels use. Left aligned, 10 point, black, with the 15 point margin Word and
        # PowerPoint need.
        $body.ApplyContentMarkingFooterEnabled = $true
        $body.ApplyContentMarkingFooterText = $Footer
        $body.ApplyContentMarkingFooterAlignment = 'Left'
        $body.ApplyContentMarkingFooterFontSize = 10
        $body.ApplyContentMarkingFooterFontColor = '#000000'
        $body.ApplyContentMarkingFooterMargin = 15
    }
    $body.PolicyParams = [ordered]@{
        Name             = "Shoothill - Publish $DisplayName"
        Comment          = "Publishes the Shoothill starter label $DisplayName to everyone. No default label. Labelling is not mandatory."
        ExchangeLocation = 'All'
    }
    Write-TemplateRow -Folder $labelRoot -PartitionKey 'SensitivityLabelTemplate' -Guid $Guid -FileName $FileName -Body $body
}

$labels = @(
    @{
        Guid = '10f6c98f-47ad-5847-b896-f1869acb66b6'; FileName = 'Shoothill-Label-Public.json'; DisplayName = 'Public'; Priority = 0
        Tooltip = 'Information approved for anyone to see, such as published marketing material and anything on the website.'
    }
    @{
        Guid = 'c5a8d1e4-7916-539b-904d-675380578583'; FileName = 'Shoothill-Label-General.json'; DisplayName = 'General'; Priority = 1
        Tooltip = 'Everyday business information that is not meant for the public, but can be shared with customers and suppliers when the work needs it. Most email and documents belong here.'
    }
    @{
        Guid = '5acc25b7-7609-5f45-8aca-4b93431fe229'; FileName = 'Shoothill-Label-Confidential.json'; DisplayName = 'Confidential'; Priority = 2
        Tooltip = 'Sensitive business information that could cause harm in the wrong hands, such as contracts, pricing, staff records and customer data. Share it only with people who need it.'
        Footer = 'Classified as Confidential'
    }
    @{
        Guid = '31237c39-f224-564f-aa9e-bee2933b6033'; FileName = 'Shoothill-Label-Highly-Confidential.json'; DisplayName = 'Highly Confidential'; Priority = 3
        Tooltip = 'The most sensitive information, such as bank and payroll details, legal matters and anything that would seriously harm the business or a person if it got out. Share it with named people only.'
        Footer = 'Classified as Highly Confidential'
    }
)
foreach ($label in $labels) { Write-LabelTemplate @label }

# ---------------------------------------------------------------------------------------
# DLP policy
# ---------------------------------------------------------------------------------------

# Microsoft's built-in sensitive information types, by the names its own U.K. Financial
# Data, U.K. PII and U.K. Access to Medical Reports Act templates use. A built-in type has
# the same name in every tenant. SWIFT codes and IBANs are left out on purpose: they sit
# in the footer of every invoice, so they would bury the matches that matter.
$sensitiveTypes = @(
    'Credit Card Number'
    'EU Debit Card Number'
    'U.K. National Insurance Number (NINO)'
    'U.S. / U.K. Passport Number'
    'U.K. National Health Service Number'
)

function New-DlpRule {
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][string]$Comment,
        [Parameter(Mandatory)][string]$MinCount,
        [string]$MaxCount,
        [Parameter(Mandatory)][ValidateSet('Low', 'High')][string]$Severity
    )
    [ordered]@{
        Name                                = $Name
        Comment                             = $Comment
        ContentContainsSensitiveInformation = @(foreach ($type in $sensitiveTypes) {
                $entry = [ordered]@{ name = $type; minCount = $MinCount }
                # No maxCount means any number from minCount up.
                if ($MaxCount) { $entry.maxCount = $MaxCount }
                $entry
            })
        # Only email sent to, or files shared with, people outside the organisation.
        AccessScope                         = 'NotInOrganization'
        # Stated, so CIPP reports and undoes a block somebody adds in Purview.
        BlockAccess                         = $false
        ReportSeverityLevel                 = $Severity
        Disabled                            = $false
    }
}

$dlpName = 'Shoothill - UK financial and personal data'
$dlpComment = 'Watches for card numbers and UK personal identifiers sent or shared outside the organisation. Simulation only: nothing is blocked and nobody is notified. Deployed by CIPP.'
Write-TemplateRow -Folder $dlpRoot -PartitionKey 'DlpCompliancePolicyTemplate' -Guid '8e003db9-953f-5efd-be5a-596a5ccee91b' -FileName 'Shoothill-UK-Financial-And-Personal-Data.json' -Body ([ordered]@{
        name               = $dlpName
        comments           = $dlpComment
        Comment            = $dlpComment
        # Simulation: the policy runs as if it were on, takes no action and shows people
        # nothing. Microsoft's other values are TestWithNotifications, Enable and Disable.
        Mode               = 'TestWithoutNotifications'
        # Email, SharePoint and OneDrive are what Business Premium licenses. Teams chat
        # and devices need a higher licence, so they are not here.
        ExchangeLocation   = 'All'
        SharePointLocation = 'All'
        OneDriveLocation   = 'All'
        # The split at 10 is Microsoft's own. Its U.K. templates stop counting at 500; the
        # high-count rule here has no upper limit, so nothing above 500 is missed.
        RuleParams         = @(
            New-DlpRule -Name 'Shoothill - UK data shared outside - low count' -MinCount '1' -MaxCount '9' -Severity Low `
                -Comment 'One to nine card numbers or UK personal identifiers going outside the organisation. Recorded only.'
            New-DlpRule -Name 'Shoothill - UK data shared outside - high count' -MinCount '10' -Severity High `
                -Comment 'Ten or more card numbers or UK personal identifiers going outside the organisation. Recorded only.'
        )
    })

# ---------------------------------------------------------------------------------------
# Retention policies
# ---------------------------------------------------------------------------------------

# Seven years in days, as Microsoft's portal counts a year.
$sevenYears = 7 * 365

function Write-RetentionTemplate {
    param(
        [Parameter(Mandatory)][string]$Guid,
        [Parameter(Mandatory)][string]$FileName,
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][string]$Comment,
        [Parameter(Mandatory)][System.Collections.IDictionary]$Locations,
        [Parameter(Mandatory)][ValidateSet('CreationAgeInDays', 'ModificationAgeInDays')][string]$CountedFrom
    )
    $body = [ordered]@{
        name     = $Name
        comments = $Comment
        Comment  = $Comment
        Enabled  = $true
    }
    foreach ($location in $Locations.Keys) { $body[$location] = $Locations[$location] }
    $body.RuleParams = [ordered]@{
        Name                      = "$Name rule"
        RetentionDuration         = $sevenYears
        # Keep only. Nothing is deleted when the seven years end: the policy just stops
        # holding the item.
        RetentionComplianceAction = 'Keep'
        ExpirationDateOption      = $CountedFrom
    }
    Write-TemplateRow -Folder $retentionRoot -PartitionKey 'RetentionCompliancePolicyTemplate' -Guid $Guid -FileName $FileName -Body $body
}

Write-RetentionTemplate -Guid 'e39ea570-3228-5da6-be7c-9193ce100133' -FileName 'Shoothill-Keep-Email-7-Years.json' `
    -Name 'Shoothill - Keep email for 7 years' `
    -Comment 'Keeps a copy of every email for 7 years from the day it was sent or received, even if it is deleted. Deletes nothing. Deployed by CIPP.' `
    -Locations ([ordered]@{ ExchangeLocation = 'All' }) `
    -CountedFrom CreationAgeInDays

# Counted from the last change, so a file still in use is always inside its seven years.
# The Microsoft 365 Groups location covers the files of every team.
Write-RetentionTemplate -Guid '06e5bfe0-733c-5046-9d85-82b183eb84d0' -FileName 'Shoothill-Keep-Files-7-Years.json' `
    -Name 'Shoothill - Keep files for 7 years' `
    -Comment 'Keeps a copy of every file in SharePoint, OneDrive and Microsoft 365 Groups for 7 years from its last change, even if it is deleted. Deletes nothing. Deployed by CIPP.' `
    -Locations ([ordered]@{ SharePointLocation = 'All'; OneDriveLocation = 'All'; ModernGroupLocation = 'All' }) `
    -CountedFrom ModificationAgeInDays

Write-Host 'Wrote 4 sensitivity label templates, 1 DLP policy template and 2 retention policy templates.'

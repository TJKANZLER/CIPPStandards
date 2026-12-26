#Requires -Version 7.0

<#
.SYNOPSIS
    Generates the baseline files in BaselineTemplate/: the four tier baselines and the
    data protection add-ons.
.DESCRIPTION
    A baseline file is what CIPP's catalog imports as a ready-made baseline. CIPP finds
    its own copy by the repository and the baseline's name, so the names below must never
    change: a renamed baseline is imported as a second baseline next to the first.

    Each file is named the way CIPP names a baseline it saves to a repository. CIPP's
    catalog uses that name to show that a changed file is an update to a baseline it
    already has.

    The tier baselines are not written by hand. CIPP's own "Migrate from Standards" code
    is run offline on the templates in StandardsTemplateV2, and what it would save is
    written out. That is why a local clone of CyberDrain/CIPP is needed. No CIPP instance
    is contacted.

    The add-ons each hold the controls for one decision a customer makes, and point at
    the template files in this repository.

    Every control in every file reports only: automatic fixing off, alerts off. A file
    names no tenant. CIPP keeps a baseline's own tenants when a changed file is imported
    again, and takes every control setting from the file. So whether a control fixes
    automatically is decided here, not in CIPP's baseline editor.
#>
[CmdletBinding()]
param(
    [string]$RepositoryRoot = (Split-Path -Parent $PSScriptRoot),
    [Parameter(Mandatory)][string]$CippRepositoryPath,
    # Where the files are written. The check writes them somewhere else to compare.
    [string]$OutputPath
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $RepositoryRoot).Path
$baselineRoot = if ($OutputPath) { $OutputPath } else { Join-Path $root 'BaselineTemplate' }
New-Item -ItemType Directory -Path $baselineRoot -Force | Out-Null

$script:templateRoot = Join-Path $root 'StandardsTemplateV2'
$backend = Join-Path (Resolve-Path -LiteralPath $CippRepositoryPath).Path 'backend'
$migrationScript = Join-Path $backend 'Modules/CIPPCore/Public/Baselines/Invoke-CIPPBaselineMigration.ps1'
$script:definitionRoot = Join-Path $backend 'Config/BaselineStandards'
foreach ($path in @($migrationScript, $script:definitionRoot)) {
    if (-not (Test-Path -LiteralPath $path)) { throw "Not found in the CIPP clone: $path" }
}

function Write-BaselineFile {
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][string]$Description,
        [Parameter(Mandatory)][object[]]$Standards,
        [object[]]$ReferencedTemplates = @()
    )
    # The shape CIPP writes when a baseline is saved to a repository, so its import reads
    # it back. The tenant entry is CIPP's own placeholder: an imported baseline is
    # assigned to nobody until somebody assigns it.
    $file = [ordered]@{
        TemplateType        = 'BaselineTemplate'
        templateName        = $Name
        description         = $Description
        assignedTenants     = @([ordered]@{ label = 'Exported Template'; value = 'Exported Template'; type = 'Tenant' })
        excludedTenants     = @()
        alertEmails         = ''
        alertWebhookUrl     = ''
        disableAlerts       = $false
        stages              = @(
            [ordered]@{
                name            = 'Default'
                logic           = 'and'
                conditions      = @()
                conditionGroups = @()
                standards       = @($Standards)
            }
        )
        referencedTemplates = @($ReferencedTemplates)
    }
    # CIPP's own file name for a baseline: spaces become underscores, then everything
    # that is not a letter, a digit or an underscore is dropped.
    $fileName = ($Name -replace '\s', '_' -replace '[^\w\d_]', '') + '.json'
    $file | ConvertTo-Json -Depth 30 | Set-Content -LiteralPath (Join-Path $baselineRoot $fileName) -Encoding utf8
    $script:written.Add($fileName)
}
$script:written = [System.Collections.Generic.List[string]]::new()

function New-Control {
    # One control, reporting only. Automatic fixing and alerts are stated as off, because
    # CIPP switches alerts on for a control that does not say.
    param([Parameter(Mandatory)][string]$Standard, [Parameter(Mandatory)][string]$Instance, $Variables)
    [ordered]@{
        standard         = $Standard
        instance         = $Instance
        variables        = if ($null -eq $Variables) { [ordered]@{} } else { $Variables }
        remediateEnabled = $false
        alertEnabled     = $false
        alertOnRemediate = $false
    }
}

# ---------------------------------------------------------------------------------------
# Tier baselines, by CIPP's own converter
# ---------------------------------------------------------------------------------------

$tierNames = @('Shoothill - Core', 'Shoothill - Business Premium', 'Shoothill - Enhanced', 'Shoothill - Education')

# Stand-ins for the parts of CIPP the converter calls. It reads the templates from this
# repository and hands back what it would save.
function Get-CIPPBaselineDefinition {
    Get-ChildItem -LiteralPath $script:definitionRoot -Filter '*.json' -Recurse |
        ForEach-Object { Get-Content -LiteralPath $_.FullName -Raw | ConvertFrom-Json -Depth 100 }
}
function Get-CippTable { param($tablename) @{ TableName = $tablename } }
function Get-CIPPAzDataTableEntity {
    param($TableName, $Filter)
    if ($TableName -eq 'templates') {
        Get-ChildItem -LiteralPath $script:templateRoot -Filter '*.json' -File |
            ForEach-Object { Get-Content -LiteralPath $_.FullName -Raw | ConvertFrom-Json -Depth 100 }
    }
}
function ConvertTo-CIPPODataFilterValue { param($Value) $Value }
function Write-LogMessage { }
$script:converted = [System.Collections.Generic.List[object]]::new()
function New-CIPPBaseline {
    param($Baseline, $User, $Source, $SHA)
    $script:converted.Add($Baseline)
    [pscustomobject]@{ GUID = 'offline'; DeltaCount = 0 }
}

. $migrationScript
$null = Invoke-CIPPBaselineMigration -ReportOnly $true

$convertedNames = @($script:converted | ForEach-Object { "$($_.templateName)" })
$unexpected = @($convertedNames | Where-Object { $_ -cnotin $tierNames })
$missing = @($tierNames | Where-Object { $_ -cnotin $convertedNames })
if ($unexpected.Count -gt 0 -or $missing.Count -gt 0 -or $convertedNames.Count -ne $tierNames.Count) {
    throw "CIPP's converter returned: $($convertedNames -join '; '). Expected exactly: $($tierNames -join '; ')."
}

foreach ($name in $tierNames) {
    $baseline = $script:converted | Where-Object { "$($_.templateName)" -ceq $name }
    if (@($baseline.stages).Count -ne 1) { throw "$name did not convert to a single stage." }
    $controls = foreach ($config in @($baseline.stages[0].standards)) {
        New-Control -Standard "$($config.standard)" -Instance "$($config.instance)" -Variables $config.variables
    }
    Write-BaselineFile -Name $name -Description "$($baseline.description)" -Standards @($controls)
}

# ---------------------------------------------------------------------------------------
# Data protection add-ons
# ---------------------------------------------------------------------------------------

function Get-TemplateReference {
    # Reads one template file of this repository: its type, its ID and the name CIPP's
    # picker shows for it.
    param([Parameter(Mandatory)][string]$Path, [Parameter(Mandatory)][string]$NameField)
    $row = Get-Content -LiteralPath (Join-Path $root $Path) -Raw | ConvertFrom-Json -Depth 30
    $label = "$($row.JSON.$NameField)"
    if (-not $row.RowKey -or -not $row.PartitionKey -or -not $label) { throw "$Path has no RowKey, PartitionKey or $NameField." }
    [pscustomobject]@{ Path = $Path; Partition = "$($row.PartitionKey)"; Guid = "$($row.RowKey)"; Label = $label }
}

function Write-AddOn {
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][string]$Description,
        # CIPP's control for this kind of template, and the setting that holds the choice.
        [Parameter(Mandatory)][string]$Standard,
        [Parameter(Mandatory)][string]$Variable,
        [Parameter(Mandatory)][string]$NameField,
        [Parameter(Mandatory)][string[]]$TemplatePaths
    )
    $references = @(foreach ($path in $TemplatePaths) { Get-TemplateReference -Path $path -NameField $NameField })
    $controls = foreach ($reference in $references) {
        # A control that can be added more than once is told apart by what follows the #.
        # The start of the template's own ID keeps it the same on every run.
        New-Control -Standard $Standard -Instance "$Standard#$($reference.Guid.Substring(0, 8))" -Variables ([ordered]@{
                $Variable = [ordered]@{ label = $reference.Label; value = $reference.Guid }
            })
    }
    # CIPP brings these files in before it creates the baseline, so the baseline never
    # points at a template CIPP does not have yet.
    $manifest = foreach ($reference in $references) {
        [ordered]@{ partition = $reference.Partition; guid = $reference.Guid; displayName = $reference.Label; path = $reference.Path }
    }
    Write-BaselineFile -Name $Name -Description $Description -Standards @($controls) -ReferencedTemplates @($manifest)
}

# Least sensitive first, so the labels are created in the order of the Sensitivity menu.
Write-AddOn -Name 'Shoothill - Add-on: Sensitivity labels' `
    -Description 'Four sensitivity labels for files and email: Public, General, Confidential and Highly Confidential. No encryption. Assign only customers who have agreed to them and have no labels of their own. See DATA-PROTECTION.md.' `
    -Standard 'SensitivityLabelTemplate' -Variable 'sensitivityLabelTemplate' -NameField 'DisplayName' -TemplatePaths @(
    'SensitivityLabelTemplate/Shoothill-Label-Public.json'
    'SensitivityLabelTemplate/Shoothill-Label-General.json'
    'SensitivityLabelTemplate/Shoothill-Label-Confidential.json'
    'SensitivityLabelTemplate/Shoothill-Label-Highly-Confidential.json'
)

Write-AddOn -Name 'Shoothill - Add-on: DLP simulation' `
    -Description 'One DLP policy that watches for card numbers and UK personal identifiers going outside the organisation. Simulation only: nothing is blocked and nobody is notified. See DATA-PROTECTION.md.' `
    -Standard 'DlpCompliancePolicyTemplate' -Variable 'dlpCompliancePolicyTemplate' -NameField 'name' -TemplatePaths @(
    'DlpCompliancePolicyTemplate/Shoothill-UK-Financial-And-Personal-Data.json'
)

Write-AddOn -Name 'Shoothill - Add-on: Keep email for 7 years' `
    -Description 'One retention policy that keeps every email for 7 years and deletes nothing. Assign only customers who have agreed the period. See DATA-PROTECTION.md.' `
    -Standard 'RetentionCompliancePolicyTemplate' -Variable 'retentionCompliancePolicyTemplate' -NameField 'name' -TemplatePaths @(
    'RetentionCompliancePolicyTemplate/Shoothill-Keep-Email-7-Years.json'
)

Write-AddOn -Name 'Shoothill - Add-on: Keep files for 7 years' `
    -Description 'One retention policy that keeps every file in SharePoint, OneDrive and Microsoft 365 Groups for 7 years and deletes nothing. It stops anyone deleting a site, library or list and uses SharePoint storage. Assign only customers who have asked for it. See DATA-PROTECTION.md.' `
    -Standard 'RetentionCompliancePolicyTemplate' -Variable 'retentionCompliancePolicyTemplate' -NameField 'name' -TemplatePaths @(
    'RetentionCompliancePolicyTemplate/Shoothill-Keep-Files-7-Years.json'
)

Write-Host "Wrote $($script:written.Count) baseline files to $baselineRoot`: $($script:written -join ', ')"

#Requires -Version 7.0

<#
.SYNOPSIS
    Checks that the templates survive CIPP's "Migrate from Standards" unchanged.
.DESCRIPTION
    Runs CIPP's own migration code against the templates in StandardsTemplateV2,
    offline. It needs a local clone of CyberDrain/CIPP and never contacts a CIPP
    instance: the table reads and the final save are replaced by stand-ins below.
#>
[CmdletBinding()]
param(
    [string]$RepositoryRoot = (Split-Path -Parent $PSScriptRoot),
    [Parameter(Mandatory)][string]$CippRepositoryPath
)

$ErrorActionPreference = 'Stop'
$templateRoot = Join-Path (Resolve-Path -LiteralPath $RepositoryRoot).Path 'StandardsTemplateV2'
$backend = Join-Path (Resolve-Path -LiteralPath $CippRepositoryPath).Path 'backend'
$migrationScript = Join-Path $backend 'Modules/CIPPCore/Public/Baselines/Invoke-CIPPBaselineMigration.ps1'
$definitionRoot = Join-Path $backend 'Config/BaselineStandards'
foreach ($path in @($migrationScript, $definitionRoot)) {
    if (-not (Test-Path -LiteralPath $path)) {
        [Console]::Error.WriteLine("ERROR: Not found in the CIPP clone: $path. If the clone is current, CIPP has moved its Baselines code and this check needs updating.")
        exit 1
    }
}

# A classic setting with no Baselines equivalent is dropped and the Baselines default
# applies. Each of these is safe only while the template still holds the value shown and
# the default of the variable that replaced it still means the same. Anything else
# dropped is an error.
$noUsers = '#microsoft.graph.noDeviceRegistrationMembership'
$knownDropped = @{
    'intuneDeviceRegLocalAdmins.disableRegisteringUsers'                 = @{ Replacement = 'registeringUsers';  TemplateValue = $true;      Default = $noUsers; Meaning = 'no users' }
    'intuneRestrictUserDeviceJoin.disableUserDeviceJoin'                 = @{ Replacement = 'allowedToJoin';     TemplateValue = $true;      Default = $noUsers; Meaning = 'no users' }
    'intuneRestrictUserDeviceRegistration.disableUserDeviceRegistration' = @{ Replacement = 'allowedToRegister'; TemplateValue = $true;      Default = $noUsers; Meaning = 'no users' }
    'AdminSSPR.state'                                                    = @{ Replacement = 'allowSSPR';         TemplateValue = 'disabled'; Default = $false;   Meaning = 'off' }
}

# Stand-ins for the parts of CIPP the migration calls. Nothing is read from or written to CIPP.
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
$captured = [System.Collections.Generic.List[object]]::new()
function New-CIPPBaseline {
    param($Baseline, $User, $Source, $SHA)
    $script:captured.Add($Baseline)
    [pscustomobject]@{ GUID = 'offline'; DeltaCount = 0 }
}

try {
    . $migrationScript
    $result = Invoke-CIPPBaselineMigration -ReportOnly $true
}
catch {
    [Console]::Error.WriteLine("ERROR: CIPP's migration code could not be run offline: $($_.Exception.Message)")
    exit 1
}

$errors = [System.Collections.Generic.List[string]]::new()
$notes = [System.Collections.Generic.List[string]]::new()
$definitions = @{}
foreach ($definition in Get-CIPPBaselineDefinition) { $definitions["$($definition.name)"] = $definition }

$sources = @{}
foreach ($file in Get-ChildItem -LiteralPath $templateRoot -Filter '*.json' -File) {
    $inner = (Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json -Depth 100).JSON | ConvertFrom-Json -Depth 100
    $sources[$inner.templateName] = $inner
}

foreach ($template in $result.templates) {
    $name = $template.templateName
    $expectedCount = @($sources[$name].standards.PSObject.Properties).Count
    if ($template.status -ne 'Migrated') {
        $errors.Add("$name would not migrate: $($template.status) $($template.detail)")
    }
    if ($template.standardsCount -ne $expectedCount) {
        $errors.Add("$name has $expectedCount controls but $($template.standardsCount) would reach the baseline.")
    }
    foreach ($warning in $template.warnings) {
        if ($warning -match "^(?<standard>[^:]+): '(?<key>[^']+)' does not map to a V3 variable") {
            $id = "$($Matches.standard).$($Matches.key)"
            $known = $knownDropped[$id]
            $value = $sources[$name].standards.($Matches.standard).($Matches.key)
            if ($null -ne $value -and $value.PSObject.Properties.Name -contains 'value') { $value = $value.value }
            $variable = if ($known) { $definitions[$Matches.standard].variables.($known.Replacement) }
            if ($known -and $null -ne $variable -and
                $value -is $known.TemplateValue.GetType() -and $value -eq $known.TemplateValue -and
                $variable.default -is $known.Default.GetType() -and $variable.default -eq $known.Default) {
                $notes.Add("$id is dropped; the Baselines default ($($known.Replacement) = $($known.Meaning)) means the same.")
            }
            else {
                $errors.Add("$name / $warning")
            }
        }
        elseif ($warning -match 'no V3 definition|skipped|verify the semantics') {
            $errors.Add("$name / $warning")
        }
    }
}

foreach ($baseline in $captured) {
    $name = $baseline.templateName
    if (@($baseline.stages).Count -ne 1) { $errors.Add("$name would not arrive as a single stage.") }
    if ($baseline.disableScheduledRuns -ne $true) { $errors.Add("$name would arrive with scheduled runs on.") }
    foreach ($tenant in @($baseline.assignedTenants)) {
        if ("$($tenant.value)" -notin @('Exported Template', 'Template Tenant')) {
            $errors.Add("$name would arrive assigned to a real tenant: $($tenant.value)")
        }
    }
    foreach ($config in @($baseline.stages[0].standards)) {
        if ($config.remediateEnabled -ne $false) { $errors.Add("$name / $($config.standard) would arrive with automatic fixing on.") }
        foreach ($setting in @($config.variables.PSObject.Properties)) {
            $variable = $definitions[$config.standard].variables.($setting.Name)
            $options = @($variable.options | Where-Object { $null -ne $_ })
            if ($options.Count -gt 0 -and $variable.multiple -ne $true -and
                -not ($options | Where-Object { "$($_.value)" -ceq "$($setting.Value)" })) {
                $errors.Add("$name / $($config.standard).$($setting.Name) = '$($setting.Value)' is not a Baselines option.")
            }
            if ($variable.type -eq 'switch' -and $setting.Value -isnot [bool]) {
                $errors.Add("$name / $($config.standard).$($setting.Name) = '$($setting.Value)' is not on or off.")
            }
        }
    }
}
if ($captured.Count -ne $sources.Count) {
    $errors.Add("$($sources.Count) templates but $($captured.Count) baselines would be created.")
}

if ($errors.Count -gt 0) {
    foreach ($message in $errors) { [Console]::Error.WriteLine("ERROR: $message") }
    [Console]::Error.WriteLine("FAIL: $($errors.Count) error(s).")
    exit 1
}

foreach ($note in $notes) { Write-Output "NOTE: $note" }
$controls = ($captured | ForEach-Object { @($_.stages[0].standards).Count } | Measure-Object -Sum).Sum
Write-Output "PASS: $($captured.Count) templates would migrate to $($captured.Count) baselines with all $controls controls, report-only, unassigned and with scheduled runs off."

#Requires -Version 7.0

<#
.SYNOPSIS
    Checks the Microsoft Purview templates: the sensitivity labels, the DLP policy and
    the retention policies.
.DESCRIPTION
    Without parameters it checks the files alone, the guide's tables, and that the
    generator still produces exactly these files. With -CippRepositoryPath it also runs
    CIPP's own code on them offline: the code that imports a repository file, the code
    that saves a template, the code that lists templates, and the Baselines code that
    checks a tenant and deploys to it. Microsoft
    is replaced by a stand-in tenant that keeps what it is sent, so no CIPP instance and
    no tenant is contacted.

    The stand-in tenant answers the way CIPP's own tests say Microsoft answers. It proves
    what CIPP would send. It cannot prove that Microsoft accepts it.
#>
[CmdletBinding()]
param(
    [string]$RepositoryRoot = (Split-Path -Parent $PSScriptRoot),
    [string]$CippRepositoryPath
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $RepositoryRoot).Path
$errors = [System.Collections.Generic.List[string]]::new()

# ---- What the files must hold --------------------------------------------------------------------
# Kept apart from the generator's own copy on purpose, so a slip in one shows up against the other.

# Each label has a publishing policy of its own, so a label's first deployment only ever
# creates things and never has to change a policy that already exists.
function Get-LabelPolicyName { param([string]$DisplayName) "Shoothill - Publish $DisplayName" }
$labels = [ordered]@{
    'Shoothill-Label-Public.json'              = @{ RowKey = '10f6c98f-47ad-5847-b896-f1869acb66b6'; DisplayName = 'Public'; Priority = 0; Footer = $null }
    'Shoothill-Label-General.json'             = @{ RowKey = 'c5a8d1e4-7916-539b-904d-675380578583'; DisplayName = 'General'; Priority = 1; Footer = $null }
    'Shoothill-Label-Confidential.json'        = @{ RowKey = '5acc25b7-7609-5f45-8aca-4b93431fe229'; DisplayName = 'Confidential'; Priority = 2; Footer = 'Classified as Confidential' }
    'Shoothill-Label-Highly-Confidential.json' = @{ RowKey = '31237c39-f224-564f-aa9e-bee2933b6033'; DisplayName = 'Highly Confidential'; Priority = 3; Footer = 'Classified as Highly Confidential' }
}
$labelKeys = @('DisplayName', 'Name', 'Comment', 'Tooltip', 'ContentType', 'Priority', 'PolicyParams')
# The footer settings, in the order the generator writes them.
$footerSettings = [ordered]@{
    ApplyContentMarkingFooterEnabled   = $true
    ApplyContentMarkingFooterText      = $null   # per label, from the table above
    ApplyContentMarkingFooterAlignment = 'Left'
    ApplyContentMarkingFooterFontSize  = 10
    ApplyContentMarkingFooterFontColor = '#000000'
    ApplyContentMarkingFooterMargin    = 15
}

$dlpFile = 'Shoothill-UK-Financial-And-Personal-Data.json'
$dlpRowKey = '8e003db9-953f-5efd-be5a-596a5ccee91b'
$dlpName = 'Shoothill - UK financial and personal data'
$dlpKeys = @('name', 'comments', 'Comment', 'Mode', 'ExchangeLocation', 'SharePointLocation', 'OneDriveLocation', 'RuleParams')
$dlpRuleKeys = @('Name', 'Comment', 'ContentContainsSensitiveInformation', 'AccessScope', 'BlockAccess', 'ReportSeverityLevel', 'Disabled')
# Microsoft's built-in sensitive information types, with the fixed ID on each type's
# "entity definition" page at learn.microsoft.com/purview (read 26 December 2026). The
# names are the ones Microsoft's own U.K. DLP templates use.
$sensitiveTypes = [ordered]@{
    'Credit Card Number'                    = '50842eb7-edc8-4019-85dd-5a5c1f2bb085'
    'EU Debit Card Number'                  = '0e9b3178-9678-47dd-a509-37222ca96b42'
    'U.K. National Insurance Number (NINO)' = '16c07343-c26f-49d2-a987-3daf717e94cc'
    'U.S. / U.K. Passport Number'           = '178ec42a-18b4-47cc-85c7-d62c92fd67f8'
    'U.K. National Health Service Number'   = '3192014e-2a16-44e9-aa69-4b20375c9a78'
}
$dlpRules = [ordered]@{
    'Shoothill - UK data shared outside - low count'  = @{ Min = '1'; Max = '9'; Severity = 'Low' }
    'Shoothill - UK data shared outside - high count' = @{ Min = '10'; Max = $null; Severity = 'High' }
}

$retention = [ordered]@{
    'Shoothill-Keep-Email-7-Years.json' = @{ RowKey = 'e39ea570-3228-5da6-be7c-9193ce100133'; Name = 'Shoothill - Keep email for 7 years'; Locations = @('ExchangeLocation'); CountedFrom = 'CreationAgeInDays' }
    'Shoothill-Keep-Files-7-Years.json' = @{ RowKey = '06e5bfe0-733c-5046-9d85-82b183eb84d0'; Name = 'Shoothill - Keep files for 7 years'; Locations = @('SharePointLocation', 'OneDriveLocation', 'ModernGroupLocation'); CountedFrom = 'ModificationAgeInDays' }
}
$retentionRuleKeys = @('Name', 'RetentionDuration', 'RetentionComplianceAction', 'ExpirationDateOption')
$sevenYearsInDays = 2555

$folders = [ordered]@{
    SensitivityLabelTemplate          = @($labels.Keys)
    DlpCompliancePolicyTemplate       = @($dlpFile)
    RetentionCompliancePolicyTemplate = @($retention.Keys)
}

# ---- Helpers -------------------------------------------------------------------------------------

function Read-TemplateRow {
    param([string]$Path, [string]$PartitionKey, [string]$RowKey)

    $name = Split-Path -Leaf $Path
    try {
        $row = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json -Depth 30
    }
    catch {
        $errors.Add("$name`: is not valid JSON: $($_.Exception.Message)")
        return $null
    }
    # The three columns CIPP writes for these templates. Anything else in the file would
    # be written to CIPP's table as it stands.
    $columns = @($row.PSObject.Properties.Name)
    if (($columns -join ',') -cne 'PartitionKey,RowKey,JSON') { $errors.Add("$name`: the columns must be PartitionKey, RowKey, JSON and nothing else. Found: $($columns -join ', ').") }
    if ($row.PartitionKey -cne $PartitionKey) { $errors.Add("$name`: PartitionKey must be $PartitionKey.") }
    if ($row.RowKey -cne $RowKey) { $errors.Add("$name`: RowKey must be $RowKey.") }
    if ($row.JSON -isnot [pscustomobject]) {
        $errors.Add("$name`: JSON must hold an object.")
        return $null
    }
    return $row.JSON
}

function Test-KeySet {
    param([string]$Where, $Object, [string[]]$Expected)
    $actual = @($Object.PSObject.Properties.Name)
    if (($actual -join ',') -cne ($Expected -join ',')) {
        $errors.Add("$Where`: the settings must be exactly $($Expected -join ', '). Found: $($actual -join ', ').")
        return $false
    }
    return $true
}

function Test-Setting {
    param([string]$Where, [string]$Name, $Actual, $Expected)
    $sameType = ($null -ne $Actual) -and ($Actual.GetType() -eq $Expected.GetType() -or ($Actual -is [long] -and $Expected -is [int]))
    if (-not $sameType -or $Actual -cne $Expected) {
        $errors.Add("$Where`: $Name must be $(ConvertTo-Json -InputObject $Expected -Compress). Found: $(ConvertTo-Json -InputObject $Actual -Compress -Depth 5).")
    }
}

# ---- 1. Exactly the expected files ---------------------------------------------------------------
foreach ($folder in $folders.Keys) {
    $folderPath = Join-Path $root $folder
    if (-not (Test-Path -LiteralPath $folderPath)) {
        $errors.Add("$folder/ is missing.")
        continue
    }
    $found = @(Get-ChildItem -LiteralPath $folderPath -Force | ForEach-Object { $_.Name } | Sort-Object)
    $wanted = @($folders[$folder] | Sort-Object)
    if (($found -join '|') -cne ($wanted -join '|')) {
        # CIPP imports every JSON file it finds, so a stray file becomes a template.
        $errors.Add("$folder/ must hold exactly: $($wanted -join ', '). Found: $($found -join ', ').")
    }
}

# ---- 2. Sensitivity labels -----------------------------------------------------------------------
$labelTemplates = [ordered]@{}
foreach ($fileName in $labels.Keys) {
    $path = Join-Path $root "SensitivityLabelTemplate/$fileName"
    if (-not (Test-Path -LiteralPath $path)) { continue }
    $want = $labels[$fileName]
    $label = Read-TemplateRow -Path $path -PartitionKey 'SensitivityLabelTemplate' -RowKey $want.RowKey
    if ($null -eq $label) { continue }
    $labelTemplates[$fileName] = $label

    $expectedKeys = if ($want.Footer) { @($labelKeys[0..5]) + @($footerSettings.Keys) + @('PolicyParams') } else { $labelKeys }
    # An exact list of settings is what keeps encryption, watermarks, sublabels, site and
    # group settings and automatic labelling out: any of them would be an extra setting.
    if (-not (Test-KeySet -Where $fileName -Object $label -Expected $expectedKeys)) { continue }

    Test-Setting $fileName 'DisplayName' $label.DisplayName $want.DisplayName
    # The prefix keeps CIPP from finding, and then rewriting, a label the customer already has.
    Test-Setting $fileName 'Name' $label.Name "Shoothill - $($want.DisplayName)"
    if ($label.Name.Length -gt 64) { $errors.Add("$fileName`: Name is over Microsoft's limit of 64 characters.") }
    Test-Setting $fileName 'ContentType' $label.ContentType 'File, Email'
    Test-Setting $fileName 'Priority' $label.Priority $want.Priority
    foreach ($text in 'Comment', 'Tooltip') {
        if ($label.$text -isnot [string] -or [string]::IsNullOrWhiteSpace($label.$text)) { $errors.Add("$fileName`: $text must be filled in. Microsoft will not create a label without a tooltip.") }
    }
    if ($label.Comment -notmatch 'No encryption') { $errors.Add("$fileName`: the Comment must say the label has no encryption.") }
    if ($want.Footer) {
        foreach ($setting in $footerSettings.Keys) {
            $expected = if ($setting -eq 'ApplyContentMarkingFooterText') { $want.Footer } else { $footerSettings[$setting] }
            Test-Setting $fileName $setting $label.$setting $expected
        }
    }

    # The publishing policy: everyone, no default label, labelling not mandatory. Settings
    # and AdvancedSettings are where a default or mandatory label would be set.
    if (Test-KeySet -Where "$fileName PolicyParams" -Object $label.PolicyParams -Expected @('Name', 'Comment', 'ExchangeLocation')) {
        # A policy of its own. With a shared policy, CIPP would have to add this label to a
        # policy another label made, and would send that policy's location again to do it.
        Test-Setting "$fileName PolicyParams" 'Name' $label.PolicyParams.Name (Get-LabelPolicyName $want.DisplayName)
        Test-Setting "$fileName PolicyParams" 'ExchangeLocation' $label.PolicyParams.ExchangeLocation 'All'
        if ("$($label.PolicyParams.Name)".Length -gt 64) { $errors.Add("$fileName`: the policy name is over Microsoft's limit of 64 characters.") }
        if ($label.PolicyParams.Comment -notmatch 'No default label' -or $label.PolicyParams.Comment -notmatch 'not mandatory') {
            $errors.Add("$fileName`: the policy's Comment must say it sets no default label and that labelling is not mandatory.")
        }
    }
}

# ---- 3. DLP policy -------------------------------------------------------------------------------
$dlp = $null
$dlpPath = Join-Path $root "DlpCompliancePolicyTemplate/$dlpFile"
if (Test-Path -LiteralPath $dlpPath) { $dlp = Read-TemplateRow -Path $dlpPath -PartitionKey 'DlpCompliancePolicyTemplate' -RowKey $dlpRowKey }
if ($null -ne $dlp -and (Test-KeySet -Where $dlpFile -Object $dlp -Expected $dlpKeys)) {
    Test-Setting $dlpFile 'name' $dlp.name $dlpName
    # Simulation: the policy takes no action and shows people nothing.
    Test-Setting $dlpFile 'Mode' $dlp.Mode 'TestWithoutNotifications'
    # Exactly these three places. Teams chat and devices need a licence above Business Premium.
    foreach ($location in 'ExchangeLocation', 'SharePointLocation', 'OneDriveLocation') { Test-Setting $dlpFile $location $dlp.$location 'All' }
    if ($dlp.comments -cne $dlp.Comment -or $dlp.Comment -notmatch 'Simulation only') { $errors.Add("$dlpFile`: comments and Comment must hold the same text, and it must say the policy is simulation only.") }

    $rules = @($dlp.RuleParams)
    if ((@($rules.Name) -join '|') -cne (@($dlpRules.Keys) -join '|')) {
        $errors.Add("$dlpFile`: the rules must be exactly: $(@($dlpRules.Keys) -join '; ').")
    }
    else {
        foreach ($rule in $rules) {
            $where = "$dlpFile rule '$($rule.Name)'"
            $want = $dlpRules[$rule.Name]
            # An exact list of settings is what keeps blocking, notifications, alerts and
            # incident reports out: any of them would be an extra setting.
            if (-not (Test-KeySet -Where $where -Object $rule -Expected $dlpRuleKeys)) { continue }
            Test-Setting $where 'AccessScope' $rule.AccessScope 'NotInOrganization'
            Test-Setting $where 'BlockAccess' $rule.BlockAccess $false
            Test-Setting $where 'Disabled' $rule.Disabled $false
            Test-Setting $where 'ReportSeverityLevel' $rule.ReportSeverityLevel $want.Severity
            if ("$($rule.Comment)" -notmatch 'Recorded only') { $errors.Add("$where`: the Comment must say a match is recorded only.") }

            $types = @($rule.ContentContainsSensitiveInformation)
            if ((@($types.name) -join '|') -cne (@($sensitiveTypes.Keys) -join '|')) {
                $errors.Add("$where`: must look for exactly: $(@($sensitiveTypes.Keys) -join '; ').")
                continue
            }
            foreach ($type in $types) {
                $expectedKeys = if ($want.Max) { @('name', 'minCount', 'maxCount') } else { @('name', 'minCount') }
                if (-not (Test-KeySet -Where "$where, $($type.name)" -Object $type -Expected $expectedKeys)) { continue }
                Test-Setting "$where, $($type.name)" 'minCount' $type.minCount $want.Min
                if ($want.Max) { Test-Setting "$where, $($type.name)" 'maxCount' $type.maxCount $want.Max }
            }
        }
    }
}

# ---- 4. Retention policies -----------------------------------------------------------------------
$retentionTemplates = [ordered]@{}
foreach ($fileName in $retention.Keys) {
    $path = Join-Path $root "RetentionCompliancePolicyTemplate/$fileName"
    if (-not (Test-Path -LiteralPath $path)) { continue }
    $want = $retention[$fileName]
    $policy = Read-TemplateRow -Path $path -PartitionKey 'RetentionCompliancePolicyTemplate' -RowKey $want.RowKey
    if ($null -eq $policy) { continue }
    $retentionTemplates[$fileName] = $policy

    # An exact list is what keeps Teams locations and Preservation Lock out.
    if (-not (Test-KeySet -Where $fileName -Object $policy -Expected (@('name', 'comments', 'Comment', 'Enabled') + $want.Locations + @('RuleParams')))) { continue }
    Test-Setting $fileName 'name' $policy.name $want.Name
    Test-Setting $fileName 'Enabled' $policy.Enabled $true
    foreach ($location in $want.Locations) { Test-Setting $fileName $location $policy.$location 'All' }
    if ($policy.comments -cne $policy.Comment -or $policy.Comment -notmatch 'Deletes nothing') { $errors.Add("$fileName`: comments and Comment must hold the same text, and it must say the policy deletes nothing.") }

    if ($policy.RuleParams -isnot [pscustomobject]) {
        $errors.Add("$fileName`: RuleParams must be one rule, not a list.")
        continue
    }
    if (-not (Test-KeySet -Where "$fileName rule" -Object $policy.RuleParams -Expected $retentionRuleKeys)) { continue }
    Test-Setting "$fileName rule" 'Name' $policy.RuleParams.Name "$($want.Name) rule"
    Test-Setting "$fileName rule" 'RetentionDuration' $policy.RuleParams.RetentionDuration $sevenYearsInDays
    # Keep, never Delete or KeepAndDelete: these policies must not be able to remove anything.
    Test-Setting "$fileName rule" 'RetentionComplianceAction' $policy.RuleParams.RetentionComplianceAction 'Keep'
    Test-Setting "$fileName rule" 'ExpirationDateOption' $policy.RuleParams.ExpirationDateOption $want.CountedFrom
}

# ---- 5. Across all seven files -------------------------------------------------------------------
$tenantNames = [System.Collections.Generic.List[string]]::new()
foreach ($label in $labelTemplates.Values) { $tenantNames.Add($label.Name) }
foreach ($want in $labels.Values) { $tenantNames.Add((Get-LabelPolicyName $want.DisplayName)) }
if ($dlp) {
    $tenantNames.Add($dlp.name)
    foreach ($rule in @($dlp.RuleParams)) { $tenantNames.Add($rule.Name) }
}
foreach ($policy in $retentionTemplates.Values) {
    $tenantNames.Add($policy.name)
    $tenantNames.Add($policy.RuleParams.Name)
}
foreach ($name in $tenantNames) {
    # Everything these templates make in a tenant is told apart from the customer's own by its name.
    if ($name -cnotlike 'Shoothill - *') { $errors.Add("'$name' must start with 'Shoothill - '.") }
}
$repeated = @($tenantNames | Group-Object | Where-Object Count -GT 1)
if ($repeated.Count -gt 0) { $errors.Add("Used more than once as a name in the tenant: $(@($repeated.Name) -join ', ').") }

foreach ($folder in $folders.Keys) {
    foreach ($fileName in $folders[$folder]) {
        $path = Join-Path $root "$folder/$fileName"
        if (-not (Test-Path -LiteralPath $path)) { continue }
        # CIPP replaces %name% with a value of the tenant's. None of these templates uses one.
        if ((Get-Content -LiteralPath $path -Raw) -match '%[^%\s"]+%') { $errors.Add("$fileName`: holds a %variable%. These templates must be the same in every tenant.") }
    }
}

# ---- 6. The generator still produces exactly these files -----------------------------------------
if ($errors.Count -eq 0) {
    $scratch = Join-Path ([System.IO.Path]::GetTempPath()) "purview-templates-$([guid]::NewGuid().ToString('N'))"
    New-Item -ItemType Directory -Path $scratch | Out-Null
    try {
        & (Join-Path $PSScriptRoot 'New-ShoothillPurviewTemplates.ps1') -RepositoryRoot $scratch 6> $null | Out-Null
        foreach ($folder in $folders.Keys) {
            foreach ($fileName in $folders[$folder]) {
                $made = Join-Path $scratch "$folder/$fileName"
                if (-not (Test-Path -LiteralPath $made)) {
                    $errors.Add("The generator no longer writes $folder/$fileName.")
                }
                elseif ((Get-FileHash -LiteralPath $made).Hash -ne (Get-FileHash -LiteralPath (Join-Path $root "$folder/$fileName")).Hash) {
                    $errors.Add("$folder/$fileName differs from what tools/New-ShoothillPurviewTemplates.ps1 writes. Change the generator and run it, not the file.")
                }
            }
            $extra = @(Get-ChildItem -LiteralPath (Join-Path $scratch $folder) | Where-Object { $_.Name -notin $folders[$folder] })
            if ($extra.Count -gt 0) { $errors.Add("The generator writes file(s) this check does not know: $(@($extra.Name) -join ', ').") }
        }
    }
    finally {
        Remove-Item -LiteralPath $scratch -Recurse -Force
    }
}

# ---- 7. The guide says what the files hold -------------------------------------------------------
$guidePath = Join-Path $root 'DATA-PROTECTION.md'
if (-not (Test-Path -LiteralPath $guidePath)) {
    $errors.Add('DATA-PROTECTION.md is missing.')
}
elseif ($errors.Count -eq 0) {
    $guide = "$(Get-Content -LiteralPath $guidePath -Raw)"
    $guideRows = [System.Collections.Generic.List[string]]::new()
    foreach ($fileName in $labels.Keys) {
        $want = $labels[$fileName]
        $marking = if ($want.Footer) { "Footer: ""$($want.Footer)""" } else { 'None' }
        $guideRows.Add("| $($want.Priority + 1) | ``$($want.DisplayName)`` | ``Shoothill - $($want.DisplayName)`` | ``$(Get-LabelPolicyName $want.DisplayName)`` | $marking |")
    }
    foreach ($type in $sensitiveTypes.Keys) { $guideRows.Add("| ``$type`` |") }
    foreach ($ruleName in $dlpRules.Keys) {
        $want = $dlpRules[$ruleName]
        $count = if ($want.Max) { "$($want.Min) to $($want.Max)" } else { "$($want.Min) or more" }
        $guideRows.Add("| ``$ruleName`` | $count | $($want.Severity) |")
    }
    foreach ($fileName in $retention.Keys) {
        $want = $retention[$fileName]
        $counted = if ($want.CountedFrom -eq 'CreationAgeInDays') { 'the day it was sent or received' } else { 'its last change' }
        $guideRows.Add("| ``$($want.Name)`` | 7 years ($sevenYearsInDays days) from $counted |")
    }
    foreach ($row in $guideRows) {
        if (-not $guide.Contains($row)) { $errors.Add("DATA-PROTECTION.md no longer has the table row: $row") }
    }
    foreach ($sentence in @(
            "The DLP policy arrives in simulation (``TestWithoutNotifications``)"
            'Each label is published by a policy of its own'
            'Leave **Apply Preservation Lock (permanent)** off'
        )) {
        if (-not $guide.Contains($sentence)) { $errors.Add("DATA-PROTECTION.md no longer says: $sentence") }
    }
}

# ---- 8. Through CIPP's own code ------------------------------------------------------------------
$cippChecked = $false
if ($CippRepositoryPath -and $errors.Count -eq 0) {
    $cipp = (Resolve-Path -LiteralPath $CippRepositoryPath).Path
    $backend = Join-Path $cipp 'backend'
    $library = Join-Path $backend 'Shared/CIPPSharp/bin/CIPPSharp.dll'
    $definitionRoot = Join-Path $backend 'Config/BaselineStandards/Templates'
    $entryNames = @(
        'Invoke-AddSensitivityLabelTemplate', 'Invoke-AddDlpCompliancePolicyTemplate', 'Invoke-AddRetentionCompliancePolicyTemplate'
        'Invoke-ListSensitivityLabelTemplates', 'Invoke-ListDlpCompliancePolicyTemplates', 'Invoke-ListRetentionCompliancePolicyTemplates'
        'Get-CIPPBaselineSensitivityLabelTemplateState', 'Get-CIPPBaselineDlpCompliancePolicyTemplateState', 'Get-CIPPBaselineRetentionCompliancePolicyTemplateState'
        'Invoke-CIPPBaselineSensitivityLabelTemplate', 'Invoke-CIPPBaselineDlpCompliancePolicyTemplate', 'Invoke-CIPPBaselineRetentionCompliancePolicyTemplate'
    )
    $allSource = @(Get-ChildItem -LiteralPath (Join-Path $backend 'Modules') -Recurse -Filter '*.ps1' -File)
    # CIPP's own helpers for these three template types, found by name so a file that
    # moves between folders is still found.
    $coreFiles = @($allSource | Where-Object { $_.FullName -match '[\\/]CIPPCore[\\/]' -and $_.Name -match 'Dlp|SensitivityLabel|SensitiveInfo|CompliancePolicy|ComplianceSet|ExoHashtable|RetentionCompliance|ODataFilter' })
    $entryFiles = @(foreach ($name in $entryNames) { $allSource | Where-Object Name -EQ "$name.ps1" | Select-Object -First 1 })
    # The code CIPP's weekly sync hands each repository file to.
    $importerFile = $allSource | Where-Object Name -EQ 'Import-CommunityTemplate.ps1' | Select-Object -First 1
    $definitions = [ordered]@{}
    foreach ($type in $folders.Keys) { $definitions[$type] = Join-Path $definitionRoot "$type.json" }
    $absent = @(@($library) + @($definitions.Values) | Where-Object { -not (Test-Path -LiteralPath $_) })
    if ($absent.Count -gt 0 -or $entryFiles.Count -ne $entryNames.Count -or $coreFiles.Count -lt 15 -or -not $importerFile) {
        $errors.Add("CIPP source not found or incomplete at $cipp. Missing: $($absent -join '; '). Entry points found: $($entryFiles.Count) of $($entryNames.Count). Helpers found: $($coreFiles.Count). Importer found: $([bool]$importerFile).")
    }
    else {
        try {
            # Types CIPP's module loads for itself are supplied here.
            if (-not ('CIPP.CippJson' -as [type])) { Add-Type -Path $library }
            if (-not ('HttpResponseContext' -as [type])) {
                Add-Type -TypeDefinition 'public class HttpResponseContext { public object StatusCode { get; set; } public object Body { get; set; } }'
            }
            $accelerators = [psobject].Assembly.GetType('System.Management.Automation.TypeAccelerators')
            if (-not $accelerators::Get.ContainsKey('HttpStatusCode')) { $accelerators::Add('HttpStatusCode', [System.Net.HttpStatusCode]) }

            # -- Stand-ins for CIPP's storage and logging ------------------------------------------
            $script:tableRows = [System.Collections.Generic.List[object]]::new()
            $script:savedRows = [System.Collections.Generic.List[object]]::new()
            $script:logged = [System.Collections.Generic.List[string]]::new()
            function Get-CippTable { param($tablename) @{ TableName = $tablename } }
            function ConvertTo-CIPPODataFilterValue { param($Value) "$Value" }
            function Get-CIPPAzDataTableEntity {
                param($TableName, $Filter, $Force)
                $partition = if ($Filter -match "PartitionKey eq '([^']+)'") { $Matches[1] }
                $rowKey = if ($Filter -match "RowKey eq '([^']+)'") { $Matches[1] }
                $script:tableRows | Where-Object { $_.PartitionKey -eq $partition -and (-not $rowKey -or $_.RowKey -eq $rowKey) }
            }
            function Add-CIPPAzDataTableEntity { param($TableName, $Entity, [switch]$Force) $script:savedRows.Add($Entity) }
            function Write-LogMessage { param($headers, $API, $tenant, $message, $sev, $LogData) if ($sev -in 'Warning', 'Error') { $script:logged.Add("$sev`: $message") } }
            function Get-CippException { param($Exception) @{ NormalizedError = "$($Exception.Exception.Message)" } }
            function Get-CippErrorStatusCode { 500 }
            function Test-CippTemplateWriteAccess { $true }
            # None of the templates holds a variable (checked above), so nothing is replaced.
            function Get-CIPPTextReplacement { param($TenantFilter, $Text, [switch]$EscapeForJson) $Text }
            function Get-CIPPBaselineCacheRows {
                param($TenantFilter, $Type)
                switch ($Type) {
                    'ExoLabels' { @($script:tenant.Labels | ForEach-Object { [pscustomobject]@{ Name = $_.Name; DisplayName = $_.DisplayName } }) }
                    'ComplianceRetentionPolicies' { @($script:tenant.RetentionPolicies | ForEach-Object { [pscustomobject]@{ Name = $_.Name; Type = 'Retention' } }) }
                }
            }
            function Test-CIPPBaselineCacheCollected { $true }

            # -- The stand-in tenant ---------------------------------------------------------------
            # It keeps what it is sent and gives it back the way CIPP's own tests say Microsoft
            # does: a label list in menu order, a sensitive information type as a list of
            # key and value pairs with Microsoft's defaults filled in, retention lists in pages.
            function New-StandInTenant {
                @{
                    Labels            = [System.Collections.Generic.List[object]]::new()
                    LabelPolicies     = [System.Collections.Generic.List[object]]::new()
                    DlpPolicies       = [System.Collections.Generic.List[object]]::new()
                    DlpRules          = [System.Collections.Generic.List[object]]::new()
                    RetentionPolicies = [System.Collections.Generic.List[object]]::new()
                    RetentionRules    = [System.Collections.Generic.List[object]]::new()
                    Sent              = [System.Collections.Generic.List[object]]::new()
                }
            }
            function ConvertTo-StandInSensitiveType {
                param($Entries)
                , @(foreach ($entry in @($Entries)) {
                        $given = @{}
                        if ($entry -is [System.Collections.IDictionary]) { foreach ($key in $entry.Keys) { $given["$key".ToLowerInvariant()] = "$($entry[$key])" } }
                        else { foreach ($property in $entry.PSObject.Properties) { $given[$property.Name.ToLowerInvariant()] = "$($property.Value)" } }
                        if (-not $sensitiveTypes.Contains($given['name'])) { throw "The stand-in tenant has no sensitive information type called '$($given['name'])'." }
                        , @(
                            [pscustomobject]@{ _key = 'id'; _value = $sensitiveTypes[$given['name']] }
                            [pscustomobject]@{ _key = 'name'; _value = $given['name'] }
                            [pscustomobject]@{ _key = 'mincount'; _value = $given['mincount'] ?? '1' }
                            [pscustomobject]@{ _key = 'maxcount'; _value = $given['maxcount'] ?? '-1' }
                            [pscustomobject]@{ _key = 'confidencelevel'; _value = 'High' }
                            [pscustomobject]@{ _key = 'minconfidence'; _value = '85' }
                            [pscustomobject]@{ _key = 'maxconfidence'; _value = '100' }
                            [pscustomobject]@{ _key = 'classifiertype'; _value = 'Content' }
                        )
                    })
            }
            # Whether Microsoft takes "add this location" for a location a label policy or a
            # retention policy already has is not known. CIPP's own code says Microsoft refuses
            # it for a DLP policy. So the stand-in refuses it unless a check says otherwise, and
            # everything the guide tells people to do has to work with the refusal.
            $script:refuseRepeatedLocation = $true
            function Set-StandInSetting {
                # Keeps what a Set- command sends. "Add...Location" adds to the location it names.
                param($Target, [System.Collections.IDictionary]$Sent)
                foreach ($key in @($Sent.Keys)) {
                    if ($script:refuseRepeatedLocation -and $key -match '^Add(.+Location)$') {
                        $held = @($Target[$Matches[1]])
                        $repeated = @(@($Sent[$key]) | Where-Object { $_ -and $_ -in $held })
                        if ($repeated.Count -gt 0) { throw "The location '$($repeated -join ', ')' is already in the policy." }
                    }
                }
                foreach ($key in @($Sent.Keys)) {
                    if ($key -eq 'Identity') { continue }
                    if ($key -match '^Add(.+Location)$') {
                        $Target[$Matches[1]] = @(@($Target[$Matches[1]]) + @($Sent[$key]) | Where-Object { $_ } | Select-Object -Unique)
                    }
                    else { $Target[$key] = $Sent[$key] }
                }
            }
            function Find-StandIn {
                param($List, [string]$Name, [string]$Kind)
                $found = @($List | Where-Object { $_.Name -eq $Name })
                if ($found.Count -ne 1) { throw "The stand-in tenant has $($found.Count) $Kind called '$Name'." }
                $found[0]
            }
            function New-ExoRequest {
                param($tenantid, $cmdlet, $cmdParams, [switch]$Compliance, [switch]$AsApp, [switch]$StreamPages, [switch]$SkipTextReplacement, $useSystemMailbox)
                $tenant = $script:tenant
                $sent = @{}
                if ($cmdParams) { foreach ($key in @($cmdParams.Keys)) { $sent["$key"] = $cmdParams[$key] } }
                if ($cmdlet -notlike 'Get-*') { $tenant.Sent.Add([pscustomobject]@{ Cmdlet = $cmdlet; Params = $sent; AsApp = [bool]$AsApp }) }
                switch ($cmdlet) {
                    'Get-Label' {
                        return @($tenant.Labels | ForEach-Object { [pscustomobject]@{ Name = $_.Name; DisplayName = $_.DisplayName; Guid = $_.Guid; ImmutableId = $_.Guid; DistinguishedName = "CN=$($_.Name)"; ParentId = $null } })
                    }
                    'New-Label' {
                        if (@($tenant.Labels | Where-Object { $_.Name -eq $sent.Name }).Count -gt 0) { throw "A label called '$($sent.Name)' already exists." }
                        foreach ($required in 'Name', 'DisplayName', 'Tooltip') { if ([string]::IsNullOrWhiteSpace("$($sent[$required])")) { throw "New-Label needs $required." } }
                        if ($sent.ContainsKey('Priority')) { throw 'New-Label has no Priority parameter.' }
                        $tenant.Labels.Add(@{ Name = $sent.Name; DisplayName = $sent.DisplayName; Guid = [guid]::NewGuid().ToString(); Settings = $sent })
                        return
                    }
                    'Set-Label' {
                        $label = Find-StandIn -List $tenant.Labels -Name $sent.Identity -Kind 'labels'
                        if ($sent.ContainsKey('Priority')) {
                            # Microsoft takes a position between 0 and the last label's.
                            if ($sent.Priority -lt 0 -or $sent.Priority -ge $tenant.Labels.Count) { throw "Priority $($sent.Priority) is out of range." }
                            $null = $tenant.Labels.Remove($label)
                            $tenant.Labels.Insert($sent.Priority, $label)
                        }
                        foreach ($key in @($sent.Keys)) { if ($key -notin 'Identity', 'Priority') { $label.Settings[$key] = $sent[$key] } }
                        if ($sent.ContainsKey('DisplayName')) { $label.DisplayName = $sent.DisplayName }
                        return
                    }
                    'Get-LabelPolicy' {
                        return @($tenant.LabelPolicies | ForEach-Object { [pscustomobject]@{ Name = $_.Name; Labels = @($_.Labels) } })
                    }
                    'New-LabelPolicy' {
                        if (@($tenant.LabelPolicies | Where-Object { $_.Name -eq $sent.Name }).Count -gt 0) { throw "A label policy called '$($sent.Name)' already exists." }
                        foreach ($labelName in @($sent.Labels)) { $null = Find-StandIn -List $tenant.Labels -Name $labelName -Kind 'labels' }
                        $policyLabels = [System.Collections.Generic.List[string]]::new()
                        foreach ($labelName in @($sent.Labels)) { $policyLabels.Add("$labelName") }
                        $tenant.LabelPolicies.Add(@{ Name = $sent.Name; Labels = $policyLabels; Settings = $sent })
                        return
                    }
                    'Set-LabelPolicy' {
                        $policy = Find-StandIn -List $tenant.LabelPolicies -Name $sent.Identity -Kind 'label policies'
                        # A refused location refuses the whole command, labels included.
                        $rest = @{}
                        foreach ($key in @($sent.Keys)) { if ($key -notin 'Identity', 'AddLabels') { $rest[$key] = $sent[$key] } }
                        Set-StandInSetting -Target $policy.Settings -Sent $rest
                        foreach ($labelName in @($sent.AddLabels)) {
                            if (-not $labelName) { continue }
                            $null = Find-StandIn -List $tenant.Labels -Name $labelName -Kind 'labels'
                            if (-not $policy.Labels.Contains("$labelName")) { $policy.Labels.Add("$labelName") }
                        }
                        return
                    }
                    'Get-DlpCompliancePolicy' {
                        return @($tenant.DlpPolicies | ForEach-Object { [pscustomobject]$_ })
                    }
                    'New-DlpCompliancePolicy' {
                        if (@($tenant.DlpPolicies | Where-Object { $_.Name -eq $sent.Name }).Count -gt 0) { throw "A DLP policy called '$($sent.Name)' already exists." }
                        $policy = [ordered]@{ Name = $sent.Name; Guid = [guid]::NewGuid().ToString(); IsDefault = $false; ExtendedProperties = '{"DlpBindings":{"Inclusions":[],"Exclusions":[]}}' }
                        foreach ($key in @($sent.Keys)) { if ($key -ne 'Name') { $policy[$key] = if ($key -like '*Location*') { @($sent[$key]) } else { $sent[$key] } } }
                        $tenant.DlpPolicies.Add($policy)
                        return
                    }
                    'Set-DlpCompliancePolicy' {
                        $policy = Find-StandIn -List $tenant.DlpPolicies -Name $sent.Identity -Kind 'DLP policies'
                        Set-StandInSetting -Target $policy -Sent $sent
                        return
                    }
                    'Get-DlpComplianceRule' {
                        return @($tenant.DlpRules | Where-Object { -not $sent.Policy -or $_.ParentPolicyName -eq $sent.Policy } | ForEach-Object { [pscustomobject]$_ })
                    }
                    'New-DlpComplianceRule' {
                        if (@($tenant.DlpRules | Where-Object { $_.Name -eq $sent.Name }).Count -gt 0) { throw "A DLP rule called '$($sent.Name)' already exists." }
                        $null = Find-StandIn -List $tenant.DlpPolicies -Name $sent.Policy -Kind 'DLP policies'
                        # Microsoft's defaults for a rule, as CIPP's own tests list them.
                        $rule = [ordered]@{
                            Name = $sent.Name; ParentPolicyName = $sent.Policy; IsAdvancedRule = $false; AdvancedRule = '{"Version":"1.0"}'
                            BlockAccess = $false; BlockAccessScope = 'All'; Disabled = $false; ReportSeverityLevel = 'Low'
                            EnforcePortalAccess = $true; NotifyEmailExchangeIncludeAttachment = $true; StopPolicyProcessing = $false
                            RemoveRMSTemplate = $false; Quarantine = $false; ContentIsShared = $false; DocumentIsUnsupported = $false; HasSenderOverride = $false
                        }
                        foreach ($key in @($sent.Keys)) {
                            if ($key -in 'Name', 'Policy') { continue }
                            $rule[$key] = if ($key -eq 'ContentContainsSensitiveInformation') { ConvertTo-StandInSensitiveType -Entries $sent[$key] } else { $sent[$key] }
                        }
                        $tenant.DlpRules.Add($rule)
                        return
                    }
                    'Set-DlpComplianceRule' {
                        $rule = Find-StandIn -List $tenant.DlpRules -Name $sent.Identity -Kind 'DLP rules'
                        foreach ($key in @($sent.Keys)) {
                            if ($key -in 'Identity', 'Policy') { continue }
                            $rule[$key] = if ($key -eq 'ContentContainsSensitiveInformation') { ConvertTo-StandInSensitiveType -Entries $sent[$key] } else { $sent[$key] }
                        }
                        return
                    }
                    'Get-RetentionCompliancePolicy' {
                        $list = [object[]]@($tenant.RetentionPolicies | ForEach-Object { [pscustomobject]$_ })
                        if ($StreamPages) { return [pscustomobject]@{ Value = $list } }
                        return $list
                    }
                    'New-RetentionCompliancePolicy' {
                        if (@($tenant.RetentionPolicies | Where-Object { $_.Name -eq $sent.Name }).Count -gt 0) { throw "A retention policy called '$($sent.Name)' already exists." }
                        $policy = [ordered]@{ Name = $sent.Name; Guid = [guid]::NewGuid().ToString(); RestrictiveRetention = $false }
                        foreach ($key in @($sent.Keys)) { if ($key -ne 'Name') { $policy[$key] = if ($key -like '*Location*') { @($sent[$key]) } else { $sent[$key] } } }
                        $tenant.RetentionPolicies.Add($policy)
                        return
                    }
                    'Set-RetentionCompliancePolicy' {
                        $policy = Find-StandIn -List $tenant.RetentionPolicies -Name $sent.Identity -Kind 'retention policies'
                        Set-StandInSetting -Target $policy -Sent $sent
                        return
                    }
                    'Get-RetentionComplianceRule' {
                        $list = [object[]]@($tenant.RetentionRules | ForEach-Object { [pscustomobject]$_ })
                        if ($StreamPages) { return [pscustomobject]@{ Value = $list } }
                        return $list
                    }
                    'New-RetentionComplianceRule' {
                        if (@($tenant.RetentionRules | Where-Object { $_.Name -eq $sent.Name }).Count -gt 0) { throw "A retention rule called '$($sent.Name)' already exists." }
                        $policy = Find-StandIn -List $tenant.RetentionPolicies -Name $sent.Policy -Kind 'retention policies'
                        $rule = [ordered]@{ Name = $sent.Name; Policy = $policy.Guid }
                        foreach ($key in @($sent.Keys)) { if ($key -notin 'Name', 'Policy') { $rule[$key] = $sent[$key] } }
                        $tenant.RetentionRules.Add($rule)
                        return
                    }
                    'Set-RetentionComplianceRule' {
                        $rule = Find-StandIn -List $tenant.RetentionRules -Name $sent.Identity -Kind 'retention rules'
                        foreach ($key in @($sent.Keys)) { if ($key -ne 'Identity') { $rule[$key] = $sent[$key] } }
                        return
                    }
                    default { throw "The stand-in tenant does not know $cmdlet." }
                }
            }

            foreach ($file in $coreFiles) { . $file.FullName }
            foreach ($file in $entryFiles) { . $file.FullName }
            . $importerFile.FullName
            $allRowKeys = @{ "DlpCompliancePolicyTemplate/$dlpFile" = $dlpRowKey }
            foreach ($fileName in $labels.Keys) { $allRowKeys["SensitivityLabelTemplate/$fileName"] = $labels[$fileName].RowKey }
            foreach ($fileName in $retention.Keys) { $allRowKeys["RetentionCompliancePolicyTemplate/$fileName"] = $retention[$fileName].RowKey }

            # -- Small helpers for the checks below ------------------------------------------------
            function Get-BaselineItem {
                param([string]$Variable, [string]$Label, [string]$Guid)
                # As a baseline stores a picked template: its name and its ID.
                [pscustomobject]@{ Variables = [pscustomobject]@{ $Variable = [pscustomobject]@{ label = $Label; value = $Guid } } }
            }
            function Get-SentSummary {
                param($Sent)
                @($Sent | ForEach-Object { $_.Cmdlet }) -join ', '
            }
            function Compare-Sent {
                # True when what CIPP sent is exactly the template's settings: nothing dropped, nothing added.
                param([string]$Where, [System.Collections.IDictionary]$Sent, $Template, [string[]]$Skip = @(), [hashtable]$Extra = @{})
                $want = [ordered]@{}
                foreach ($property in $Template.PSObject.Properties) { if ($property.Name -notin $Skip) { $want[$property.Name] = $property.Value } }
                foreach ($key in $Extra.Keys) { $want[$key] = $Extra[$key] }
                $wantKeys = @($want.Keys | ForEach-Object { "$_".ToLowerInvariant() } | Sort-Object)
                $sentKeys = @($Sent.Keys | ForEach-Object { "$_".ToLowerInvariant() } | Sort-Object)
                if (($wantKeys -join ',') -cne ($sentKeys -join ',')) {
                    $errors.Add("$Where`: CIPP would send $($sentKeys -join ', ') but the template holds $($wantKeys -join ', ').")
                    return
                }
                foreach ($key in $want.Keys) {
                    $left = ConvertTo-Json -InputObject $want[$key] -Depth 10 -Compress
                    $right = ConvertTo-Json -InputObject $Sent[$key] -Depth 10 -Compress
                    if ($left -cne $right) { $errors.Add("$Where`: CIPP would send $key as $right but the template holds $left.") }
                }
            }
            function Import-RepositoryFile {
                # The weekly import, by CIPP's own importer. The file is read the way the sync
                # reads it, and the row the importer writes goes into the stand-in table.
                param([string]$Folder, [string]$FileName, [string]$Sha)
                $template = Get-Content -LiteralPath (Join-Path $root "$Folder/$FileName") -Raw | ConvertFrom-Json
                $script:savedRows.Clear()
                $result = Import-CommunityTemplate -Template $template -SHA $Sha -Source 'example/repository' -Path "$Folder/$FileName" 3>$null 6>$null
                foreach ($row in $script:savedRows) {
                    $old = $script:tableRows | Where-Object { $_.PartitionKey -eq $row.PartitionKey -and $_.RowKey -eq $row.RowKey }
                    if ($old) { $null = $script:tableRows.Remove($old) }
                    $script:tableRows.Add($row)
                }
                [pscustomobject]@{ Result = "$result"; Written = $script:savedRows.Count }
            }
            foreach ($folder in $folders.Keys) {
                foreach ($fileName in $folders[$folder]) {
                    $where = "$folder/$fileName"
                    $first = Import-RepositoryFile -Folder $folder -FileName $fileName -Sha 'first'
                    if ($first.Written -ne 1 -or $first.Result -notlike "Created template '*") { $errors.Add("CIPP's importer did not take $where`: $($first.Result)") ; continue }
                    $row = $script:tableRows[$script:tableRows.Count - 1]
                    if ($row.PartitionKey -cne $folder -or $row.RowKey -cne $allRowKeys[$where] -or $row.JSON -isnot [string]) { $errors.Add("CIPP's importer filed $where under '$($row.PartitionKey)' / '$($row.RowKey)', not under its own type and RowKey.") }
                    # The same file again changes nothing. A changed file replaces the row.
                    $again = Import-RepositoryFile -Folder $folder -FileName $fileName -Sha 'first'
                    if ($again.Written -ne 0) { $errors.Add("CIPP's importer wrote $where again although the file had not changed.") }
                    $changed = Import-RepositoryFile -Folder $folder -FileName $fileName -Sha 'second'
                    if ($changed.Written -ne 1 -or $changed.Result -notlike "Updated template '*") { $errors.Add("CIPP's importer did not replace $where when the file changed: $($changed.Result)") }
                }
            }
            if ($script:tableRows.Count -ne 7) { $errors.Add("CIPP's importer left $($script:tableRows.Count) rows in the templates table, not 7.") }
            $script:savedRows.Clear()

            # -- a. CIPP's own Baselines controls are the ones the guide names ---------------------
            $controls = [ordered]@{
                SensitivityLabelTemplate          = @{ Label = 'Sensitivity Label Template'; Variable = 'sensitivityLabelTemplate'; Picker = 'Select Sensitivity Label Template' }
                DlpCompliancePolicyTemplate       = @{ Label = 'DLP Compliance Policy Template'; Variable = 'dlpCompliancePolicyTemplate'; Picker = 'Select DLP Compliance Policy Template' }
                RetentionCompliancePolicyTemplate = @{ Label = 'Retention Compliance Policy Template'; Variable = 'retentionCompliancePolicyTemplate'; Picker = 'Select Retention Compliance Policy Template' }
            }
            foreach ($type in $controls.Keys) {
                $definition = Get-Content -LiteralPath $definitions[$type] -Raw | ConvertFrom-Json -Depth 30
                $want = $controls[$type]
                if ($definition.label -cne $want.Label -or $definition.variables.($want.Variable).label -cne $want.Picker -or $definition.identity.partition -cne $type) {
                    $errors.Add("CIPP's $type control is no longer called '$($want.Label)' with the picker '$($want.Picker)'. Update DATA-PROTECTION.md and this check.")
                }
                if ($definition.disabledFeatures.report -ne $false) { $errors.Add("CIPP's $type control can no longer be set to Report.") }
                foreach ($text in $want.Label, $want.Picker) { if (-not $guide.Contains("**$text**")) { $errors.Add("DATA-PROTECTION.md does not name CIPP's control '$text'.") } }
            }

            # -- b. Saved through CIPP's own pages, each template comes out as the file holds it ---
            function Test-SaveRoundTrip {
                param([string]$Function, [string]$Folder, [string]$FileName)
                $file = (Get-Content -LiteralPath (Join-Path $root "$Folder/$FileName") -Raw | ConvertFrom-Json -Depth 30).JSON
                # What a technician would paste into CIPP: the file's settings under Microsoft's own names.
                $pasted = [ordered]@{}
                foreach ($property in $file.PSObject.Properties) {
                    if ($property.Name -ceq 'name') { $pasted['Name'] = $property.Value }
                    elseif ($property.Name -cne 'comments') { $pasted[$property.Name] = $property.Value }
                }
                $script:savedRows.Clear()
                $request = [pscustomobject]@{ Params = @{ CIPPEndpoint = $Function }; Headers = @{}; Query = @{}; Body = [pscustomobject]@{ PowerShellCommand = ($pasted | ConvertTo-Json -Depth 30) } }
                $response = & $Function -Request $request -TriggerMetadata $null
                if ("$($response.StatusCode)" -ne 'OK' -or $script:savedRows.Count -ne 1) {
                    $errors.Add("$FileName`: CIPP's own $Function refused it: $($response.Body.Results)")
                    return
                }
                $saved = $script:savedRows[0]
                if ((@($saved.Keys | Sort-Object) -join ',') -cne 'JSON,PartitionKey,RowKey' -or $saved.PartitionKey -cne $Folder) {
                    $errors.Add("$FileName`: CIPP now saves this template type with other columns ($(@($saved.Keys | Sort-Object) -join ', ')). The file's columns need to match.")
                }
                $savedJson = $saved.JSON | ConvertFrom-Json -Depth 30
                $savedNames = @($savedJson.PSObject.Properties.Name | Sort-Object)
                $fileNames = @($file.PSObject.Properties.Name | Sort-Object)
                if (($savedNames -join ',') -cne ($fileNames -join ',')) {
                    $errors.Add("$FileName`: saved through CIPP it holds $($savedNames -join ', '), but the file holds $($fileNames -join ', ').")
                    return
                }
                foreach ($name in $fileNames) {
                    $left = ConvertTo-Json -InputObject $file.$name -Depth 20 -Compress
                    $right = ConvertTo-Json -InputObject $savedJson.$name -Depth 20 -Compress
                    # A rule's settings come back in CIPP's own order, so they are compared setting by setting.
                    if ($name -eq 'RuleParams') {
                        $left = ConvertTo-Json -Depth 20 -Compress -InputObject @(@($file.$name) | ForEach-Object { $rule = $_; $sorted = [ordered]@{}; foreach ($key in @($rule.PSObject.Properties.Name | Sort-Object)) { $sorted[$key] = $rule.$key }; $sorted })
                        $right = ConvertTo-Json -Depth 20 -Compress -InputObject @(@($savedJson.$name) | ForEach-Object { $rule = $_; $sorted = [ordered]@{}; foreach ($key in @($rule.PSObject.Properties.Name | Sort-Object)) { $sorted[$key] = $rule.$key }; $sorted })
                    }
                    if ($left -cne $right) { $errors.Add("$FileName`: saved through CIPP, $name comes out as $right, but the file holds $left.") }
                }
            }
            foreach ($fileName in $labels.Keys) { Test-SaveRoundTrip -Function 'Invoke-AddSensitivityLabelTemplate' -Folder 'SensitivityLabelTemplate' -FileName $fileName }
            Test-SaveRoundTrip -Function 'Invoke-AddDlpCompliancePolicyTemplate' -Folder 'DlpCompliancePolicyTemplate' -FileName $dlpFile
            foreach ($fileName in $retention.Keys) { Test-SaveRoundTrip -Function 'Invoke-AddRetentionCompliancePolicyTemplate' -Folder 'RetentionCompliancePolicyTemplate' -FileName $fileName }

            # -- c. CIPP lists every imported template, under the name the guide gives -------------
            $request = [pscustomobject]@{ Params = @{ CIPPEndpoint = 'List' }; Headers = @{}; Query = @{}; Body = @{} }
            $listedLabels = @((Invoke-ListSensitivityLabelTemplates -Request $request -TriggerMetadata $null).Body)
            if ((@($listedLabels.DisplayName) -join '|') -cne (@($labels.Values | Sort-Object { $_.Priority } | ForEach-Object { $_.DisplayName }) -join '|') -or (@($listedLabels.GUID | Sort-Object) -join '|') -cne (@($labels.Values.RowKey | Sort-Object) -join '|')) {
                $errors.Add("CIPP's label template list does not show the four labels in order, least sensitive first. It shows: $(@($listedLabels.DisplayName) -join ', ').")
            }
            $listedDlp = @((Invoke-ListDlpCompliancePolicyTemplates -Request $request -TriggerMetadata $null).Body)
            if ($listedDlp.Count -ne 1 -or $listedDlp[0].name -cne $dlpName -or $listedDlp[0].GUID -cne $dlpRowKey) { $errors.Add("CIPP's DLP template list does not show '$dlpName'.") }
            # Imported from a repository, a DLP template adds and changes what it holds and never clears anything else.
            if ($listedDlp.Count -eq 1 -and $listedDlp[0].PSObject.Properties['CompleteSnapshot']) { $errors.Add('CIPP treats the imported DLP template as a complete copy of a policy, which would let it clear settings in a tenant.') }
            $listedRetention = @((Invoke-ListRetentionCompliancePolicyTemplates -Request $request -TriggerMetadata $null).Body)
            if ((@($listedRetention.name | Sort-Object) -join '|') -cne (@($retention.Values.Name | Sort-Object) -join '|')) { $errors.Add("CIPP's retention template list does not show the two policies. It shows: $(@($listedRetention.name) -join ', ').") }

            # -- d. Sensitivity labels, through CIPP's Baselines code ------------------------------
            $labelOrder = @($labels.Values | Sort-Object { $_.Priority } | ForEach-Object { "Shoothill - $($_.DisplayName)" })
            function Invoke-LabelRun {
                # One Baselines run with every label set to Remediate, in the order given. Gives
                # back what CIPP reported as failed.
                param([string[]]$FileNames)
                $failed = [System.Collections.Generic.List[string]]::new()
                foreach ($fileName in $FileNames) {
                    $want = $labels[$fileName]
                    $state = Get-CIPPBaselineSensitivityLabelTemplateState -Item (Get-BaselineItem -Variable 'sensitivityLabelTemplate' -Label $want.DisplayName -Guid $want.RowKey) -TenantFilter 'example.com'
                    try { Invoke-CIPPBaselineSensitivityLabelTemplate -Remediate @{} -TenantFilter 'example.com' -Current $state.Current }
                    catch { $failed.Add("$($_.Exception.Message)") }
                }
                , $failed
            }
            function Test-LabelsPublished {
                # Four labels, and four policies that each hold their own label and nothing else.
                $wanted = @($labels.Values | ForEach-Object { "$(Get-LabelPolicyName $_.DisplayName)=Shoothill - $($_.DisplayName)" } | Sort-Object)
                $found = @($script:tenant.LabelPolicies | Where-Object { $_.Name -like 'Shoothill - *' } | ForEach-Object { "$($_.Name)=$(@($_.Labels) -join '+')" } | Sort-Object)
                @($script:tenant.Labels | Where-Object { $_.Name -like 'Shoothill - *' }).Count -eq 4 -and ($wanted -join '|') -ceq ($found -join '|')
            }
            # Every order the four labels could be created in, with Microsoft refusing a location
            # a policy already has. The first run must publish all four whatever the order: a
            # baseline does not say which control it runs first.
            $orders = [System.Collections.Generic.List[object]]::new()
            $fileNames = @($labels.Keys)
            foreach ($a in 0..3) { foreach ($b in 0..3) { foreach ($c in 0..3) { foreach ($d in 0..3) { if (@($a, $b, $c, $d | Select-Object -Unique).Count -eq 4) { $orders.Add(@($fileNames[$a], $fileNames[$b], $fileNames[$c], $fileNames[$d])) } } } } }
            $unsettled = 0
            $unpublished = 0
            foreach ($order in $orders) {
                $script:tenant = New-StandInTenant
                $failed = Invoke-LabelRun -FileNames $order
                $changedPolicy = @($script:tenant.Sent | Where-Object Cmdlet -EQ 'Set-LabelPolicy')
                if ($failed.Count -gt 0 -or $changedPolicy.Count -gt 0 -or -not (Test-LabelsPublished)) { $unpublished++ }
                $null = Invoke-LabelRun -FileNames $order
                if ((@($script:tenant.Labels.Name) -join '|') -cne ($labelOrder -join '|') -or -not (Test-LabelsPublished)) { $unsettled++ }
            }
            if ($unpublished -gt 0) { $errors.Add("In $unpublished of $($orders.Count) creation orders the first run does not publish all four labels, reports a failure, or changes a policy that already exists.") }
            # The guide says the menu order is right after the second run at the latest.
            if ($unsettled -gt 0) { $errors.Add("In $unsettled of $($orders.Count) creation orders the labels are not in order, least sensitive first, after two runs. Update DATA-PROTECTION.md.") }

            # A tenant with no labels, in the order CIPP's own list gives.
            $script:tenant = New-StandInTenant
            $script:logged.Clear()
            $firstState = Get-CIPPBaselineSensitivityLabelTemplateState -Item (Get-BaselineItem -Variable 'sensitivityLabelTemplate' -Label 'Public' -Guid $labels['Shoothill-Label-Public.json'].RowKey) -TenantFilter 'example.com'
            if ((@($firstState.Current.missingLabels) -join '|') -cne 'Shoothill - Public' -or @($firstState.Expected.missingLabels).Count -ne 0) { $errors.Add('CIPP does not report a tenant without the Public label as missing it.') }
            $failed = Invoke-LabelRun -FileNames $fileNames
            if ($failed.Count -gt 0) { $errors.Add("On a tenant with no labels CIPP reports: $($failed -join ' ')") }
            $created = @($script:tenant.Sent | Where-Object Cmdlet -EQ 'New-Label')
            if ($created.Count -ne 4) { $errors.Add("On a tenant with no labels CIPP would create $($created.Count) labels, not 4. Sent: $(Get-SentSummary $script:tenant.Sent)") }
            $policyMade = @($script:tenant.Sent | Where-Object Cmdlet -EQ 'New-LabelPolicy')
            if ($policyMade.Count -ne 4 -or -not (Test-LabelsPublished)) { $errors.Add("CIPP would create $($policyMade.Count) publishing policies for the four labels, not one for each holding that label alone.") }
            foreach ($fileName in $fileNames) {
                $template = $labelTemplates[$fileName]
                $call = @($created | Where-Object { $_.Params.Name -ceq $template.Name })
                if ($call.Count -ne 1) { $errors.Add("$fileName`: CIPP would not create '$($template.Name)' exactly once."); continue }
                # Priority goes in a command of its own and PolicyParams makes the publishing policy.
                Compare-Sent -Where "$fileName, New-Label" -Sent $call[0].Params -Template $template -Skip 'Priority', 'PolicyParams'
                $policyCall = @($policyMade | Where-Object { $_.Params.Name -ceq $template.PolicyParams.Name })
                if ($policyCall.Count -ne 1) { $errors.Add("$fileName`: CIPP would not create the policy '$($template.PolicyParams.Name)' exactly once."); continue }
                Compare-Sent -Where "$fileName, New-LabelPolicy" -Sent $policyCall[0].Params -Template $template.PolicyParams -Extra @{ Labels = @($template.Name) }
            }
            foreach ($call in $script:tenant.Sent) {
                foreach ($key in $call.Params.Keys) {
                    if ($key -match '^(Encryption|ApplyWaterMarking|ApplyContentMarkingHeader|SiteAndGroupProtection|Conditions|ParentId|AdvancedSettings|Settings)') { $errors.Add("CIPP would send $key with $($call.Cmdlet). The labels must carry no encryption, watermark, header, site setting or policy setting.") }
                }
            }

            # A later run. CIPP writes each label again, then sends each policy its location again.
            # The guide says so, and says nobody has seen whether Microsoft accepts that.
            $secondState = Get-CIPPBaselineSensitivityLabelTemplateState -Item (Get-BaselineItem -Variable 'sensitivityLabelTemplate' -Label 'Public' -Guid $labels['Shoothill-Label-Public.json'].RowKey) -TenantFilter 'example.com'
            if (@($secondState.Current.missingLabels).Count -ne 0) { $errors.Add('CIPP still reports the Public label as missing after creating it.') }
            foreach ($refuses in $true, $false) {
                $script:refuseRepeatedLocation = $refuses
                $case = if ($refuses) { 'With Microsoft refusing a repeated location' } else { 'With Microsoft accepting a repeated location' }
                $script:tenant.Labels[2].Settings['Tooltip'] = 'Changed by hand'
                $script:tenant.Sent.Clear()
                $failed = Invoke-LabelRun -FileNames $fileNames
                $again = @($script:tenant.Sent | Where-Object { $_.Cmdlet -like 'New-*' })
                if ($again.Count -gt 0 -or -not (Test-LabelsPublished)) { $errors.Add("$case, a later run would create something again or change which labels are published: $(Get-SentSummary $again)") }
                if ((@($script:tenant.Labels.Name) -join '|') -cne ($labelOrder -join '|')) { $errors.Add("$case, after a later run the labels are in the order $(@($script:tenant.Labels.Name) -join ', ').") }
                # A change made in Purview is written back, whichever way Microsoft answers.
                if ($script:tenant.Labels[2].Settings['Tooltip'] -cne $labelTemplates['Shoothill-Label-Confidential.json'].Tooltip) { $errors.Add("$case, CIPP does not write the Confidential label's tooltip back after it is changed by hand. Update DATA-PROTECTION.md.") }
                $repeated = @($script:tenant.Sent | Where-Object { $_.Cmdlet -eq 'Set-LabelPolicy' -and $_.Params.ContainsKey('AddExchangeLocation') })
                if ($repeated.Count -ne 4) { $errors.Add("$case, a later run sends the location again to $($repeated.Count) of the 4 policies. DATA-PROTECTION.md says CIPP sends it to each. If CIPP has stopped, update the guide.") }
                if ($refuses -and (@($failed | Where-Object { $_ -like 'Could not deploy sensitivity label*' }).Count -ne 4)) { $errors.Add("$case, a later run reports $($failed.Count) failure(s), not the four DATA-PROTECTION.md warns about: $($failed -join ' ')") }
                if (-not $refuses -and $failed.Count -gt 0) { $errors.Add("$case, a later run reports: $($failed -join ' ')") }
            }
            $script:refuseRepeatedLocation = $true

            # A tenant that already has labels of its own with the same display names, published by its own policy.
            $script:tenant = New-StandInTenant
            foreach ($displayName in 'Public', 'General', 'Confidential', 'Highly Confidential') {
                $script:tenant.Labels.Add(@{ Name = $displayName; DisplayName = $displayName; Guid = [guid]::NewGuid().ToString(); Settings = @{ Tooltip = "The customer's own"; EncryptionEnabled = ($displayName -like '*Confidential') } })
            }
            $ownLabels = [System.Collections.Generic.List[string]]::new()
            foreach ($displayName in 'Public', 'General', 'Confidential', 'Highly Confidential') { $ownLabels.Add($displayName) }
            $script:tenant.LabelPolicies.Add(@{ Name = 'Global sensitivity label policy'; Labels = $ownLabels; Settings = @{} })
            $before = $script:tenant.Labels | Where-Object { $_.Name -notlike 'Shoothill - *' } | ForEach-Object { "$($_.Name)=$($_.Settings | ConvertTo-Json -Compress)" }
            $null = Invoke-LabelRun -FileNames $fileNames
            $null = Invoke-LabelRun -FileNames $fileNames
            $after = $script:tenant.Labels | Where-Object { $_.Name -notlike 'Shoothill - *' } | ForEach-Object { "$($_.Name)=$($_.Settings | ConvertTo-Json -Compress)" }
            $touched = @($script:tenant.Sent | Where-Object { $_.Params.Identity -and $_.Params.Identity -notlike 'Shoothill - *' })
            if ((@($before) -join '|') -cne (@($after) -join '|') -or $touched.Count -gt 0 -or $script:tenant.LabelPolicies[0].Labels.Count -ne 4 -or -not (Test-LabelsPublished)) {
                $errors.Add("On a tenant with labels of its own, CIPP would change the customer's labels or policy: $(Get-SentSummary $touched)")
            }
            # The guide says such a tenant ends up with two of each name, which is why it says not to deploy there.
            if ($script:tenant.Labels.Count -ne 8) { $errors.Add("On a tenant with labels of its own the result is $($script:tenant.Labels.Count) labels, not the 8 the guide warns about. Update DATA-PROTECTION.md.") }

            # -- e. DLP policy, through CIPP's Baselines code --------------------------------------
            $dlpItem = Get-BaselineItem -Variable 'dlpCompliancePolicyTemplate' -Label $dlpName -Guid $dlpRowKey
            $dlpTemplate = ConvertFrom-CIPPDlpTemplateEntity -Entity ($script:tableRows | Where-Object RowKey -EQ $dlpRowKey)
            # No licence beyond the one for email, SharePoint and OneDrive: CIPP asks for more only for Teams or devices.
            if (@(Get-CIPPDlpTemplateRequirement -Template $dlpTemplate | ForEach-Object { $_ }).Count -ne 0) { $errors.Add('CIPP asks for an extra licence for the DLP template, so it holds a Teams or device location.') }

            $script:tenant = New-StandInTenant
            # The customer's own policy, enforcing and blocking. It must come through untouched.
            $script:tenant.DlpPolicies.Add([ordered]@{ Name = 'Customer card policy'; Guid = [guid]::NewGuid().ToString(); IsDefault = $false; Mode = 'Enable'; ExchangeLocation = @('All'); ExtendedProperties = '{"DlpBindings":{"Inclusions":[],"Exclusions":[]}}' })
            $script:tenant.DlpRules.Add([ordered]@{ Name = 'Customer card rule'; ParentPolicyName = 'Customer card policy'; IsAdvancedRule = $false; AdvancedRule = '{"Version":"1.0"}'; BlockAccess = $true; BlockAccessScope = 'All'; Disabled = $false; ReportSeverityLevel = 'High'; ContentContainsSensitiveInformation = (ConvertTo-StandInSensitiveType -Entries @(@{ name = 'Credit Card Number'; minCount = '1' })) })
            $ownBefore = "$($script:tenant.DlpPolicies[0] | ConvertTo-Json -Compress -Depth 10)$($script:tenant.DlpRules[0] | ConvertTo-Json -Compress -Depth 10)"

            $state = Get-CIPPBaselineDlpCompliancePolicyTemplateState -Item $dlpItem -TenantFilter 'example.com'
            if (@($state.Current.nonCompliantDlpPolicies).Count -ne 1 -or @($state.Expected.nonCompliantDlpPolicies).Count -ne 0) { $errors.Add("CIPP does not report a tenant without the DLP policy as missing it. $($state.NoDataReason)") }
            Invoke-CIPPBaselineDlpCompliancePolicyTemplate -Remediate @{} -TenantFilter 'example.com' -Current $state.Current
            $sentPolicy = @($script:tenant.Sent | Where-Object Cmdlet -EQ 'New-DlpCompliancePolicy')
            $sentRules = @($script:tenant.Sent | Where-Object Cmdlet -EQ 'New-DlpComplianceRule')
            if ($script:tenant.Sent.Count -ne 3 -or $sentPolicy.Count -ne 1 -or $sentRules.Count -ne 2) {
                $errors.Add("On a tenant without the DLP policy CIPP would send: $(Get-SentSummary $script:tenant.Sent). It must be one new policy and two new rules.")
            }
            else {
                Compare-Sent -Where 'New-DlpCompliancePolicy' -Sent $sentPolicy[0].Params -Template $dlp -Skip 'comments', 'RuleParams'
                foreach ($rule in @($dlp.RuleParams)) {
                    $call = @($sentRules | Where-Object { $_.Params.Name -ceq $rule.Name })
                    if ($call.Count -ne 1) { $errors.Add("CIPP would not create the DLP rule '$($rule.Name)' exactly once."); continue }
                    Compare-Sent -Where "New-DlpComplianceRule '$($rule.Name)'" -Sent $call[0].Params -Template $rule -Extra @{ Policy = $dlpName }
                }
            }
            # With the policy in place as Microsoft would return it, CIPP sees nothing to do.
            $state = Get-CIPPBaselineDlpCompliancePolicyTemplateState -Item $dlpItem -TenantFilter 'example.com'
            if (@($state.Current.nonCompliantDlpPolicies).Count -ne 0) {
                $errors.Add("CIPP still sees a difference straight after deploying the DLP policy: $(@($state.Current.nonCompliantDlpPolicies | ForEach-Object { "$($_.State) $(@($_.Fields) -join ', ')" }) -join '; ') $($state.NoDataReason)")
            }
            # Somebody switches the policy on in Purview: CIPP reports it and puts simulation back.
            $ours = $script:tenant.DlpPolicies | Where-Object { $_.Name -eq $dlpName }
            $ours.Mode = 'Enable'
            $state = Get-CIPPBaselineDlpCompliancePolicyTemplateState -Item $dlpItem -TenantFilter 'example.com'
            if ("$(@($state.Current.nonCompliantDlpPolicies.Fields) -join ',')" -notmatch 'Policy/Mode') { $errors.Add("CIPP does not report the DLP policy being switched from simulation to Enable. Update DATA-PROTECTION.md. $($state.NoDataReason)") }
            $script:tenant.Sent.Clear()
            Invoke-CIPPBaselineDlpCompliancePolicyTemplate -Remediate @{} -TenantFilter 'example.com' -Current $state.Current
            if ($ours.Mode -cne 'TestWithoutNotifications') { $errors.Add("CIPP does not put the DLP policy back into simulation. It would send: $(Get-SentSummary $script:tenant.Sent)") }
            # Somebody adds a block to the high count rule: CIPP reports it and takes the block off.
            $highRule = $script:tenant.DlpRules | Where-Object { $_.Name -like '*high count' }
            $highRule.BlockAccess = $true
            $state = Get-CIPPBaselineDlpCompliancePolicyTemplateState -Item $dlpItem -TenantFilter 'example.com'
            if ("$(@($state.Current.nonCompliantDlpPolicies.Fields) -join ',')" -notmatch 'BlockAccess') { $errors.Add("CIPP does not report a block added to a DLP rule by hand. Update DATA-PROTECTION.md. $($state.NoDataReason)") }
            Invoke-CIPPBaselineDlpCompliancePolicyTemplate -Remediate @{} -TenantFilter 'example.com' -Current $state.Current
            if ($highRule.BlockAccess -ne $false) { $errors.Add('CIPP does not take off a block added to a DLP rule by hand. Update DATA-PROTECTION.md.') }
            $state = Get-CIPPBaselineDlpCompliancePolicyTemplateState -Item $dlpItem -TenantFilter 'example.com'
            if (@($state.Current.nonCompliantDlpPolicies).Count -ne 0) { $errors.Add('CIPP still sees a difference after putting the DLP policy right.') }

            # The other changes the guide says CIPP puts back: a location taken off, a rule
            # switched off, a rule widened to email inside the organisation, a changed severity.
            $lowRule = $script:tenant.DlpRules | Where-Object { $_.Name -like '*low count' }
            $putBack = [ordered]@{
                'SharePoint taken off the policy'    = @{ Change = { $ours.SharePointLocation = @() }; Read = { @($ours.SharePointLocation) -join ',' }; Want = 'All' }
                'the low count rule switched off'    = @{ Change = { $lowRule.Disabled = $true }; Read = { "$($lowRule.Disabled)" }; Want = 'False' }
                'the low count rule widened'         = @{ Change = { $lowRule.AccessScope = 'InOrganization' }; Read = { "$($lowRule.AccessScope)" }; Want = 'NotInOrganization' }
                'the low count rule severity raised' = @{ Change = { $lowRule.ReportSeverityLevel = 'High' }; Read = { "$($lowRule.ReportSeverityLevel)" }; Want = 'Low' }
            }
            foreach ($case in $putBack.Keys) {
                & $putBack[$case].Change
                $state = Get-CIPPBaselineDlpCompliancePolicyTemplateState -Item $dlpItem -TenantFilter 'example.com'
                if (@($state.Current.nonCompliantDlpPolicies).Count -ne 1) { $errors.Add("CIPP does not report $case. Update DATA-PROTECTION.md.") ; continue }
                Invoke-CIPPBaselineDlpCompliancePolicyTemplate -Remediate @{} -TenantFilter 'example.com' -Current $state.Current
                $state = Get-CIPPBaselineDlpCompliancePolicyTemplateState -Item $dlpItem -TenantFilter 'example.com'
                if ((& $putBack[$case].Read) -cne $putBack[$case].Want -or @($state.Current.nonCompliantDlpPolicies).Count -ne 0) { $errors.Add("CIPP does not put back $case. Update DATA-PROTECTION.md.") }
            }
            # What the guide says CIPP reports but cannot take off, because a template from a
            # repository never clears a setting: a notification, an alert, an incident report
            # and a Teams location added by hand.
            $cannotFix = [ordered]@{
                'a notification added to a rule'     = @{ Target = $lowRule; Key = 'NotifyUser'; Value = @('Owner') }
                'an alert added to a rule'           = @{ Target = $lowRule; Key = 'GenerateAlert'; Value = @('SiteAdmin') }
                'an incident report added to a rule' = @{ Target = $lowRule; Key = 'GenerateIncidentReport'; Value = @('SiteAdmin') }
                'Teams added to the policy'          = @{ Target = $ours; Key = 'TeamsLocation'; Value = @('All') }
            }
            foreach ($case in $cannotFix.Keys) {
                $target = $cannotFix[$case].Target
                $target[$cannotFix[$case].Key] = $cannotFix[$case].Value
                $state = Get-CIPPBaselineDlpCompliancePolicyTemplateState -Item $dlpItem -TenantFilter 'example.com'
                $sentBefore = $script:tenant.Sent.Count
                $refused = $false
                try { Invoke-CIPPBaselineDlpCompliancePolicyTemplate -Remediate @{} -TenantFilter 'example.com' -Current $state.Current } catch { $refused = $_.Exception.Message -like '*cannot fix this policy*' }
                if (@($state.Current.nonCompliantDlpPolicies).Count -ne 1 -or -not $refused -or $script:tenant.Sent.Count -ne $sentBefore -or -not $target.Contains($cannotFix[$case].Key)) {
                    $errors.Add("CIPP no longer reports $case and then declines to change the policy. Update DATA-PROTECTION.md.")
                }
                $target.Remove($cannotFix[$case].Key)
            }
            # A rule added to the policy by hand is not reported and not touched.
            $script:tenant.DlpRules.Add([ordered]@{ Name = 'Rule added by hand'; ParentPolicyName = $dlpName; IsAdvancedRule = $false; AdvancedRule = '{"Version":"1.0"}'; BlockAccess = $false; BlockAccessScope = 'All'; Disabled = $false; ReportSeverityLevel = 'Low'; ContentContainsSensitiveInformation = (ConvertTo-StandInSensitiveType -Entries @(@{ name = 'Credit Card Number'; minCount = '1' })) })
            $state = Get-CIPPBaselineDlpCompliancePolicyTemplateState -Item $dlpItem -TenantFilter 'example.com'
            if (@($state.Current.nonCompliantDlpPolicies).Count -ne 0) { $errors.Add('CIPP now reports a rule added by hand to the DLP policy. Update DATA-PROTECTION.md.') }
            $script:tenant.DlpRules.RemoveAt($script:tenant.DlpRules.Count - 1)
            foreach ($call in $script:tenant.Sent) {
                foreach ($key in $call.Params.Keys) {
                    if ($key -match '^(Notify|GenerateAlert|GenerateIncidentReport|IncidentReport|Quarantine|Encrypt|Teams|EndpointDlp)') { $errors.Add("CIPP would send $key with $($call.Cmdlet). The DLP policy must notify nobody and cover email, SharePoint and OneDrive only.") }
                }
                if ($call.Params.ContainsKey('BlockAccess') -and $call.Params.BlockAccess -ne $false) { $errors.Add("CIPP would turn BlockAccess on with $($call.Cmdlet).") }
                if ($call.Params.ContainsKey('Mode') -and $call.Params.Mode -cne 'TestWithoutNotifications') { $errors.Add("CIPP would set the DLP policy to $($call.Params.Mode).") }
            }
            $ownAfter = "$($script:tenant.DlpPolicies[0] | ConvertTo-Json -Compress -Depth 10)$($script:tenant.DlpRules[0] | ConvertTo-Json -Compress -Depth 10)"
            if ($ownBefore -cne $ownAfter -or $script:tenant.DlpPolicies.Count -ne 2 -or $script:tenant.DlpRules.Count -ne 3) { $errors.Add("CIPP would change the customer's own DLP policy, or make more than one policy and two rules.") }
            $state = Get-CIPPBaselineDlpCompliancePolicyTemplateState -Item $dlpItem -TenantFilter 'example.com'
            if (@($state.Current.nonCompliantDlpPolicies).Count -ne 0) { $errors.Add('After every change was put back or removed, CIPP still sees a difference in the DLP policy.') }

            # -- f. Retention policies, through CIPP's Baselines code ------------------------------
            $script:tenant = New-StandInTenant
            $script:tenant.RetentionPolicies.Add([ordered]@{ Name = 'Customer delete after 1 year'; Guid = [guid]::NewGuid().ToString(); RestrictiveRetention = $false; Enabled = $true })
            $script:tenant.RetentionRules.Add([ordered]@{ Name = 'Customer delete rule'; Policy = $script:tenant.RetentionPolicies[0].Guid; RetentionDuration = 365; RetentionComplianceAction = 'Delete' })
            $ownBefore = "$($script:tenant.RetentionPolicies[0] | ConvertTo-Json -Compress)$($script:tenant.RetentionRules[0] | ConvertTo-Json -Compress)"
            foreach ($fileName in $retention.Keys) {
                $want = $retention[$fileName]
                $template = $retentionTemplates[$fileName]
                $item = Get-BaselineItem -Variable 'retentionCompliancePolicyTemplate' -Label $want.Name -Guid $want.RowKey
                $state = Get-CIPPBaselineRetentionCompliancePolicyTemplateState -Item $item -TenantFilter 'example.com'
                if ((@($state.Current.missingPolicies) -join '|') -cne $want.Name -or @($state.Expected.missingPolicies).Count -ne 0) { $errors.Add("CIPP does not report a tenant without '$($want.Name)' as missing it.") }
                $script:tenant.Sent.Clear()
                Invoke-CIPPBaselineRetentionCompliancePolicyTemplate -Remediate @{} -TenantFilter 'example.com' -Current $state.Current
                $sentPolicy = @($script:tenant.Sent | Where-Object Cmdlet -EQ 'New-RetentionCompliancePolicy')
                $sentRule = @($script:tenant.Sent | Where-Object Cmdlet -EQ 'New-RetentionComplianceRule')
                if ($script:tenant.Sent.Count -ne 2 -or $sentPolicy.Count -ne 1 -or $sentRule.Count -ne 1) {
                    $errors.Add("$fileName`: on a tenant without the policy CIPP would send: $(Get-SentSummary $script:tenant.Sent). It must be one new policy and one new rule.")
                    continue
                }
                Compare-Sent -Where "$fileName, New-RetentionCompliancePolicy" -Sent $sentPolicy[0].Params -Template $template -Skip 'comments', 'RuleParams'
                Compare-Sent -Where "$fileName, New-RetentionComplianceRule" -Sent $sentRule[0].Params -Template $template.RuleParams -Extra @{ Policy = $want.Name }

                # In place, CIPP reports it as there. A later run sends the policy and its rule
                # again, the policy's location included, and makes nothing new. The guide says so,
                # and says nobody has seen whether Microsoft accepts the repeated location.
                $state = Get-CIPPBaselineRetentionCompliancePolicyTemplateState -Item $item -TenantFilter 'example.com'
                if (@($state.Current.missingPolicies).Count -ne 0) { $errors.Add("CIPP still reports '$($want.Name)' as missing after creating it.") }
                foreach ($refuses in $true, $false) {
                    $script:refuseRepeatedLocation = $refuses
                    $case = if ($refuses) { 'with Microsoft refusing a repeated location' } else { 'with Microsoft accepting a repeated location' }
                    $script:tenant.Sent.Clear()
                    $failure = ''
                    try { Invoke-CIPPBaselineRetentionCompliancePolicyTemplate -Remediate @{} -TenantFilter 'example.com' -Current $state.Current } catch { $failure = "$($_.Exception.Message)" }
                    if ((Get-SentSummary $script:tenant.Sent) -cne 'Set-RetentionCompliancePolicy, Set-RetentionComplianceRule') { $errors.Add("$fileName`: $case, a later run would send: $(Get-SentSummary $script:tenant.Sent). It must only write the policy and its rule again.") }
                    $repeated = @($script:tenant.Sent | Where-Object { $_.Cmdlet -eq 'Set-RetentionCompliancePolicy' -and @($_.Params.Keys | Where-Object { $_ -like 'Add*Location' }).Count -gt 0 })
                    if ($repeated.Count -ne 1) { $errors.Add("$fileName`: $case, a later run no longer sends the policy its location again. Update DATA-PROTECTION.md.") }
                    if ($refuses -and $failure -notlike '*Could not update retention compliance policy*') { $errors.Add("$fileName`: $case, a later run does not report the failure DATA-PROTECTION.md warns about. It said: $failure") }
                    if (-not $refuses -and $failure) { $errors.Add("$fileName`: $case, a later run reports: $failure") }
                    $rule = $script:tenant.RetentionRules | Where-Object { $_.Name -eq $template.RuleParams.Name }
                    if ($rule.RetentionComplianceAction -cne 'Keep' -or $rule.RetentionDuration -ne $sevenYearsInDays -or $rule.ExpirationDateOption -cne $want.CountedFrom) { $errors.Add("$fileName`: $case, after a later run the rule is no longer keep for $sevenYearsInDays days.") }
                    $kept = $script:tenant.RetentionPolicies | Where-Object { $_.Name -eq $want.Name }
                    if (@($kept).Count -ne 1) { $errors.Add("$fileName`: $case, after a later run the policy is not there exactly once.") }
                }
                $script:refuseRepeatedLocation = $true
            }
            foreach ($call in @($script:tenant.Sent)) {
                if ($call.Params.ContainsKey('RestrictiveRetention')) { $errors.Add("CIPP would send RestrictiveRetention (Preservation Lock) with $($call.Cmdlet).") }
                if ($call.Params.ContainsKey('RetentionComplianceAction') -and $call.Params.RetentionComplianceAction -cne 'Keep') { $errors.Add("CIPP would send the retention action $($call.Params.RetentionComplianceAction).") }
            }
            $ownAfter = "$($script:tenant.RetentionPolicies[0] | ConvertTo-Json -Compress)$($script:tenant.RetentionRules[0] | ConvertTo-Json -Compress)"
            if ($ownBefore -cne $ownAfter -or $script:tenant.RetentionPolicies.Count -ne 3 -or $script:tenant.RetentionRules.Count -ne 3) { $errors.Add("CIPP would change the customer's own retention policy, or make more than the two policies and two rules.") }
            if (@($script:tenant.RetentionPolicies | Where-Object { $_.RestrictiveRetention -ne $false }).Count -gt 0) { $errors.Add('A retention policy ended up with Preservation Lock.') }

            $cippChecked = $true
        }
        catch {
            $errors.Add("Running CIPP's own code failed: $($_.Exception.Message) at $(($_.ScriptStackTrace -split "`n")[0])")
        }
    }
}

if ($errors.Count -gt 0) {
    foreach ($message in $errors) { [Console]::Error.WriteLine("ERROR: $message") }
    [Console]::Error.WriteLine("FAIL: $($errors.Count) error(s).")
    exit 1
}
$cippMessage = if ($cippChecked) { " CIPP's own code imports all seven files, saves each one as the file holds it, lists all seven, and on a stand-in tenant that refuses a location a policy already has, creates exactly what the files hold with the labels in any order, leaves the customer's own labels and policies alone, and puts back simulation and a removed block. A second deploy of a label or a retention policy was run with the repeated location accepted and refused." } else { '' }
Write-Output "PASS: 4 sensitivity labels with no encryption, each published by a policy of its own, 1 DLP policy in simulation with 2 rules that take no action, and 2 retention policies that only keep; fixed IDs and names; the guide's tables match.$cippMessage"

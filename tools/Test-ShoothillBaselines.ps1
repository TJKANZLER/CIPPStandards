#Requires -Version 7.0

<#
.SYNOPSIS
    Checks the baseline files in BaselineTemplate/.
.DESCRIPTION
    Without -CippRepositoryPath it checks the files themselves: the eight expected
    baselines, each unassigned, every control reporting only, the tier baselines in step
    with StandardsTemplateV2 and the add-ons pointing at template files that exist.

    With a local clone of CyberDrain/CIPP it also checks that the generator still writes
    exactly these files, and runs CIPP's own import code on each file against stand-in
    tables: first import, the same file again, and a changed file after somebody has
    assigned tenants and switched automatic fixing on in CIPP. It never contacts a CIPP
    instance.
#>
[CmdletBinding()]
param(
    [string]$RepositoryRoot = (Split-Path -Parent $PSScriptRoot),
    [string]$CippRepositoryPath
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $RepositoryRoot).Path
$baselineRoot = Join-Path $root 'BaselineTemplate'
$errors = [System.Collections.Generic.List[string]]::new()

# The names are how CIPP finds its own copy of a baseline. They must never change.
$tiers = [ordered]@{
    'Shoothill - Core'             = 'StandardsTemplateV2/Shoothill-Core-Foundation.json'
    'Shoothill - Business Premium' = 'StandardsTemplateV2/Shoothill-Business-Premium-Security.json'
    'Shoothill - Enhanced'         = 'StandardsTemplateV2/Shoothill-Enhanced-Hardening-Review.json'
    'Shoothill - Education'        = 'StandardsTemplateV2/Shoothill-Education-A1-A3-Security.json'
}
$addOns = [ordered]@{
    'Shoothill - Add-on: Sensitivity labels'     = @{
        Standard = 'SensitivityLabelTemplate'; Variable = 'sensitivityLabelTemplate'; NameField = 'DisplayName'
        Templates = @(
            'SensitivityLabelTemplate/Shoothill-Label-Public.json'
            'SensitivityLabelTemplate/Shoothill-Label-General.json'
            'SensitivityLabelTemplate/Shoothill-Label-Confidential.json'
            'SensitivityLabelTemplate/Shoothill-Label-Highly-Confidential.json'
        )
    }
    'Shoothill - Add-on: DLP simulation'         = @{
        Standard = 'DlpCompliancePolicyTemplate'; Variable = 'dlpCompliancePolicyTemplate'; NameField = 'name'
        Templates = @('DlpCompliancePolicyTemplate/Shoothill-UK-Financial-And-Personal-Data.json')
    }
    'Shoothill - Add-on: Keep email for 7 years' = @{
        Standard = 'RetentionCompliancePolicyTemplate'; Variable = 'retentionCompliancePolicyTemplate'; NameField = 'name'
        Templates = @('RetentionCompliancePolicyTemplate/Shoothill-Keep-Email-7-Years.json')
    }
    'Shoothill - Add-on: Keep files for 7 years' = @{
        Standard = 'RetentionCompliancePolicyTemplate'; Variable = 'retentionCompliancePolicyTemplate'; NameField = 'name'
        Templates = @('RetentionCompliancePolicyTemplate/Shoothill-Keep-Files-7-Years.json')
    }
}
$allNames = @($tiers.Keys) + @($addOns.Keys)

function Get-CippFileName {
    # CIPP's own file name for a baseline it saves to a repository. Its catalog compares
    # this with the baseline's name to show a changed file as an update.
    param([string]$Name)
    ($Name -replace '\s', '_' -replace '[^\w\d_]', '') + '.json'
}

function Test-KeyList {
    param($Object, [string[]]$Expected, [string]$Where)
    $found = @($Object.PSObject.Properties.Name)
    if (($found -join ',') -cne ($Expected -join ',')) {
        $errors.Add("$Where has the properties '$($found -join ', ')', not '$($Expected -join ', ')'.")
        return $false
    }
    $true
}

# ---- 1. The folder holds the eight files and nothing else ----------------------------------------
if (-not (Test-Path -LiteralPath $baselineRoot -PathType Container)) {
    [Console]::Error.WriteLine("ERROR: Missing folder: $baselineRoot")
    exit 1
}
$expectedFiles = @($allNames | ForEach-Object { Get-CippFileName -Name $_ })
$foundFiles = @(Get-ChildItem -LiteralPath $baselineRoot -File | ForEach-Object Name)
foreach ($fileName in $expectedFiles) { if ($fileName -cnotin $foundFiles) { $errors.Add("BaselineTemplate/$fileName is missing.") } }
foreach ($fileName in $foundFiles) { if ($fileName -cnotin $expectedFiles) { $errors.Add("BaselineTemplate/$fileName is not a baseline this check knows. Add it to the generator and to this check, or remove it.") } }

# ---- 2. Every file: unassigned, one stage, every control reporting only --------------------------
$baselines = [ordered]@{}
foreach ($name in $allNames) {
    $fileName = Get-CippFileName -Name $name
    $path = Join-Path $baselineRoot $fileName
    if (-not (Test-Path -LiteralPath $path)) { continue }
    $where = "BaselineTemplate/$fileName"
    try { $file = Get-Content -LiteralPath $path -Raw | ConvertFrom-Json -Depth 100 }
    catch { $errors.Add("$where is not valid JSON: $($_.Exception.Message)"); continue }

    if (-not (Test-KeyList -Object $file -Where $where -Expected @(
                'TemplateType', 'templateName', 'description', 'assignedTenants', 'excludedTenants',
                'alertEmails', 'alertWebhookUrl', 'disableAlerts', 'stages', 'referencedTemplates'))) { continue }
    if ($file.TemplateType -cne 'BaselineTemplate') { $errors.Add("$where`: TemplateType is '$($file.TemplateType)'. CIPP imports a baseline only from a file that says BaselineTemplate.") }
    if ($file.templateName -cne $name) { $errors.Add("$where`: the baseline is called '$($file.templateName)', not '$name'. CIPP would import it as a second baseline.") }
    if ([string]::IsNullOrWhiteSpace($file.description)) { $errors.Add("$where`: no description.") }

    $assigned = @($file.assignedTenants)
    if ($assigned.Count -ne 1 -or $assigned[0].value -cne 'Exported Template' -or $assigned[0].label -cne 'Exported Template' -or $assigned[0].type -cne 'Tenant') {
        $errors.Add("$where`: names a tenant. A file must carry only CIPP's placeholder 'Exported Template', or importing it would replace the tenants picked in CIPP.")
    }
    if (@($file.excludedTenants).Count -ne 0) { $errors.Add("$where`: names an excluded tenant.") }
    if ("$($file.alertEmails)" -ne '' -or "$($file.alertWebhookUrl)" -ne '') { $errors.Add("$where`: holds an alert address.") }
    if ($file.disableAlerts -isnot [bool] -or $file.disableAlerts) { $errors.Add("$where`: disableAlerts is not false.") }

    $stages = @($file.stages)
    if ($stages.Count -ne 1) { $errors.Add("$where`: has $($stages.Count) stages, not one."); continue }
    $stage = $stages[0]
    if (-not (Test-KeyList -Object $stage -Where "$where stage" -Expected @('name', 'logic', 'conditions', 'conditionGroups', 'standards'))) { continue }
    if ($stage.name -cne 'Default' -or $stage.logic -cne 'and' -or @($stage.conditions).Count -ne 0 -or @($stage.conditionGroups).Count -ne 0) {
        $errors.Add("$where`: the stage is not a plain 'Default' stage with no conditions.")
    }
    $controls = @($stage.standards)
    if ($controls.Count -lt 1) { $errors.Add("$where`: holds no controls.") }
    $seen = @{}
    foreach ($control in $controls) {
        $label = "$where / $($control.instance)"
        if (-not (Test-KeyList -Object $control -Where $label -Expected @('standard', 'instance', 'variables', 'remediateEnabled', 'alertEnabled', 'alertOnRemediate'))) { continue }
        if ($control.remediateEnabled -isnot [bool] -or $control.remediateEnabled) { $errors.Add("$label`: automatic fixing is not off.") }
        # CIPP switches alerts on for a control that does not say, so each must say false.
        if ($control.alertEnabled -isnot [bool] -or $control.alertEnabled) { $errors.Add("$label`: alerts are not off.") }
        if ($control.alertOnRemediate -isnot [bool] -or $control.alertOnRemediate) { $errors.Add("$label`: alert on fixing is not off.") }
        if ([string]::IsNullOrWhiteSpace($control.standard) -or [string]::IsNullOrWhiteSpace($control.instance)) { $errors.Add("$where`: a control has no name.") }
        if ($control.variables -isnot [System.Management.Automation.PSCustomObject]) { $errors.Add("$label`: its settings are not an object.") }
        if ($seen.ContainsKey("$($control.instance)")) { $errors.Add("$label`: is in the baseline twice.") }
        $seen["$($control.instance)"] = $true
    }
    $baselines[$name] = [pscustomobject]@{ Name = $name; FileName = $fileName; Path = "BaselineTemplate/$fileName"; File = $file; Controls = $controls }
}

# ---- 3. Tier baselines are in step with the templates they are made from -------------------------
foreach ($name in $tiers.Keys) {
    if (-not $baselines.Contains($name)) { continue }
    $baseline = $baselines[$name]
    $source = (Get-Content -LiteralPath (Join-Path $root $tiers[$name]) -Raw | ConvertFrom-Json -Depth 100).JSON
    if ($source -is [string]) { $source = $source | ConvertFrom-Json -Depth 100 }
    if ($source.templateName -cne $name) { $errors.Add("$($tiers[$name]) is called '$($source.templateName)', not '$name'.") }
    # The templates hold their description as HTML. CIPP's converter drops the tags.
    if ($baseline.File.description -cne ($source.description -replace '<[^>]+>', '')) { $errors.Add("$($baseline.Path): the description differs from $($tiers[$name]). Run tools/New-ShoothillBaselines.ps1.") }
    $wanted = @($source.standards.PSObject.Properties.Name)
    $held = @($baseline.Controls | ForEach-Object { "$($_.standard)" })
    if (($wanted -join ',') -cne ($held -join ',')) {
        $onlySource = @($wanted | Where-Object { $_ -cnotin $held })
        $onlyFile = @($held | Where-Object { $_ -cnotin $wanted })
        $errors.Add("$($baseline.Path): its controls are not the ones in $($tiers[$name]). Only in the template: $($onlySource -join ', '). Only in the baseline: $($onlyFile -join ', '). Run tools/New-ShoothillBaselines.ps1.")
    }
    foreach ($control in $baseline.Controls) {
        if ($control.instance -cne $control.standard) { $errors.Add("$($baseline.Path) / $($control.instance): a tier control must be listed under its own name.") }
    }
    if (@($baseline.File.referencedTemplates).Count -ne 0) { $errors.Add("$($baseline.Path): a tier baseline must not bring templates with it.") }
}

# ---- 4. Add-ons point at template files of this repository ---------------------------------------
$referenced = [ordered]@{}
foreach ($name in $addOns.Keys) {
    if (-not $baselines.Contains($name)) { continue }
    $baseline = $baselines[$name]
    $want = $addOns[$name]
    $manifest = @($baseline.File.referencedTemplates)
    if ($baseline.Controls.Count -ne $want.Templates.Count -or $manifest.Count -ne $want.Templates.Count) {
        $errors.Add("$($baseline.Path): holds $($baseline.Controls.Count) control(s) and brings $($manifest.Count) template(s), not $($want.Templates.Count) of each.")
        continue
    }
    if ($baseline.File.description -notmatch 'DATA-PROTECTION\.md') { $errors.Add("$($baseline.Path): the description does not point at DATA-PROTECTION.md.") }
    for ($i = 0; $i -lt $want.Templates.Count; $i++) {
        $templatePath = $want.Templates[$i]
        $control = $baseline.Controls[$i]
        $entry = $manifest[$i]
        $label = "$($baseline.Path) / $($control.instance)"
        if (-not (Test-Path -LiteralPath (Join-Path $root $templatePath))) { $errors.Add("$label`: $templatePath does not exist."); continue }
        $row = Get-Content -LiteralPath (Join-Path $root $templatePath) -Raw | ConvertFrom-Json -Depth 100
        $inner = if ($row.JSON -is [string]) { $row.JSON | ConvertFrom-Json -Depth 100 } else { $row.JSON }
        $templateName = "$($inner.($want.NameField))"
        $folder = ($templatePath -split '/')[0]
        if ($row.PartitionKey -cne $folder -or -not $row.RowKey -or -not $templateName) { $errors.Add("$templatePath has no usable PartitionKey, RowKey or $($want.NameField)."); continue }

        if ($control.standard -cne $want.Standard) { $errors.Add("$label`: is CIPP's control '$($control.standard)', not '$($want.Standard)'.") }
        if ($control.instance -cne "$($want.Standard)#$("$($row.RowKey)".Substring(0, 8))") { $errors.Add("$label`: is not listed as '$($want.Standard)#' and the start of the template's ID.") }
        if (-not (Test-KeyList -Object $control.variables -Where "$label settings" -Expected @($want.Variable))) { continue }
        $choice = $control.variables.($want.Variable)
        if (-not (Test-KeyList -Object $choice -Where "$label choice" -Expected @('label', 'value'))) { continue }
        if ($choice.value -cne $row.RowKey) { $errors.Add("$label`: points at the template ID '$($choice.value)'. $templatePath is '$($row.RowKey)'.") }
        if ($choice.label -cne $templateName) { $errors.Add("$label`: shows the template as '$($choice.label)'. $templatePath is called '$templateName'.") }

        if (-not (Test-KeyList -Object $entry -Where "$($baseline.Path) template list entry $($i + 1)" -Expected @('partition', 'guid', 'displayName', 'path'))) { continue }
        if ($entry.path -cne $templatePath -or $entry.partition -cne $row.PartitionKey -or $entry.guid -cne $row.RowKey -or $entry.displayName -cne $templateName) {
            $errors.Add("$($baseline.Path): template list entry $($i + 1) does not describe $templatePath.")
        }
        if ($referenced.Contains($templatePath)) { $errors.Add("$templatePath is used by two add-ons.") }
        $referenced[$templatePath] = [pscustomobject]@{ Partition = "$($row.PartitionKey)"; Guid = "$($row.RowKey)"; Name = $templateName }
    }
}

# ---- 5. The guide names every baseline -----------------------------------------------------------
$guidePath = Join-Path $root 'DEPLOYMENT.md'
$guide = if (Test-Path -LiteralPath $guidePath) { Get-Content -LiteralPath $guidePath -Raw } else { '' }
foreach ($name in $allNames) {
    if (-not $guide.Contains("``$name``")) { $errors.Add("DEPLOYMENT.md does not name the baseline ``$name``.") }
    # The guide's table says how many controls each baseline should show once imported.
    if ($baselines.Contains($name)) {
        $count = @($baselines[$name].Controls).Count
        if (-not $guide.Contains("| ``$name`` | $count |")) { $errors.Add("DEPLOYMENT.md does not say that ``$name`` holds $count controls. Update the table in step 3.") }
    }
}
foreach ($text in '**Browse Catalog**', '**Disable Scheduled Runs**', '**Update Available**', '`Exported Template`') {
    if (-not $guide.Contains($text)) { $errors.Add("DEPLOYMENT.md no longer mentions $text.") }
}

# ---- 6. With a CIPP clone: the generator and CIPP's own import code ------------------------------
$cippChecked = $false
if ($CippRepositoryPath -and $errors.Count -eq 0) {
    $cipp = (Resolve-Path -LiteralPath $CippRepositoryPath).Path
    $backend = Join-Path $cipp 'backend'
    $definitionRoot = Join-Path $backend 'Config/BaselineStandards'
    $allSource = @(if (Test-Path -LiteralPath (Join-Path $backend 'Modules')) { Get-ChildItem -LiteralPath (Join-Path $backend 'Modules') -Recurse -Filter '*.ps1' -File })
    $needed = [ordered]@{}
    foreach ($functionName in 'Import-CIPPBaselineTemplate', 'New-CIPPBaseline', 'Get-CIPPBaselineOutOfScopeAssignment', 'Import-CommunityTemplate',
        'Invoke-ExecCommunityRepo', 'Invoke-ListCommunityRepoTemplates', 'Push-CIPPBaselineToRepo', 'Invoke-CIPPBaselineMigration') {
        $needed[$functionName] = $allSource | Where-Object Name -EQ "$functionName.ps1" | Select-Object -First 1
    }
    $absent = @($needed.Keys | Where-Object { -not $needed[$_] })
    if ($absent.Count -gt 0 -or -not (Test-Path -LiteralPath $definitionRoot)) {
        $errors.Add("CIPP source not found or incomplete at $cipp. Missing: $($absent -join ', '). If the clone is current, CIPP has moved its Baselines code and this check needs updating.")
    }
    else {
        # -- a. The generator still writes exactly these files -------------------------------------
        $scratch = Join-Path ([System.IO.Path]::GetTempPath()) "baseline-files-$([guid]::NewGuid().ToString('N'))"
        New-Item -ItemType Directory -Path $scratch | Out-Null
        try {
            & (Join-Path $PSScriptRoot 'New-ShoothillBaselines.ps1') -RepositoryRoot $root -CippRepositoryPath $cipp -OutputPath $scratch 6> $null | Out-Null
            foreach ($fileName in $expectedFiles) {
                $made = Join-Path $scratch $fileName
                if (-not (Test-Path -LiteralPath $made)) { $errors.Add("The generator no longer writes BaselineTemplate/$fileName.") }
                elseif ((Get-FileHash -LiteralPath $made).Hash -ne (Get-FileHash -LiteralPath (Join-Path $baselineRoot $fileName)).Hash) {
                    $errors.Add("BaselineTemplate/$fileName differs from what tools/New-ShoothillBaselines.ps1 writes. Change the template or the generator and run it, not the file.")
                }
            }
            $extra = @(Get-ChildItem -LiteralPath $scratch | Where-Object { $_.Name -cnotin $expectedFiles })
            if ($extra.Count -gt 0) { $errors.Add("The generator writes file(s) this check does not know: $(@($extra.Name) -join ', ').") }
        }
        catch { $errors.Add("The generator failed: $($_.Exception.Message)") }
        finally { Remove-Item -LiteralPath $scratch -Recurse -Force -ErrorAction SilentlyContinue }

        # -- b. Every control is one CIPP has, and the add-on controls work the way the files assume
        $definitions = @{}
        foreach ($definitionFile in Get-ChildItem -LiteralPath $definitionRoot -Filter '*.json' -Recurse) {
            $definition = Get-Content -LiteralPath $definitionFile.FullName -Raw | ConvertFrom-Json -Depth 100
            if ($definition.name) { $definitions["$($definition.name)"] = $definition }
        }
        foreach ($baseline in $baselines.Values) {
            foreach ($control in $baseline.Controls) {
                $definition = $definitions["$($control.standard)"]
                if (-not $definition) { $errors.Add("$($baseline.Path) / $($control.instance): CIPP has no control called '$($control.standard)'.") }
            }
        }
        foreach ($name in $addOns.Keys) {
            $want = $addOns[$name]
            $definition = $definitions[$want.Standard]
            if (-not $definition) { continue }
            $partition = ($want.Templates[0] -split '/')[0]
            if ($definition.multiple -ne $true -or $definition.instanceIdentity -cne $want.Variable -or $definition.identity.partition -cne $partition -or
                $definition.variables.($want.Variable).api.valueField -cne 'GUID') {
                $errors.Add("CIPP's '$($want.Standard)' control no longer takes its template as '$($want.Variable)', by template ID, from the $partition templates. The add-on '$name' needs rebuilding.")
            }
        }

        # -- c. The parts of CIPP this relies on still read the way they did ------------------------
        $sanitise = "-replace '\s', '_' -replace '[^\w\d_]', ''"
        $pins = [ordered]@{
            'Invoke-ExecCommunityRepo'          = @("`$Content.TemplateType -eq 'BaselineTemplate'", 'Import-CIPPBaselineTemplate -Baseline $Content')
            'Invoke-ListCommunityRepoTemplates' = @("'BaselineTemplate'", $sanitise)
            'Push-CIPPBaselineToRepo'           = @("'BaselineTemplate/{0}.json'", $sanitise)
        }
        foreach ($functionName in $pins.Keys) {
            $text = Get-Content -LiteralPath $needed[$functionName].FullName -Raw
            foreach ($pin in $pins[$functionName]) {
                if (-not $text.Contains($pin)) { $errors.Add("CIPP's $functionName no longer contains: $pin. Check how the catalog finds and names baseline files, then update the generator and this check.") }
            }
        }

        try {
            # -- Stand-ins for CIPP's storage, tenants and GitHub -----------------------------------
            $script:tables = @{}
            $script:writes = 0
            function Get-CippTable { param($tablename) @{ TableName = "$tablename" } }
            function ConvertTo-CIPPODataFilterValue { param($Value) "$Value" }
            function Get-StandInRows {
                param([string]$TableName)
                if (-not $script:tables.ContainsKey($TableName)) { $script:tables[$TableName] = [System.Collections.Generic.List[object]]::new() }
                , $script:tables[$TableName]
            }
            function Get-CIPPAzDataTableEntity {
                [CmdletBinding()]
                param($TableName, $Filter, [switch]$Force, $Property)
                $rows = Get-StandInRows -TableName $TableName
                if (-not $Filter) { return @($rows) }
                if ($Filter -match '\s(or|ne|gt|lt|ge|le)\s') { throw "The stand-in table cannot read the filter: $Filter" }
                $clauses = @([regex]::Matches("$Filter", "(\w+) eq '([^']*)'") | ForEach-Object { , @($_.Groups[1].Value, $_.Groups[2].Value) })
                if ($clauses.Count -eq 0) { throw "The stand-in table cannot read the filter: $Filter" }
                @($rows | Where-Object {
                        $row = $_
                        @($clauses | Where-Object { "$($row.($_[0]))" -ne $_[1] }).Count -eq 0
                    })
            }
            function Add-CIPPAzDataTableEntity {
                [CmdletBinding()]
                param($TableName, $Entity, [switch]$Force, $OperationType)
                $rows = Get-StandInRows -TableName $TableName
                foreach ($item in @($Entity)) {
                    $row = if ($item -is [System.Collections.IDictionary]) { [pscustomobject]$item } else { $item | Select-Object * }
                    $old = @($rows | Where-Object { $_.PartitionKey -eq $row.PartitionKey -and $_.RowKey -eq $row.RowKey })
                    foreach ($oldRow in $old) { $null = $rows.Remove($oldRow) }
                    $rows.Add($row)
                    $script:writes++
                }
            }
            function Remove-CIPPAzDataTableEntity {
                [CmdletBinding()]
                param($TableName, $Entity, [switch]$Force)
                $rows = Get-StandInRows -TableName $TableName
                foreach ($item in @($Entity)) {
                    $old = @($rows | Where-Object { $_.PartitionKey -eq $item.PartitionKey -and $_.RowKey -eq $item.RowKey })
                    foreach ($oldRow in $old) { $null = $rows.Remove($oldRow) }
                }
            }
            $script:tenants = @(
                [pscustomobject]@{ customerId = '11111111-1111-4111-8111-111111111111'; defaultDomainName = 'one.example'; initialDomainName = 'one.onmicrosoft.example' }
                [pscustomobject]@{ customerId = '22222222-2222-4222-8222-222222222222'; defaultDomainName = 'two.example'; initialDomainName = 'two.onmicrosoft.example' }
            )
            function Get-CIPPTenantLookup {
                $lookup = @{}
                foreach ($tenant in $script:tenants) { foreach ($key in $tenant.customerId, $tenant.defaultDomainName, $tenant.initialDomainName) { $lookup[$key] = $tenant } }
                $lookup
            }
            function Get-TenantGroups { , @([pscustomobject]@{ Id = '33333333-3333-4333-8333-333333333333'; Name = 'Example group'; Members = @($script:tenants[1]) }) }
            # No restriction: the import is run by somebody who may edit baselines for every tenant.
            function Get-CippRequestAllowedPermissions { $null }
            function Test-CippTemplateWriteAccess { $true }
            function Write-LogMessage { }
            function Get-CippException { param($Exception) @{ NormalizedError = "$($Exception.Exception.Message)" } }
            function Get-CippErrorStatusCode { 500 }
            function Get-CIPPBaselineWorkItems { }
            function Add-CIPPBaselineHistoryEvent { }
            $script:shaOverride = @{}
            function Get-GitHubFileContents {
                param($FullName, $Path, $Branch)
                $filePath = Join-Path $root $Path
                if (-not (Test-Path -LiteralPath $filePath)) { throw "Not in the repository: $Path" }
                $content = Get-Content -LiteralPath $filePath -Raw
                $sha = if ($script:shaOverride.ContainsKey("$Path")) { $script:shaOverride["$Path"] } else { (Get-FileHash -LiteralPath $filePath -Algorithm SHA1).Hash.ToLowerInvariant() }
                [pscustomobject]@{ content = $content; sha = $sha }
            }
            function Get-GitHubFileTree { throw 'A template was looked for by name. Every add-on names the path of each template it brings.' }

            . $needed['Get-CIPPBaselineOutOfScopeAssignment'].FullName
            . $needed['New-CIPPBaseline'].FullName
            . $needed['Import-CommunityTemplate'].FullName
            . $needed['Import-CIPPBaselineTemplate'].FullName

            $repository = 'example/repository'
            function Import-BaselineFile {
                # What the catalog's Import button does with a baseline file.
                param($Baseline, [string]$Sha)
                $content = (Get-GitHubFileContents -FullName $repository -Path $Baseline.Path -Branch 'main').content | ConvertFrom-Json
                $before = $script:writes
                $message = Import-CIPPBaselineTemplate -Baseline $content -FullName $repository -Branch 'main' -SHA $Sha -Path $Baseline.Path -User 'someone@example.invalid' 3>$null 6>$null
                [pscustomobject]@{ Message = "$message"; Writes = $script:writes - $before }
            }
            function Get-Rollout {
                param([string]$Name)
                $all = Get-StandInRows -TableName 'BaselineRollouts'
                @($all | Where-Object { $_.templateName -ceq $Name })
            }
            function Get-ControlRows {
                param([string]$Guid)
                $all = Get-StandInRows -TableName 'Baselines'
                @($all | Where-Object { $_.PartitionKey -eq 'standardItem' -and $_.templateId -eq $Guid })
            }

            foreach ($baseline in $baselines.Values) {
                $name = $baseline.Name
                $count = $baseline.Controls.Count
                $brings = @($baseline.File.referencedTemplates).Count
                $templatesBefore = (Get-StandInRows -TableName 'templates').Count

                # First import: a new baseline, unassigned and reporting only.
                $first = Import-BaselineFile -Baseline $baseline -Sha 'first'
                $rollouts = Get-Rollout -Name $name
                if ($rollouts.Count -ne 1) { $errors.Add("$name`: importing the file made $($rollouts.Count) baselines, not one. CIPP said: $($first.Message)"); continue }
                $rollout = $rollouts[0]
                $guid = "$($rollout.RowKey)"
                if ($first.Message -notlike "Imported baseline '$name' ($count delta rows) with $brings related template*" -or $first.Message -notlike "*arrives assigned to the 'Exported Template' placeholder*") {
                    $errors.Add("$name`: CIPP's import said something unexpected: $($first.Message)")
                }
                if ($rollout.Source -cne $repository -or $rollout.SHA -cne 'first' -or $rollout.SourcePath -cne $baseline.Path) { $errors.Add("$name`: the imported baseline is not linked to its file in the repository.") }
                $assignedValues = @($rollout.assignedTo | ConvertFrom-Json | ForEach-Object { "$($_.value)" })
                if (($assignedValues -join ',') -cne 'Exported Template') { $errors.Add("$name`: arrives assigned to '$($assignedValues -join ', ')', not to the placeholder alone.") }
                if ("$($rollout.excludedTenants)" -ne '[]' -or "$($rollout.alertEmails)" -ne '' -or "$($rollout.alertWebhookUrl)" -ne '' -or $rollout.disableAlerts -ne $false) { $errors.Add("$name`: arrives with exclusions or alert settings.") }
                # CIPP gives a newly imported baseline scheduled runs. The guide has them switched
                # off before any tenant is assigned. If this changes, the guide can lose that step.
                if ($rollout.disableScheduledRuns -ne $false) { $errors.Add("$name`: CIPP now imports a baseline with scheduled runs already off. Update DEPLOYMENT.md, which says to switch them off by hand.") }
                if (@($rollout.Stages | ConvertFrom-Json).Count -ne 1) { $errors.Add("$name`: does not arrive as a single stage.") }
                $rows = Get-ControlRows -Guid $guid
                if ($rows.Count -ne $count) { $errors.Add("$name`: arrives with $($rows.Count) control row(s), not $count.") }
                foreach ($row in $rows) {
                    if ($row.remediateEnabled -ne $false -or $row.alertEnabled -ne $false -or $row.alertOnRemediate -ne $false) { $errors.Add("$name / $($row.standardName): arrives with automatic fixing or alerts on.") }
                    if ($row.scope -cne 'tenant' -or $row.scopeId -cne 'Exported Template') { $errors.Add("$name / $($row.standardName): arrives aimed at '$($row.scopeId)'.") }
                    $control = $baseline.Controls | Where-Object { "$($_.instance)" -ceq "$($row.standardName)" }
                    if (-not $control) { $errors.Add("$name`: arrives with a control the file does not hold: $($row.standardName)."); continue }
                    $expected = [string](ConvertTo-Json -Compress -Depth 100 -InputObject $control.variables)
                    if ($row.expectedValue -cne $expected) { $errors.Add("$name / $($row.standardName): arrives with settings that are not the file's.") }
                }
                # The templates an add-on brings are in CIPP's template list, under their own IDs.
                $templateRows = Get-StandInRows -TableName 'templates'
                if ($templateRows.Count - $templatesBefore -ne $brings) { $errors.Add("$name`: importing it added $($templateRows.Count - $templatesBefore) template(s), not $brings.") }
                foreach ($entry in @($baseline.File.referencedTemplates)) {
                    $found = @($templateRows | Where-Object { $_.PartitionKey -ceq $entry.partition -and $_.RowKey -ceq $entry.guid })
                    if ($found.Count -ne 1 -or $found[0].Source -cne $repository -or $found[0].SourcePath -cne $entry.path) { $errors.Add("$name`: importing it did not bring $($entry.path) into CIPP.") }
                    elseif ($found[0].PSObject.Properties.Name -contains 'ManualImport') { $errors.Add("$name`: $($entry.path) came in marked as imported by hand, so the weekly import would stop updating it.") }
                }

                # The same file again changes nothing.
                $again = Import-BaselineFile -Baseline $baseline -Sha 'first'
                if ($again.Writes -ne 0 -or $again.Message -notlike '*already up to date*') { $errors.Add("$name`: importing the unchanged file again wrote something. CIPP said: $($again.Message)") }

                # Somebody assigns tenants in CIPP, switches scheduled runs off, sets alert options,
                # and switches automatic fixing on for one control.
                $editedStage = $baseline.File.stages[0] | ConvertTo-Json -Depth 100 | ConvertFrom-Json -Depth 100
                @($editedStage.standards)[0].remediateEnabled = $true
                @($editedStage.standards)[0].alertEnabled = $true
                $edit = [pscustomobject]@{
                    GUID                 = $guid
                    templateName         = $name
                    description          = "$($baseline.File.description)"
                    assignedTenants      = @(
                        [pscustomobject]@{ label = 'All Tenants'; value = 'AllTenants'; type = 'Tenant' }
                        [pscustomobject]@{ label = 'Example group'; value = '33333333-3333-4333-8333-333333333333'; type = 'Group' }
                        [pscustomobject]@{ label = 'One (one.example)'; value = 'one.example'; type = 'Tenant' }
                    )
                    excludedTenants      = @([pscustomobject]@{ label = 'Two (two.example)'; value = 'two.example'; type = 'Tenant' })
                    alertEmails          = 'alerts@example.invalid'
                    alertWebhookUrl      = ''
                    disableAlerts        = $true
                    disableScheduledRuns = $true
                    stages               = @($editedStage)
                }
                $null = New-CIPPBaseline -Baseline $edit -User 'someone@example.invalid'
                $edited = Get-ControlRows -Guid $guid
                if ($edited.Count -ne $count * 3 -or @($edited | Where-Object { $_.remediateEnabled -eq $true }).Count -ne 3) {
                    $errors.Add("$name`: the stand-in for an edit in CIPP did not take, so the next check would prove nothing.")
                    continue
                }
                $unchanged = Import-BaselineFile -Baseline $baseline -Sha 'first'
                if ($unchanged.Writes -ne 0) { $errors.Add("$name`: importing the unchanged file undid an edit made in CIPP.") }

                # A changed file: the same baseline, its tenants and options kept, its controls
                # the file's again. Automatic fixing switched on in CIPP is off again.
                $changed = Import-BaselineFile -Baseline $baseline -Sha 'second'
                $rollouts = Get-Rollout -Name $name
                if ($rollouts.Count -ne 1 -or "$($rollouts[0].RowKey)" -cne $guid) { $errors.Add("$name`: importing a changed file made a second baseline instead of updating the first."); continue }
                $rollout = $rollouts[0]
                if ($changed.Message -notlike "Imported baseline '$name' ($($count * 3) delta rows)*" -or $changed.Message -like '*placeholder*') { $errors.Add("$name`: CIPP's import of a changed file said something unexpected: $($changed.Message)") }
                if ($rollout.SHA -cne 'second' -or $rollout.Source -cne $repository) { $errors.Add("$name`: after a changed file the baseline is not linked to the new version.") }
                $assignedValues = @($rollout.assignedTo | ConvertFrom-Json | ForEach-Object { "$($_.value)" })
                if (($assignedValues -join ',') -cne 'AllTenants,33333333-3333-4333-8333-333333333333,one.example') { $errors.Add("$name`: a changed file replaced the tenants picked in CIPP with '$($assignedValues -join ', ')'.") }
                if ("$($rollout.excludedTenants)" -notmatch '22222222-2222-4222-8222-222222222222' -or "$($rollout.alertEmails)" -cne 'alerts@example.invalid' -or $rollout.disableAlerts -ne $true) {
                    $errors.Add("$name`: a changed file dropped the exclusions or alert settings made in CIPP.")
                }
                if ($rollout.disableScheduledRuns -ne $true) { $errors.Add("$name`: a changed file switched scheduled runs back on.") }
                $rows = Get-ControlRows -Guid $guid
                if ($rows.Count -ne $count * 3) { $errors.Add("$name`: after a changed file there are $($rows.Count) control rows, not $($count * 3).") }
                if (@($rows | Where-Object { $_.remediateEnabled -ne $false -or $_.alertEnabled -ne $false -or $_.alertOnRemediate -ne $false }).Count -gt 0) {
                    $errors.Add("$name`: after a changed file a control still has automatic fixing or alerts on. DEPLOYMENT.md says the file decides.")
                }
                if ((Get-StandInRows -TableName 'templates').Count - $templatesBefore -ne $brings) { $errors.Add("$name`: a changed baseline file added templates a second time.") }
            }

            $allRollouts = @((Get-StandInRows -TableName 'BaselineRollouts').ToArray())
            if ($allRollouts.Count -ne $allNames.Count -or @($allRollouts.RowKey | Select-Object -Unique).Count -ne $allNames.Count) { $errors.Add("Importing all the files left $($allRollouts.Count) baselines, not $($allNames.Count).") }
            if ((Get-StandInRows -TableName 'templates').Count -ne $referenced.Count) { $errors.Add("Importing all the files left $((Get-StandInRows -TableName 'templates').Count) templates, not $($referenced.Count).") }

            # -- d. The weekly import is handed these files too, and must leave them alone ----------
            foreach ($file in $allSource | Where-Object { $_.FullName -match '[\\/]CIPPCore[\\/]' -and $_.Name -match 'Intune|ODataProperties' -and $_.Name -notmatch '^Invoke-' }) { . $file.FullName }
            foreach ($baseline in $baselines.Values) {
                $content = Get-Content -LiteralPath (Join-Path $root $baseline.Path) -Raw | ConvertFrom-Json
                $before = $script:writes
                $result = try { "$(Import-CommunityTemplate -Template $content -SHA 'weekly' -Source $repository -Path $baseline.Path 3>$null 6>$null)" } catch { "threw: $($_.Exception.Message)" }
                if ($script:writes -ne $before) { $errors.Add("$($baseline.Path): CIPP's weekly import wrote something for a baseline file.") }
                if ($result -notlike '*was not imported*') { $errors.Add("$($baseline.Path): CIPP's weekly import no longer refuses a baseline file. It said: $result") }
            }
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
$controlTotal = ($baselines.Values | ForEach-Object { $_.Controls.Count } | Measure-Object -Sum).Sum
$cippMessage = if ($cippChecked) { " The generator writes exactly these files. CIPP's own code imports each as one unassigned baseline with every control reporting only, leaves it alone when the file has not changed, and on a changed file updates the same baseline, keeps its tenants, exclusions, alert settings and schedule, and takes every control from the file. CIPP's weekly import leaves the files alone." } else { ' Run with -CippRepositoryPath to check the generator and CIPP''s own import code.' }
Write-Output "PASS: $($baselines.Count) baseline files ($($tiers.Count) tiers, $($addOns.Count) add-ons, $controlTotal controls), each unassigned, one stage, every control reporting only; tier baselines hold the controls of their templates; add-ons point at $($referenced.Count) template files of this repository.$cippMessage"

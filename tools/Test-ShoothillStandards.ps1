[CmdletBinding()]
param(
    [string]$RepositoryRoot = (Split-Path -Parent $PSScriptRoot),
    [string]$CippStandardsCatalogPath
)

$ErrorActionPreference = 'Stop'
$templateRoot = Join-Path $RepositoryRoot 'StandardsTemplateV2'
$errors = [System.Collections.Generic.List[string]]::new()
$templates = @()

if (-not (Test-Path -LiteralPath $templateRoot -PathType Container)) {
    Write-Error "Missing template directory: $templateRoot"
    exit 1
}

$files = @(Get-ChildItem -LiteralPath $templateRoot -Filter '*.json' -File)
if ($files.Count -ne 4) {
    $errors.Add("Expected 4 StandardsTemplateV2 JSON files but found $($files.Count).")
}

foreach ($file in $files) {
    try {
        $outer = Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json -Depth 100
    }
    catch {
        $errors.Add("Invalid outer JSON in $($file.Name): $($_.Exception.Message)")
        continue
    }

    if ($outer.PartitionKey -ne 'StandardsTemplateV2') {
        $errors.Add("Invalid PartitionKey in $($file.Name).")
    }
    if (-not $outer.RowKey -or $outer.RowKey -ne $outer.GUID) {
        $errors.Add("RowKey and outer GUID do not match in $($file.Name).")
    }

    try {
        $inner = $outer.JSON | ConvertFrom-Json -Depth 100
    }
    catch {
        $errors.Add("Invalid embedded template JSON in $($file.Name): $($_.Exception.Message)")
        continue
    }

    if ($inner.GUID -ne $outer.RowKey) {
        $errors.Add("Inner GUID does not match RowKey in $($file.Name).")
    }
    if (-not $inner.runManually) {
        $errors.Add("Template must import as manual-only: $($file.Name).")
    }
    if (@($inner.tenantFilter).Count -ne 1 -or $inner.tenantFilter[0].value -ne 'Template Tenant') {
        $errors.Add("Template is not safely unassigned: $($file.Name).")
    }
    if (@($inner.excludedTenants).Count -ne 0) {
        $errors.Add("Community template must not contain tenant-specific exclusions: $($file.Name).")
    }

    $standardCount = @($inner.standards.PSObject.Properties).Count
    if ($standardCount -gt 40) {
        $errors.Add("$($file.Name) has $standardCount standards; CIPP recommends no more than 40.")
    }

    foreach ($standard in $inner.standards.PSObject.Properties) {
        $actions = @($standard.Value.action)
        if ($actions.Count -ne 1 -or $actions[0].value -notin @('Report', 'Remediate') -or $actions[0].label -ne $actions[0].value) {
            $errors.Add("Invalid action for $($standard.Name) in $($file.Name).")
        }
        if ($inner.type -eq 'drift') {
            if ($actions[0].value -ne 'Report') {
                $errors.Add("Drift standard $($standard.Name) is not Report-only.")
            }
            if ($standard.Value.autoRemediate -ne $false) {
                $errors.Add("Drift standard $($standard.Name) does not explicitly disable auto-remediation.")
            }
        }
        elseif ($standard.Value.PSObject.Properties.Name -contains 'autoRemediate') {
            $errors.Add("Regular template standard $($standard.Name) unexpectedly contains autoRemediate.")
        }
    }

    $templates += [pscustomobject]@{
        File         = $file.Name
        Outer        = $outer
        Inner        = $inner
        StandardIds  = @($inner.standards.PSObject.Properties.Name)
        StandardCount = $standardCount
    }
}

foreach ($duplicate in $templates | Group-Object { $_.Outer.RowKey } | Where-Object Count -gt 1) {
    $errors.Add("Duplicate template GUID: $($duplicate.Name)")
}
foreach ($duplicate in $templates | Group-Object { $_.Inner.templateName } | Where-Object Count -gt 1) {
    $errors.Add("Duplicate template name: $($duplicate.Name)")
}

$expected = [ordered]@{
    'SHOOTHILL | Core | M365 Foundation'          = 30
    'SHOOTHILL | Business Premium | Security'     = 22
    'SHOOTHILL | Enhanced | Review Required'      = 18
    'SHOOTHILL | Drift | Managed Tenant'          = 40
}
foreach ($name in $expected.Keys) {
    $template = $templates | Where-Object { $_.Inner.templateName -eq $name }
    if (@($template).Count -ne 1) {
        $errors.Add("Expected exactly one template named '$name'.")
        continue
    }
    if ($template.StandardCount -ne $expected[$name]) {
        $errors.Add("$name should contain $($expected[$name]) controls but has $($template.StandardCount).")
    }
}

$driftTemplates = @($templates | Where-Object { $_.Inner.type -eq 'drift' })
if ($driftTemplates.Count -ne 1) {
    $errors.Add("Expected exactly one drift template but found $($driftTemplates.Count).")
}

$regularTemplates = @($templates | Where-Object { $_.Inner.type -ne 'drift' })
if ($regularTemplates.Count -ne 3) {
    $errors.Add("Expected three regular standards templates but found $($regularTemplates.Count).")
}

$core = $templates | Where-Object { $_.Inner.templateName -eq 'SHOOTHILL | Core | M365 Foundation' }
$business = $templates | Where-Object { $_.Inner.templateName -eq 'SHOOTHILL | Business Premium | Security' }
$enhanced = $templates | Where-Object { $_.Inner.templateName -eq 'SHOOTHILL | Enhanced | Review Required' }
$drift = $templates | Where-Object { $_.Inner.templateName -eq 'SHOOTHILL | Drift | Managed Tenant' }

foreach ($template in @($core, $business)) {
    foreach ($standard in $template.Inner.standards.PSObject.Properties) {
        if ($standard.Value.action[0].value -ne 'Remediate') {
            $errors.Add("Enforcement template standard is not Remediate: $($template.Inner.templateName) / $($standard.Name)")
        }
    }
}
foreach ($standard in $enhanced.Inner.standards.PSObject.Properties) {
    if ($standard.Value.action[0].value -ne 'Report') {
        $errors.Add("Enhanced standard must remain Report-only: $($standard.Name)")
    }
}

if ($business.StandardIds -contains 'AtpPolicyForO365') {
    $errors.Add('Safe Documents must not appear in the Business Premium template.')
}
if ($enhanced.StandardIds -notcontains 'AtpPolicyForO365') {
    $errors.Add('Safe Documents should remain isolated in the Enhanced review template.')
}

$regularIds = @($core.StandardIds + $business.StandardIds + $enhanced.StandardIds)
foreach ($duplicate in $regularIds | Group-Object | Where-Object Count -gt 1) {
    $errors.Add("A standard is owned by multiple regular Shoothill tiers: $($duplicate.Name)")
}

foreach ($id in $business.StandardIds) {
    if ($drift.StandardIds -notcontains $id) {
        $errors.Add("Business Premium standard is missing from drift: $id")
    }
}

$expectedDriftCore = @(
    'AuditLog', 'FormsPhishingProtection', 'DisableGuestDirectory', 'laps',
    'PasswordExpireDisabled', 'EnableFIDO2',
    'DisableTenantCreation', 'DisableAppCreation', 'AuthMethodsSettings',
    'EnableMailboxAuditing', 'SpoofWarn', 'AddDKIM', 'AddDMARCToMOERA',
    'TeamsZAP', 'TeamsMeetingVerification', 'SPDisallowInfectedFiles', 'SPAzureB2B',
    'DefaultSharingLink'
)
foreach ($id in $expectedDriftCore) {
    if ($drift.StandardIds -notcontains $id) {
        $errors.Add("Required Core standard is missing from drift: $id")
    }
}

foreach ($template in $templates) {
    if ($template.StandardIds -contains 'Disablex509Certificate') {
        $errors.Add("Disablex509Certificate must not appear in $($template.Inner.templateName); it conflicts with the Shoothill Conditional Access baseline's certificate-based-authentication option for admins.")
    }
    if ($template.StandardIds -contains 'DisableSecurityGroupUsers') {
        $errors.Add("DisableSecurityGroupUsers must not appear in $($template.Inner.templateName); CIPP's own catalog documents that it also breaks Teams self-service creation.")
    }
}

$allJson = @(Get-ChildItem -LiteralPath $RepositoryRoot -Filter '*.json' -File -Recurse)
foreach ($json in $allJson) {
    if ($json.Directory.FullName -ne (Resolve-Path -LiteralPath $templateRoot).Path) {
        $errors.Add("JSON outside StandardsTemplateV2 may be exposed by the CIPP repository importer: $($json.FullName)")
    }
}

if ($CippStandardsCatalogPath) {
    if (-not (Test-Path -LiteralPath $CippStandardsCatalogPath -PathType Leaf)) {
        $errors.Add("CIPP standards catalog was not found: $CippStandardsCatalogPath")
    }
    else {
        try {
            $catalog = Get-Content -LiteralPath $CippStandardsCatalogPath -Raw | ConvertFrom-Json -Depth 100
            $catalogById = @{}
            foreach ($item in $catalog) {
                $catalogById[($item.name -replace '^standards\.', '')] = $item
            }

            foreach ($template in $templates) {
                foreach ($standard in $template.Inner.standards.PSObject.Properties) {
                    if (-not $catalogById.ContainsKey($standard.Name)) {
                        $errors.Add("Unknown current CIPP standard: $($standard.Name)")
                        continue
                    }
                    $allowedFields = @(
                        'action', 'autoRemediate'
                        @($catalogById[$standard.Name].addedComponent) | ForEach-Object {
                            if ($_.name) { ($_.name -split '\.')[-1] }
                        }
                    )
                    foreach ($field in $standard.Value.PSObject.Properties.Name) {
                        if ($field -notin $allowedFields) {
                            $errors.Add("Unknown field '$field' for current CIPP standard $($standard.Name).")
                        }
                    }

                    foreach ($component in @($catalogById[$standard.Name].addedComponent)) {
                        if (-not $component.name) { continue }
                        $fieldName = ($component.name -split '\.')[-1]
                        $configuredProperty = $standard.Value.PSObject.Properties[$fieldName]
                        if ($component.required -eq $true -and $null -eq $configuredProperty) {
                            $errors.Add("Required field '$fieldName' is missing for current CIPP standard $($standard.Name).")
                            continue
                        }
                        $optionItems = @($component.options | Where-Object { $null -ne $_ })
                        if ($null -eq $configuredProperty -or $optionItems.Count -eq 0) { continue }

                        $configuredValue = $configuredProperty.Value
                        if ($configuredValue.PSObject.Properties.Name -contains 'value') {
                            $configuredValue = $configuredValue.value
                        }
                        $validOptionValues = @($optionItems.value | ForEach-Object { [string]$_ })
                        foreach ($value in @($configuredValue)) {
                            if ([string]$value -notin $validOptionValues) {
                                $errors.Add("Invalid current CIPP option '$value' for $($standard.Name).$fieldName.")
                            }
                        }
                    }
                }
            }
        }
        catch {
            $errors.Add("Unable to validate against CIPP catalog: $($_.Exception.Message)")
        }
    }
}

if ($errors.Count -gt 0) {
    $errors | ForEach-Object { Write-Error $_ }
    exit 1
}

$uniqueRegularControls = @($regularIds | Sort-Object -Unique).Count
$catalogMessage = if ($CippStandardsCatalogPath) { ', including current CIPP catalog identifiers and fields' } else { '' }
Write-Output "PASS: 4 templates, $uniqueRegularControls unique tier controls, one $($drift.StandardCount)-control report-only drift template, safe unassigned imports, and no cross-tier ownership overlap$catalogMessage."

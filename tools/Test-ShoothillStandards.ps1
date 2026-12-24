#Requires -Version 7.0

[CmdletBinding()]
param(
    [string]$RepositoryRoot = (Split-Path -Parent $PSScriptRoot),
    [string]$CippStandardsCatalogPath
)

$ErrorActionPreference = 'Stop'
$RepositoryRoot = (Resolve-Path -LiteralPath $RepositoryRoot).Path
$templateRoot = Join-Path $RepositoryRoot 'StandardsTemplateV2'
$errors = [System.Collections.Generic.List[string]]::new()
$templates = @()

if (-not (Test-Path -LiteralPath $templateRoot -PathType Container)) {
    Write-Error "Missing template directory: $templateRoot"
    exit 1
}

$files = @(Get-ChildItem -LiteralPath $templateRoot -Filter '*.json' -File)
if ($files.Count -ne 10) {
    $errors.Add("Expected 10 StandardsTemplateV2 JSON files but found $($files.Count).")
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
    if ($inner.runManually -isnot [bool] -or -not $inner.runManually) {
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
    'SHOOTHILL | Core | M365 Foundation'                        = 37
    'SHOOTHILL | Business Premium | Security'                   = 23
    'SHOOTHILL | Enhanced | Review Required'                    = 20
    'SHOOTHILL | Drift | Managed Tenant'                        = 39
    'SHOOTHILL | Report Only | Core | M365 Foundation'          = 37
    'SHOOTHILL | Report Only | Business Premium | Security'     = 23
    'SHOOTHILL | Report Only | Enhanced | Review Required'      = 20
    'SHOOTHILL | Report Only | Drift | Managed Tenant'          = 39
    'SHOOTHILL | Education A1-A3 | Security'                     = 14
    'SHOOTHILL | Report Only | Education A1-A3 | Security'       = 14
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
if ($driftTemplates.Count -ne 2) {
    $errors.Add("Expected two drift templates, one per suite, but found $($driftTemplates.Count).")
}

$regularTemplates = @($templates | Where-Object { $_.Inner.type -ne 'drift' })
if ($regularTemplates.Count -ne 8) {
    $errors.Add("Expected eight regular standards templates but found $($regularTemplates.Count).")
}

$core = $templates | Where-Object { $_.Inner.templateName -eq 'SHOOTHILL | Core | M365 Foundation' }
$business = $templates | Where-Object { $_.Inner.templateName -eq 'SHOOTHILL | Business Premium | Security' }
$enhanced = $templates | Where-Object { $_.Inner.templateName -eq 'SHOOTHILL | Enhanced | Review Required' }
$drift = $templates | Where-Object { $_.Inner.templateName -eq 'SHOOTHILL | Drift | Managed Tenant' }
$reportCore = $templates | Where-Object { $_.Inner.templateName -eq 'SHOOTHILL | Report Only | Core | M365 Foundation' }
$reportBusiness = $templates | Where-Object { $_.Inner.templateName -eq 'SHOOTHILL | Report Only | Business Premium | Security' }
$reportEnhanced = $templates | Where-Object { $_.Inner.templateName -eq 'SHOOTHILL | Report Only | Enhanced | Review Required' }
$reportDrift = $templates | Where-Object { $_.Inner.templateName -eq 'SHOOTHILL | Report Only | Drift | Managed Tenant' }
$education = $templates | Where-Object { $_.Inner.templateName -eq 'SHOOTHILL | Education A1-A3 | Security' }
$reportEducation = $templates | Where-Object { $_.Inner.templateName -eq 'SHOOTHILL | Report Only | Education A1-A3 | Security' }

# Standards CIPP cannot remediate (catalog disabledFeatures.remediate). A Remediate
# action on these does nothing at all, so enforcement templates carry them as Report.
$remediationUnavailable = @('AddDMARCToMOERA')
foreach ($template in @($core, $business, $education)) {
    foreach ($standard in $template.Inner.standards.PSObject.Properties) {
        $expectedAction = if ($standard.Name -in $remediationUnavailable) { 'Report' } else { 'Remediate' }
        if ($standard.Value.action[0].value -ne $expectedAction) {
            $errors.Add("Enforcement template standard is not $($expectedAction): $($template.Inner.templateName) / $($standard.Name)")
        }
    }
}

# Dropdown settings several CIPP standards read only through `.value`. Stored as a bare
# string they are ignored and CIPP applies its own default instead (organisation-wide
# sharing links, block instead of limited web access, and a failed OWA check).
$pinnedOptions = @(
    @{ Template = $core;     Standard = 'DefaultSharingLink';        Field = 'SharingLinkType';         Value = 'Direct' },
    @{ Template = $core;     Standard = 'AddDMARCToMOERA';           Field = 'RecordValue';             Value = 'v=DMARC1; p=reject;' },
    @{ Template = $business; Standard = 'intuneRequireMFA';          Field = 'state';                   Value = 'required' },
    @{ Template = $enhanced; Standard = 'unmanagedSync';             Field = 'state';                   Value = '1' },
    @{ Template = $enhanced; Standard = 'OWAAttachmentRestrictions'; Field = 'ConditionalAccessPolicy'; Value = 'ReadOnly' }
)
foreach ($pin in $pinnedOptions) {
    $setting = $pin.Template.Inner.standards.($pin.Standard).($pin.Field)
    if ($null -eq $setting -or $setting -is [string] -or
        @($setting.PSObject.Properties.Name) -notcontains 'value' -or
        @($setting.PSObject.Properties.Name) -notcontains 'label' -or
        [string]$setting.value -ne $pin.Value) {
        $errors.Add("$($pin.Standard).$($pin.Field) must be stored as { label, value } with value '$($pin.Value)'.")
    }
}
foreach ($standard in $enhanced.Inner.standards.PSObject.Properties) {
    if ($standard.Value.action[0].value -ne 'Report') {
        $errors.Add("Enhanced standard must remain Report-only: $($standard.Name)")
    }
}
foreach ($template in @($reportCore, $reportBusiness, $reportEnhanced, $reportDrift, $reportEducation)) {
    foreach ($standard in $template.Inner.standards.PSObject.Properties) {
        if ($standard.Value.action[0].value -ne 'Report') {
            $errors.Add("Report-only template standard is not Report: $($template.Inner.templateName) / $($standard.Name)")
        }
    }
}

foreach ($pair in @(
    @($core, $reportCore),
    @($business, $reportBusiness),
    @($enhanced, $reportEnhanced),
    @($drift, $reportDrift),
    @($education, $reportEducation)
)) {
    $sourceIds = @($pair[0].StandardIds | Sort-Object)
    $reportIds = @($pair[1].StandardIds | Sort-Object)
    if (Compare-Object -ReferenceObject $sourceIds -DifferenceObject $reportIds) {
        $errors.Add("Report-only template does not match its remediation source: $($pair[0].Inner.templateName)")
        continue
    }

    foreach ($standardId in $sourceIds) {
        $sourceSettings = [ordered]@{}
        $reportSettings = [ordered]@{}
        foreach ($property in $pair[0].Inner.standards.$standardId.PSObject.Properties) {
            if ($property.Name -ne 'action') {
                $sourceSettings[$property.Name] = $property.Value
            }
        }
        foreach ($property in $pair[1].Inner.standards.$standardId.PSObject.Properties) {
            if ($property.Name -ne 'action') {
                $reportSettings[$property.Name] = $property.Value
            }
        }
        if (($sourceSettings | ConvertTo-Json -Depth 100 -Compress) -ne ($reportSettings | ConvertTo-Json -Depth 100 -Compress)) {
            $errors.Add("Report-only settings do not match the remediation source: $($pair[0].Inner.templateName) / $standardId")
        }
    }
}

if ($business.StandardIds -contains 'AtpPolicyForO365') {
    $errors.Add('Safe Documents must not appear in the Business Premium template.')
}
if ($enhanced.StandardIds -notcontains 'AtpPolicyForO365') {
    $errors.Add('Safe Documents should remain isolated in the Enhanced review template.')
}

$educationExcluded = @(
    'DisableResourceMailbox',
    'intuneRequireMFA', 'intuneDeviceReg', 'IntuneComplianceSettings', 'intuneDeviceRegLocalAdmins',
    'AntiPhishPolicy', 'SafeAttachmentPolicy', 'SafeLinksPolicy',
    'SafeSendersDisable', 'DisableQRCodePin'
)
foreach ($id in $education.StandardIds) {
    if ($business.StandardIds -notcontains $id) {
        $errors.Add("Education A1-A3 contains a control not owned by the Business Premium security layer: $id")
    }
}
foreach ($id in $educationExcluded) {
    if ($education.StandardIds -contains $id) {
        $errors.Add("Education A1-A3 contains a deliberately excluded control: $id")
    }
}

$regularIds = @($core.StandardIds + $business.StandardIds + $enhanced.StandardIds)
foreach ($duplicate in $regularIds | Group-Object | Where-Object Count -gt 1) {
    $errors.Add("A standard is owned by multiple regular Shoothill tiers: $($duplicate.Name)")
}

foreach ($driftTemplate in @($drift, $reportDrift)) {
    foreach ($id in $business.StandardIds) {
        if ($driftTemplate.StandardIds -notcontains $id) {
            $errors.Add("Business Premium standard is missing from $($driftTemplate.Inner.templateName): $id")
        }
    }
}

$expectedDriftCore = @(
    'AuditLog', 'FormsPhishingProtection', 'DisableGuestDirectory', 'laps',
    'PasswordExpireDisabled', 'EnableFIDO2',
    'DisableTenantCreation', 'DisableAppCreation', 'AuthMethodsSettings',
    'EnableMailboxAuditing', 'SpoofWarn', 'AddDKIM', 'AddDMARCToMOERA',
    'TeamsZAP', 'SPDisallowInfectedFiles', 'DefaultSharingLink'
)
foreach ($driftTemplate in @($drift, $reportDrift)) {
    foreach ($id in $expectedDriftCore) {
        if ($driftTemplate.StandardIds -notcontains $id) {
            $errors.Add("Required Core standard is missing from $($driftTemplate.Inner.templateName): $id")
        }
    }
}

foreach ($template in $templates) {
    if ($template.StandardIds -contains 'Disablex509Certificate') {
        $errors.Add("Disablex509Certificate must not appear in $($template.Inner.templateName); it conflicts with the Shoothill Conditional Access baseline's certificate-based-authentication option for admins.")
    }
    if ($template.StandardIds -contains 'SafeSendersDisable') {
        $errors.Add("SafeSendersDisable must not appear in $($template.Inner.templateName); remediation clears every mailbox's Safe Senders list with no export or undo, and its report result is always compliant.")
    }
    if ($template.StandardIds -contains 'DisableSecurityGroupUsers') {
        $errors.Add("DisableSecurityGroupUsers must not appear in $($template.Inner.templateName); CIPP's own catalog documents that it also breaks Teams self-service creation.")
    }
    if ($template.StandardIds -contains 'OutBoundSpamAlert') {
        $errors.Add("OutBoundSpamAlert must not be added without a real monitored notification mailbox.")
    }
}

$authMethods = $core.Inner.standards.AuthenticationMethods
if ($authMethods.MicrosoftAuthenticatorEnabled.value -ne $true -or
    $authMethods.MicrosoftAuthenticatorSoftwareOath -ne $true -or
    @($authMethods.PSObject.Properties.Name | Where-Object { $_ -notin @('action', 'MicrosoftAuthenticatorEnabled', 'MicrosoftAuthenticatorSoftwareOath') }).Count -gt 0) {
    $errors.Add('AuthenticationMethods must remain limited to the non-overlapping Microsoft Authenticator check.')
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

                    if ($catalogById[$standard.Name].disabledFeatures.remediate -eq $true -and
                        @($standard.Value.action.value) -contains 'Remediate') {
                        $errors.Add("CIPP cannot remediate $($standard.Name); $($template.Inner.templateName) must use Report for it.")
                    }
                    if ($catalogById[$standard.Name].disabledFeatures.remediate -eq $true -and $standard.Name -notin $remediationUnavailable) {
                        $errors.Add("$($standard.Name) has remediation disabled in the CIPP catalog but is missing from the remediationUnavailable list.")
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
                        # CIPP's editor saves a single-choice autoComplete as { label, value } and
                        # several standards read only `.value`, so a bare value is a defect.
                        if ($component.type -eq 'autoComplete' -and $component.multiple -ne $true) {
                            $shape = @($configuredValue.PSObject.Properties.Name)
                            if ($configuredValue -is [string] -or $configuredValue -is [bool] -or
                                $shape -notcontains 'value' -or $shape -notcontains 'label') {
                                $errors.Add("$($standard.Name).$fieldName in $($template.Inner.templateName) must be stored as { label, value }, the shape CIPP's editor saves; some standards ignore a bare value.")
                                continue
                            }
                        }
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
    # Write-Error would stop at the first message under ErrorActionPreference = Stop.
    foreach ($message in $errors) {
        [Console]::Error.WriteLine("ERROR: $message")
    }
    [Console]::Error.WriteLine("FAIL: $($errors.Count) error(s).")
    exit 1
}

$uniqueRegularControls = @($regularIds | Sort-Object -Unique).Count
$catalogMessage = if ($CippStandardsCatalogPath) { ', including current CIPP catalog identifiers and fields' } else { '' }
Write-Output "PASS: 10 templates, $uniqueRegularControls unique tier controls, matching report-only copies of five originals, a 14-control Education A1-A3 alternative, two $($drift.StandardCount)-control report-only drift templates with auto-remediation disabled, safe unassigned imports, and no cross-tier ownership overlap$catalogMessage."

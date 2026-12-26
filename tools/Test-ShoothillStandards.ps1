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
    # Drift templates and report-only copies are no longer shipped: CIPP Baselines
    # reports first and fixes only where automatic fixing is switched on.
    if ($inner.type -eq 'drift') {
        $errors.Add("Drift templates are not shipped: $($file.Name).")
    }

    foreach ($standard in $inner.standards.PSObject.Properties) {
        $actions = @($standard.Value.action)
        if ($actions.Count -ne 1 -or $actions[0].value -notin @('Report', 'Remediate') -or $actions[0].label -ne $actions[0].value) {
            $errors.Add("Invalid action for $($standard.Name) in $($file.Name).")
        }
        if ($standard.Value.PSObject.Properties.Name -contains 'autoRemediate') {
            $errors.Add("Standard $($standard.Name) in $($file.Name) unexpectedly contains autoRemediate.")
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
    'Shoothill - Core'             = 43
    'Shoothill - Business Premium' = 25
    'Shoothill - Enhanced'         = 24
    'Shoothill - Education'        = 13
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

foreach ($template in $templates) {
    if ($template.Inner.templateName -notin $expected.Keys) {
        $errors.Add("Unexpected template: $($template.Inner.templateName) ($($template.File)).")
    }
}

$core = $templates | Where-Object { $_.Inner.templateName -eq 'Shoothill - Core' }
$business = $templates | Where-Object { $_.Inner.templateName -eq 'Shoothill - Business Premium' }
$enhanced = $templates | Where-Object { $_.Inner.templateName -eq 'Shoothill - Enhanced' }
$education = $templates | Where-Object { $_.Inner.templateName -eq 'Shoothill - Education' }

# Standards CIPP cannot remediate (catalog disabledFeatures.remediate). Remediate could
# only ever report on these, so enforcement templates carry them as Report.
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
    @{ Template = $enhanced; Standard = 'OWAAttachmentRestrictions'; Field = 'ConditionalAccessPolicy'; Value = 'ReadOnly' },
    @{ Template = $core;     Standard = 'AdminSSPR';                 Field = 'state';                   Value = 'disabled' },
    @{ Template = $core;     Standard = 'TeamsGlobalMeetingPolicy';  Field = 'AutoAdmittedUsers';       Value = 'EveryoneInCompanyExcludingGuests' },
    @{ Template = $core;     Standard = 'TeamsGlobalMeetingPolicy';  Field = 'DesignatedPresenterRoleMode'; Value = 'EveryoneUserOverride' },
    @{ Template = $core;     Standard = 'TeamsGlobalMeetingPolicy';  Field = 'MeetingChatEnabledType';  Value = 'Enabled' }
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
if ($business.StandardIds -contains 'AtpPolicyForO365') {
    $errors.Add('Safe Documents must not appear in the Business Premium template.')
}
if ($enhanced.StandardIds -notcontains 'AtpPolicyForO365') {
    $errors.Add('Safe Documents should remain isolated in the Enhanced review template.')
}

$educationExcluded = @(
    'DisableResourceMailbox',
    'intuneRequireMFA', 'intuneDeviceReg', 'IntuneComplianceSettings', 'intuneDeviceRegLocalAdmins',
    'intuneDeviceRetirementDays', 'DeployCheckChromeExtension', 'CustomBannedPasswordList',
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

# CIPP rewrites the whole Global meeting policy and treats an absent switch as OFF, so
# every switch has to be present as a real true/false. The two "keep the tenant's value"
# options must stay absent: present, they would switch recording or external chat off.
$meeting = $core.Inner.standards.TeamsGlobalMeetingPolicy
$meetingSwitches = [ordered]@{
    AllowAnonymousUsersToJoinMeeting           = $true
    AllowAnonymousUsersToStartMeeting          = $false
    AllowPSTNUsersToBypassLobby                = $false
    AllowParticipantGiveRequestControl         = $true
    AllowExternalParticipantGiveRequestControl = $false
}
foreach ($switch in $meetingSwitches.Keys) {
    $property = $meeting.PSObject.Properties[$switch]
    if ($null -eq $property -or $property.Value -isnot [bool] -or $property.Value -ne $meetingSwitches[$switch]) {
        $errors.Add("TeamsGlobalMeetingPolicy.$switch must be set explicitly to $($meetingSwitches[$switch]); CIPP treats an absent switch as off.")
    }
}
foreach ($unmanaged in @('AllowExternalNonTrustedMeetingChat', 'AllowCloudRecording')) {
    if ($meeting.PSObject.Properties.Name -contains $unmanaged) {
        $errors.Add("TeamsGlobalMeetingPolicy.$unmanaged must stay absent so CIPP keeps the tenant's current value.")
    }
}

foreach ($provider in @('AllowGoogleDrive', 'AllowShareFile', 'AllowBox', 'AllowDropBox', 'AllowEgnyte')) {
    $value = $core.Inner.standards.TeamsExternalFileSharing.PSObject.Properties[$provider]
    if ($null -eq $value -or $value.Value -isnot [bool] -or $value.Value) {
        $errors.Add("TeamsExternalFileSharing.$provider must be set explicitly to false.")
    }
}
foreach ($check in @('FileTypeCheck', 'UrlReputationCheck')) {
    if ($core.Inner.standards.TeamsChatProtection.$check -isnot [bool] -or -not $core.Inner.standards.TeamsChatProtection.$check) {
        $errors.Add("TeamsChatProtection.$check must be true.")
    }
}

# CIPP's code and catalog disagree on the default of two of these switches when absent,
# so all of them must be present. Anything tenant-specific stays out of the template.
$extension = $business.Inner.standards.DeployCheckChromeExtension
$extensionSwitches = [ordered]@{
    showNotifications      = $true
    enableValidPageBadge   = $false
    enablePageBlocking     = $true
    forceToolbarPin        = $false
    enableCippReporting    = $true
    enableDebugLogging     = $false
    enableGenericWebhook   = $false
    domainSquattingEnabled = $true
}
foreach ($switch in $extensionSwitches.Keys) {
    $property = $extension.PSObject.Properties[$switch]
    if ($null -eq $property -or $property.Value -isnot [bool] -or $property.Value -ne $extensionSwitches[$switch]) {
        $errors.Add("DeployCheckChromeExtension.$switch must be set explicitly to $($extensionSwitches[$switch]).")
    }
}
if ($extension.AssignTo -ne 'AllDevices') {
    $errors.Add('DeployCheckChromeExtension.AssignTo must be AllDevices: CIPP recreates the app when its settings change and only re-applies an assignment it made itself.')
}
foreach ($tenantField in @('customGroup', 'customRulesUrl', 'webhookUrl', 'webhookEvents', 'urlAllowlist', 'protectedDomains',
        'companyName', 'productName', 'supportEmail', 'supportUrl', 'privacyPolicyUrl', 'aboutUrl', 'primaryColor', 'logoUrl')) {
    if ($extension.PSObject.Properties.Name -contains $tenantField) {
        $errors.Add("DeployCheckChromeExtension.$tenantField is tenant data and must not be in the template.")
    }
}

# Entra accepts banned words of 4 to 16 characters and CIPP silently drops the rest.
$bannedWords = @("$($business.Inner.standards.CustomBannedPasswordList.BannedWords)" -split '[,;\r\n]+' | Where-Object { $_ })
if ($bannedWords.Count -lt 1 -or $bannedWords.Count -gt 1000) {
    $errors.Add("CustomBannedPasswordList must hold between 1 and 1000 words but has $($bannedWords.Count).")
}
foreach ($word in $bannedWords) {
    if ($word -cnotmatch '^[a-z]{4,16}$') {
        $errors.Add("CustomBannedPasswordList word '$word' must be 4 to 16 lower-case letters.")
    }
}
foreach ($duplicate in $bannedWords | Group-Object | Where-Object Count -gt 1) {
    $errors.Add("CustomBannedPasswordList repeats the word '$($duplicate.Name)'.")
}

$retirementDays = $business.Inner.standards.intuneDeviceRetirementDays.days
if ($retirementDays -isnot [int] -and $retirementDays -isnot [long] -or $retirementDays -lt 30 -or $retirementDays -gt 270) {
    $errors.Add("intuneDeviceRetirementDays.days must be a number from 30 to 270, the range Intune accepts.")
}

# These block sign-in on accounts when fixed and take no exclusions in a template, so
# they may only ever ship in the report-only Enhanced template, with deletion off.
foreach ($accountControl in @('DisableGuests', 'DisableInactiveUsers')) {
    foreach ($template in @($core, $business, $education)) {
        if ($template.StandardIds -contains $accountControl) {
            $errors.Add("$accountControl must not appear in $($template.Inner.templateName); it blocks sign-in on accounts and belongs in the report-only Enhanced template.")
        }
    }
    if ($enhanced.StandardIds -notcontains $accountControl) {
        $errors.Add("$accountControl should be in the Enhanced template.")
    }
}
$guests = $enhanced.Inner.standards.DisableGuests
if ($guests.deleteGraceDays -ne 0 -or $guests.IncludeNeverSignedIn -isnot [bool] -or $guests.IncludeNeverSignedIn -or $guests.days -lt 90) {
    $errors.Add('DisableGuests must keep deletion off (deleteGraceDays 0), leave never-signed-in guests alone and use at least 90 days.')
}
if ($enhanced.Inner.standards.DisableInactiveUsers.days -lt 180) {
    $errors.Add('DisableInactiveUsers must use at least 180 days.')
}
$channelEmail = $enhanced.Inner.standards.TeamsEmailIntegration.PSObject.Properties['AllowEmailIntoChannel']
if ($null -eq $channelEmail -or $channelEmail.Value -isnot [bool] -or $channelEmail.Value) {
    $errors.Add('TeamsEmailIntegration.AllowEmailIntoChannel must be set explicitly to false.')
}

# CIPP imports every JSON file in the repository, whatever folder it is in. Only these
# folders may hold any: the standards templates checked here, and the folders that each
# have their own file-by-file check.
$otherTemplateFolders = [ordered]@{
    TransportTemplate = 'tools/Test-TransportTemplates.ps1'
    JITAdminTemplate  = 'tools/Test-JitTemplates.ps1'
    JITRoleTemplate   = 'tools/Test-JitTemplates.ps1'
    SensitivityLabelTemplate          = 'tools/Test-PurviewTemplates.ps1'
    DlpCompliancePolicyTemplate       = 'tools/Test-PurviewTemplates.ps1'
    RetentionCompliancePolicyTemplate = 'tools/Test-PurviewTemplates.ps1'
    BaselineTemplate                  = 'tools/Test-ShoothillBaselines.ps1'
}
$repositoryPath = (Resolve-Path -LiteralPath $RepositoryRoot).Path
$importedFolders = @((Resolve-Path -LiteralPath $templateRoot).Path) + @($otherTemplateFolders.Keys | ForEach-Object { Join-Path $repositoryPath $_ })
# CIPP takes any path that ends in .json, in any letter case and in any folder, hidden
# folders included. Git's own folder is not part of the repository's files.
$gitFolder = Join-Path $repositoryPath '.git'
$allJson = @(Get-ChildItem -LiteralPath $RepositoryRoot -File -Recurse -Force |
        Where-Object { $_.Name -match '\.json$' -and $_.FullName -ne $gitFolder -and -not $_.FullName.StartsWith($gitFolder + [System.IO.Path]::DirectorySeparatorChar) })
foreach ($json in $allJson) {
    if ($json.Name -cnotmatch '\.json$') {
        # The folders' own checks list files by the lower-case ending and would not see it.
        $errors.Add("JSON file whose name does not end in lower-case .json would still be picked up by the CIPP repository importer: $($json.FullName)")
    }
    elseif ($json.Directory.FullName -notin $importedFolders) {
        $errors.Add("JSON outside StandardsTemplateV2, $($otherTemplateFolders.Keys -join ', ') would be picked up by the CIPP repository importer: $($json.FullName)")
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
                        'action'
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
                    # The classic editor offers no Report action for these, so a template
                    # carrying one as Report holds an action CIPP itself would never save.
                    if ($catalogById[$standard.Name].disabledFeatures.report -eq $true -and
                        @($standard.Value.action.value) -contains 'Report') {
                        $errors.Add("CIPP's classic catalog cannot report on $($standard.Name); $($template.Inner.templateName) must use Remediate for it.")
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
Write-Output "PASS: 4 templates, $uniqueRegularControls unique tier controls, a 13-control Education A1-A3 alternative, safe unassigned manual-run imports, no drift or report-only copies, and no cross-tier ownership overlap$catalogMessage."

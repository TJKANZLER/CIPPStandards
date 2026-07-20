[CmdletBinding()]
param(
    [string]$RepositoryRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'
$templateRoot = Join-Path $RepositoryRoot 'StandardsTemplateV2'
New-Item -ItemType Directory -Path $templateRoot -Force | Out-Null

function New-StandardEntry {
    param(
        [Parameter(Mandatory)][ValidateSet('Report', 'Remediate')][string]$Action,
        [Parameter(Mandatory)][System.Collections.IDictionary]$Settings,
        [switch]$Drift
    )

    $entry = [ordered]@{
        action = @([ordered]@{ label = $Action; value = $Action })
    }
    foreach ($key in $Settings.Keys) {
        $entry[$key] = $Settings[$key]
    }
    if ($Drift) {
        $entry.autoRemediate = $false
    }
    return $entry
}

function New-StandardsMap {
    param(
        [Parameter(Mandatory)][string[]]$Names,
        [Parameter(Mandatory)][ValidateSet('Report', 'Remediate')][string]$Action,
        [switch]$Drift
    )

    $map = [ordered]@{}
    foreach ($name in $Names) {
        if (-not $definitions.Contains($name)) {
            throw "No settings definition exists for standard '$name'."
        }
        $map[$name] = New-StandardEntry -Action $Action -Settings $definitions[$name] -Drift:$Drift
    }
    return $map
}

function Write-StandardsTemplate {
    param(
        [Parameter(Mandatory)][string]$Guid,
        [Parameter(Mandatory)][string]$FileName,
        [Parameter(Mandatory)][string]$TemplateName,
        [Parameter(Mandatory)][string]$Description,
        [Parameter(Mandatory)][System.Collections.IDictionary]$Standards,
        [switch]$Drift
    )

    $inner = [ordered]@{
        tenantFilter    = @([ordered]@{ label = 'Template Tenant'; value = 'Template Tenant' })
        excludedTenants = @()
        description     = $Description
        templateName    = $TemplateName
        standards       = $Standards
        runManually     = $true
        GUID            = $Guid
        createdAt       = '2026-07-20T00:00:00.000Z'
        updatedBy       = 'Shoothill Standards'
        updatedAt       = '2026-07-20T00:00:00.000Z'
    }
    if ($Drift) {
        $inner.type = 'drift'
    }

    $outer = [ordered]@{
        PartitionKey = 'StandardsTemplateV2'
        RowKey       = $Guid
        GUID         = $Guid
        JSON         = ($inner | ConvertTo-Json -Depth 100 -Compress)
    }

    $path = Join-Path $templateRoot $FileName
    $outer | ConvertTo-Json -Depth 100 | Set-Content -LiteralPath $path -Encoding utf8
}

# Values are pinned to the field names and option values in CIPP's current
# Config/standards.json catalog. Empty maps represent standards without inputs.
$definitions = [ordered]@{
    AuditLog                              = [ordered]@{}
    FormsPhishingProtection              = [ordered]@{}
    AnonReportDisable                     = [ordered]@{}
    DisableGuestDirectory                = [ordered]@{}
    laps                                  = [ordered]@{}
    PasswordExpireDisabled               = [ordered]@{}
    EnableFIDO2                           = [ordered]@{}
    TAP                                   = [ordered]@{ config = 'true' }
    PWdisplayAppInformationRequiredState  = [ordered]@{}
    DisableTenantCreation                 = [ordered]@{}
    DisableAppCreation                    = [ordered]@{}
    AuthMethodsSettings                   = [ordered]@{
        ReportSuspiciousActivity = 'enabled'
        SystemCredential         = 'enabled'
    }
    EnableMailboxAuditing                 = [ordered]@{}
    EnableMailTips                        = [ordered]@{ MailTipsLargeAudienceThreshold = 25 }
    SpoofWarn                             = [ordered]@{ state = 'enabled'; AllowListAdd = @() }
    AddDKIM                               = [ordered]@{}
    RotateDKIM                            = [ordered]@{}
    AddDMARCToMOERA                       = [ordered]@{ RecordValue = 'v=DMARC1; p=reject;' }
    DisableTNEF                           = [ordered]@{}
    GlobalQuarantineNotifications         = [ordered]@{ NotificationInterval = '1.00:00:00' }
    TeamsZAP                              = [ordered]@{}
    TeamsMeetingVerification              = [ordered]@{ CaptchaVerificationForMeetingJoin = 'AnonymousUsersAndUntrustedOrganizations' }
    TeamsGuestAccess                      = [ordered]@{ AllowGuestUser = $true }
    SPDisallowInfectedFiles               = [ordered]@{}
    SPAzureB2B                            = [ordered]@{}
    DefaultSharingLink                    = [ordered]@{ SharingLinkType = 'Direct' }
    DisableAdditionalStorageProviders     = [ordered]@{}

    DisableBasicAuthSMTP                  = [ordered]@{}
    OauthConsent                          = [ordered]@{ AllowedApps = '' }
    EXODisableAutoForwarding              = [ordered]@{}
    SafeSendersDisable                    = [ordered]@{}
    DisableSharedMailbox                  = [ordered]@{}
    DisableResourceMailbox                = [ordered]@{}
    DisableSharePointLegacyAuth           = [ordered]@{}
    SPExternalUserExpiration              = [ordered]@{ Days = 60 }
    SPEmailAttestation                    = [ordered]@{ Days = 15 }
    intuneRequireMFA                      = [ordered]@{}
    intuneDeviceReg                       = [ordered]@{ max = 20 }
    IntuneComplianceSettings              = [ordered]@{ secureByDefault = 'true'; deviceComplianceCheckinThresholdDays = 30 }
    AntiPhishPolicy                       = [ordered]@{
        name                                = 'Shoothill Default Anti-Phishing Policy'
        PhishThresholdLevel                 = 2
        EnableFirstContactSafetyTips        = $true
        EnableSimilarUsersSafetyTips        = $true
        EnableSimilarDomainsSafetyTips      = $true
        EnableUnusualCharactersSafetyTips   = $true
        AuthenticationFailAction            = 'Quarantine'
        SpoofQuarantineTag                   = 'AdminOnlyAccessPolicy'
        TargetedUserProtectionAction         = 'Quarantine'
        TargetedUserQuarantineTag            = 'AdminOnlyAccessPolicy'
        TargetedDomainProtectionAction       = 'Quarantine'
        TargetedDomainQuarantineTag          = 'AdminOnlyAccessPolicy'
        MailboxIntelligenceProtectionAction  = 'Quarantine'
        MailboxIntelligenceQuarantineTag     = 'AdminOnlyAccessPolicy'
    }
    SafeAttachmentPolicy                  = [ordered]@{
        name                 = 'Shoothill Default Safe Attachments Policy'
        SafeAttachmentAction = 'DynamicDelivery'
        QuarantineTag        = 'AdminOnlyAccessPolicy'
        Redirect             = $false
    }
    SafeLinksPolicy                        = [ordered]@{
        name                       = 'Shoothill Default Safe Links Policy'
        AllowClickThrough          = $false
        DisableUrlRewrite          = $false
        EnableOrganizationBranding = $true
        DoNotRewriteUrls           = @()
    }
    AtpPolicyForO365                      = [ordered]@{ AllowSafeDocsOpen = $false }
    MalwareFilterPolicy                  = [ordered]@{
        name                                   = 'Shoothill Default Malware Policy'
        FileTypeAction                         = 'Quarantine'
        QuarantineTag                          = 'AdminOnlyAccessPolicy'
        EnableInternalSenderAdminNotifications = $false
        EnableExternalSenderAdminNotifications = $false
    }
    EmptyFilterIPAllowList                = [ordered]@{}
    RestrictThirdPartyStorageServices     = [ordered]@{}

    SmartLockout                         = [ordered]@{
        LockoutDurationInSeconds             = 60
        LockoutThreshold                     = 10
        EnableBannedPasswordCheckOnPremises  = $false
        BannedPasswordCheckOnPremisesMode    = 'Audit'
    }
    ActivityBasedTimeout                  = [ordered]@{ timeout = '12:00:00' }
    DisableOutlookAddins                  = [ordered]@{}
    EnforcePrivateGroups                  = [ordered]@{ ExcludedGroupNames = @() }
    DisableSMS                            = [ordered]@{}
    DisableVoice                          = [ordered]@{}
    DisableEmail                          = [ordered]@{}
    DisableReshare                        = [ordered]@{}
    sharingCapability                    = [ordered]@{ Level = 'externalUserSharingOnly' }
    unmanagedSync                        = [ordered]@{ state = '1' }
    DefaultPlatformRestrictions          = [ordered]@{
        platformAndroidForWorkBlocked = $false
        personalAndroidForWorkBlocked = $true
        platformAndroidBlocked        = $false
        personalAndroidBlocked        = $true
        platformiOSBlocked            = $false
        personaliOSBlocked            = $true
        platformMacOSBlocked          = $false
        personalMacOSBlocked          = $true
        platformWindowsBlocked        = $false
        personalWindowsBlocked        = $true
    }
    StaleEntraDevices                    = [ordered]@{ deviceAgeThreshold = 90; deviceDeleteThreshold = 0 }

    SPDisableCustomScripts               = [ordered]@{}
    DisableExchangeOnlinePowerShell      = [ordered]@{}
    DisableUserSiteCreate                = [ordered]@{}

    intuneDeviceRegLocalAdmins           = [ordered]@{ disableRegisteringUsers = $true; enableGlobalAdmins = $true }
    DisableSelfServiceLicenses           = [ordered]@{ Exclusions = ''; DisableTrials = $true }
    GuestInvite                          = [ordered]@{ allowInvitesFrom = 'adminsGuestInvitersAndAllMembers' }
    DisableQRCodePin                     = [ordered]@{}

    EXODirectSend                        = [ordered]@{ state = 'disabled' }
    DefenderCompliancePolicy             = [ordered]@{ ConnectWindows = $true; windowsDeviceBlockedOnMissingPartnerData = $true }
    DisableEWS                           = [ordered]@{}
    intuneRestrictUserDeviceJoin         = [ordered]@{ disableUserDeviceJoin = $true }
    intuneRestrictUserDeviceRegistration = [ordered]@{ disableUserDeviceRegistration = $true }
}

$coreNames = @(
    'AuditLog', 'FormsPhishingProtection', 'AnonReportDisable', 'DisableGuestDirectory',
    'laps', 'PasswordExpireDisabled', 'EnableFIDO2', 'TAP',
    'PWdisplayAppInformationRequiredState', 'DisableTenantCreation', 'DisableAppCreation',
    'AuthMethodsSettings', 'EnableMailboxAuditing', 'EnableMailTips', 'SpoofWarn',
    'AddDKIM', 'RotateDKIM', 'AddDMARCToMOERA', 'DisableTNEF',
    'GlobalQuarantineNotifications', 'TeamsZAP', 'TeamsMeetingVerification',
    'TeamsGuestAccess', 'SPDisallowInfectedFiles', 'SPAzureB2B', 'DefaultSharingLink',
    'DisableAdditionalStorageProviders', 'SPDisableCustomScripts', 'DisableExchangeOnlinePowerShell',
    'DisableUserSiteCreate'
)

$businessPremiumNames = @(
    'DisableBasicAuthSMTP', 'OauthConsent', 'EXODisableAutoForwarding', 'SafeSendersDisable',
    'DisableSharedMailbox', 'DisableResourceMailbox', 'DisableSharePointLegacyAuth',
    'SPExternalUserExpiration', 'SPEmailAttestation', 'intuneRequireMFA', 'intuneDeviceReg',
    'IntuneComplianceSettings', 'AntiPhishPolicy', 'SafeAttachmentPolicy', 'SafeLinksPolicy',
    'MalwareFilterPolicy', 'EmptyFilterIPAllowList',
    'RestrictThirdPartyStorageServices', 'intuneDeviceRegLocalAdmins', 'DisableSelfServiceLicenses',
    'GuestInvite', 'DisableQRCodePin'
)

$enhancedNames = @(
    'SmartLockout', 'ActivityBasedTimeout', 'DisableOutlookAddins', 'EnforcePrivateGroups',
    'DisableSMS', 'DisableVoice', 'DisableEmail', 'DisableReshare', 'sharingCapability',
    'unmanagedSync', 'DefaultPlatformRestrictions', 'StaleEntraDevices', 'AtpPolicyForO365',
    'EXODirectSend', 'DefenderCompliancePolicy', 'DisableEWS', 'intuneRestrictUserDeviceJoin',
    'intuneRestrictUserDeviceRegistration'
)

# Keep the single drift template at or below CIPP's 40-standard recommendation. It
# tracks the 22 Business Premium controls plus the 18 highest-value core items.
# RotateDKIM and PWdisplayAppInformationRequiredState are still enforced by the Core
# template; they're the lowest drift-signal items and were dropped from drift tracking
# to make room for the four new Business Premium controls without exceeding 40.
$driftCoreNames = @(
    'AuditLog', 'FormsPhishingProtection', 'DisableGuestDirectory', 'laps',
    'PasswordExpireDisabled', 'EnableFIDO2',
    'DisableTenantCreation', 'DisableAppCreation', 'AuthMethodsSettings',
    'EnableMailboxAuditing', 'SpoofWarn', 'AddDKIM', 'AddDMARCToMOERA',
    'TeamsZAP', 'TeamsMeetingVerification', 'SPDisallowInfectedFiles', 'SPAzureB2B',
    'DefaultSharingLink'
)

Write-StandardsTemplate `
    -Guid '5a007111-0000-4000-8000-000000000001' `
    -FileName 'Shoothill-Core-Foundation.json' `
    -TemplateName 'SHOOTHILL | Core | M365 Foundation' `
    -Description '<p>Shoothill managed-tenant foundation. Broadly applicable Microsoft 365 hygiene, identity, audit, mail, Teams and SharePoint controls. Imported unassigned and manual-only; assign to the approved Shoothill managed-tenant group after pilot validation.</p>' `
    -Standards (New-StandardsMap -Names $coreNames -Action Remediate)

Write-StandardsTemplate `
    -Guid '5a007111-0000-4000-8000-000000000002' `
    -FileName 'Shoothill-Business-Premium-Security.json' `
    -TemplateName 'SHOOTHILL | Business Premium | Security' `
    -Description '<p>Shoothill security layer for Microsoft 365 Business Premium tenants. Includes Defender for Office 365 Plan 1, Intune, legacy authentication, app consent, mail forwarding and external-collaboration controls. Validate licensing, mail flow, device enrolment and customer exceptions before assignment.</p>' `
    -Standards (New-StandardsMap -Names $businessPremiumNames -Action Remediate)

Write-StandardsTemplate `
    -Guid '5a007111-0000-4000-8000-000000000003' `
    -FileName 'Shoothill-Enhanced-Hardening-Review.json' `
    -TemplateName 'SHOOTHILL | Enhanced | Review Required' `
    -Description '<p>Report-only candidates for customers with a corporate-device or enhanced-security profile. These settings can disrupt authentication, BYOD, public groups, external sharing, add-ins, long-running sessions, user-driven device join/registration, Exchange Web Services clients, and Direct Send mail flows. The Safe Documents setting also requires its own qualifying Microsoft 365 licence, and the Defender compliance connector requires validating device sync before any block behavior is trusted. Convert individual actions to Remediate only after customer approval and evidence of readiness.</p>' `
    -Standards (New-StandardsMap -Names $enhancedNames -Action Report)

$driftNames = @($driftCoreNames + $businessPremiumNames)
Write-StandardsTemplate `
    -Guid '5a007111-0000-4000-8000-000000000004' `
    -FileName 'Shoothill-Managed-Tenant-Drift.json' `
    -TemplateName 'SHOOTHILL | Drift | Managed Tenant' `
    -Description '<p>Single Shoothill drift baseline for managed Business Premium tenants. All 38 controls report deviations and auto-remediation is deliberately disabled for the initial burn-in. After operational acceptance, enable auto-remediation only for explicitly approved low-risk controls.</p>' `
    -Standards (New-StandardsMap -Names $driftNames -Action Report -Drift) `
    -Drift

Write-Output "Generated 4 CIPP StandardsTemplateV2 templates in $templateRoot."

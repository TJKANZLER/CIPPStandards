#Requires -Version 7.0

[CmdletBinding()]
param(
    [string]$RepositoryRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'
$templateRoot = Join-Path $RepositoryRoot 'StandardsTemplateV2'
New-Item -ItemType Directory -Path $templateRoot -Force | Out-Null

# Bump this to the release date whenever CHANGELOG.md gets a new entry that
# touches template content; it becomes every template's updatedAt.
$UpdatedAt = '2026-12-26T00:00:00.000Z'

# Fixed authoring date. Unlike $UpdatedAt above, this must NOT move on later
# releases: it records when the Education template was first generated. Reusing
# $UpdatedAt here would silently rewrite createdAt on every unrelated future run.
$EducationCreatedAt = '2026-07-31T00:00:00.000Z'

# CIPP stores a single-choice dropdown as { label, value } and most standards read
# only `.value`. A bare string is ignored by several of them and silently replaced by
# CIPP's own default, so every dropdown value in $definitions goes through this.
function New-Option {
    param(
        [Parameter(Mandatory, Position = 0)][string]$Label,
        [Parameter(Mandatory, Position = 1)]$Value
    )
    return [ordered]@{ label = $Label; value = $Value }
}

function New-StandardEntry {
    param(
        [Parameter(Mandatory)][ValidateSet('Report', 'Remediate')][string]$Action,
        [Parameter(Mandatory)][System.Collections.IDictionary]$Settings
    )

    $entry = [ordered]@{
        action = @([ordered]@{ label = $Action; value = $Action })
    }
    foreach ($key in $Settings.Keys) {
        $entry[$key] = $Settings[$key]
    }
    return $entry
}

function New-StandardsMap {
    param(
        [Parameter(Mandatory)][string[]]$Names,
        [Parameter(Mandatory)][ValidateSet('Report', 'Remediate')][string]$Action
    )

    $map = [ordered]@{}
    foreach ($name in $Names) {
        if (-not $definitions.Contains($name)) {
            throw "No settings definition exists for standard '$name'."
        }
        # CIPP cannot remediate these standards at all, so Remediate could only ever report.
        # They are always emitted as Report, even in enforcement templates.
        $effectiveAction = if ($name -in $remediationUnavailable) { 'Report' } else { $Action }
        $map[$name] = New-StandardEntry -Action $effectiveAction -Settings $definitions[$name]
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
        [string]$CreatedAt = '2026-07-20T00:00:00.000Z'
    )

    $inner = [ordered]@{
        tenantFilter    = @([ordered]@{ label = 'Template Tenant'; value = 'Template Tenant' })
        excludedTenants = @()
        description     = $Description
        templateName    = $TemplateName
        standards       = $Standards
        runManually     = $true
        GUID            = $Guid
        createdAt       = $CreatedAt
        updatedBy       = 'Shoothill Standards'
        updatedAt       = $script:UpdatedAt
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

# Starter words for the Entra custom banned password list. Generic only: no customer,
# product or place names belong in this repository. Entra compares case-insensitively
# and already normalises common character swaps, so plain lower-case words are enough.
$bannedPasswordWords = @(
    'password', 'welcome', 'letmein', 'changeme', 'qwerty', 'secret',
    'spring', 'summer', 'autumn', 'winter',
    'january', 'february', 'march', 'april', 'june', 'july', 'august',
    'september', 'october', 'november', 'december',
    'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'
)

# Values are pinned to the field names and option values in CIPP's current
# backend/Config/standards.json catalog. Empty maps represent standards without inputs.
# Single-choice dropdowns (catalog type "autoComplete") must use New-Option: CIPP reads
# `.value` from them, and a bare string is silently replaced by CIPP's own default.
$definitions = [ordered]@{
    AuditLog                              = [ordered]@{}
    FormsPhishingProtection              = [ordered]@{}
    AnonReportDisable                     = [ordered]@{}
    DisableGuestDirectory                = [ordered]@{}
    laps                                  = [ordered]@{}
    PasswordExpireDisabled               = [ordered]@{}
    EnableFIDO2                           = [ordered]@{}
    TAP                                   = [ordered]@{ config = (New-Option 'Only Once' 'true') }
    PWdisplayAppInformationRequiredState  = [ordered]@{}
    DisableTenantCreation                 = [ordered]@{}
    DisableAppCreation                    = [ordered]@{}
    AuthMethodsSettings                   = [ordered]@{
        ReportSuspiciousActivity = (New-Option 'Enabled' 'enabled')
        SystemCredential         = (New-Option 'Enabled' 'enabled')
    }
    AuthMethodsPolicyMigration            = [ordered]@{}
    # AuthenticationMethods can configure ten auth methods (FIDO2, TAP, SMS, Voice,
    # Email OTP, x509Certificate, QRCodePin, etc.), each with an <Method>Enabled flag.
    # CIPP's remediation script (Invoke-CIPPStandardAuthenticationMethods.ps1) only
    # touches a method when its Enabled key is present and non-null; an *absent* key
    # is skipped, not treated as false. Do not add the other methods' Enabled flags
    # here unless you intend Shoothill to actively manage them: setting e.g.
    # FIDO2Enabled/TAPEnabled/x509CertificateEnabled to $false would disable them
    # tenant-wide, which conflicts with the Shoothill Conditional Access baseline
    # (see the Disablex509Certificate rationale in README.md).
    AuthenticationMethods                 = [ordered]@{
        MicrosoftAuthenticatorEnabled      = (New-Option 'Enabled' $true)
        MicrosoftAuthenticatorSoftwareOath = $true
    }
    EnableMailboxAuditing                 = [ordered]@{}
    EnableMailTips                        = [ordered]@{ MailTipsLargeAudienceThreshold = 25 }
    SpoofWarn                             = [ordered]@{ state = (New-Option 'Enabled' 'enabled'); AllowListAdd = @() }
    AddDKIM                               = [ordered]@{}
    RotateDKIM                            = [ordered]@{}
    AddDMARCToMOERA                       = [ordered]@{ RecordValue = (New-Option 'v=DMARC1; p=reject; (recommended)' 'v=DMARC1; p=reject;') }
    DisableTNEF                           = [ordered]@{}
    GlobalQuarantineNotifications         = [ordered]@{ NotificationInterval = (New-Option '1 day/Daily' '1.00:00:00') }
    UserSubmissions                       = [ordered]@{ state = (New-Option 'Enabled' 'enable'); email = '' }
    LegacyEmailReportAddins               = [ordered]@{}
    TeamsZAP                              = [ordered]@{}
    TeamsMeetingVerification              = [ordered]@{ CaptchaVerificationForMeetingJoin = (New-Option 'Anonymous Users and Untrusted Organizations' 'AnonymousUsersAndUntrustedOrganizations') }
    TeamsGuestAccess                      = [ordered]@{ AllowGuestUser = $true }
    TeamsDisableResourceAccounts          = [ordered]@{}
    SPDisallowInfectedFiles               = [ordered]@{}
    SPAzureB2B                            = [ordered]@{}
    DefaultSharingLink                    = [ordered]@{ SharingLinkType = (New-Option 'Direct - Only the people the user specifies' 'Direct') }
    DisableAdditionalStorageProviders     = [ordered]@{}
    SPDisableStoreAccess                  = [ordered]@{}
    SPOVersionControl                     = [ordered]@{ EnableAutoTrim = $true; ApplyToExistingSites = $false }
    # No settings. CIPP's classic catalog offers only Remediate for this one (it has
    # report and alert disabled there); Baselines reports on it like any other control.
    PhishProtection                       = [ordered]@{}
    # CIPP rewrites the whole Global meeting policy from these values, and treats a
    # switch that is absent as OFF. Every switch is therefore set explicitly: leaving
    # one out would silently turn that feature off. AllowExternalNonTrustedMeetingChat
    # and AllowCloudRecording are deliberately absent: absent means CIPP keeps the
    # tenant's current value for those two.
    TeamsGlobalMeetingPolicy              = [ordered]@{
        DesignatedPresenterRoleMode                = (New-Option 'Everyone' 'EveryoneUserOverride')
        AllowAnonymousUsersToJoinMeeting           = $true
        AllowAnonymousUsersToStartMeeting          = $false
        AutoAdmittedUsers                          = (New-Option 'People in organization excluding guests' 'EveryoneInCompanyExcludingGuests')
        AllowPSTNUsersToBypassLobby                = $false
        MeetingChatEnabledType                     = (New-Option 'On for everyone' 'Enabled')
        AllowParticipantGiveRequestControl         = $true
        AllowExternalParticipantGiveRequestControl = $false
    }
    TeamsExternalFileSharing              = [ordered]@{
        AllowGoogleDrive = $false
        AllowShareFile   = $false
        AllowBox         = $false
        AllowDropBox     = $false
        AllowEgnyte      = $false
    }
    TeamsChatProtection                   = [ordered]@{ FileTypeCheck = $true; UrlReputationCheck = $true }
    AdminSSPR                             = [ordered]@{ state = (New-Option 'Disabled' 'disabled') }

    DisableBasicAuthSMTP                  = [ordered]@{}
    OauthConsent                          = [ordered]@{ AllowedApps = '' }
    EXODisableAutoForwarding              = [ordered]@{}
    EXOOutboundSpamLimits                 = [ordered]@{
        RecipientLimitExternalPerHour = 400
        RecipientLimitInternalPerHour = 800
        RecipientLimitPerDay          = 800
        ActionWhenThresholdReached    = (New-Option 'Block User' 'BlockUser')
    }
    DisableSharedMailbox                  = [ordered]@{}
    DisableResourceMailbox                = [ordered]@{}
    DisableSharePointLegacyAuth           = [ordered]@{}
    SPExternalUserExpiration              = [ordered]@{ Days = 60 }
    SPEmailAttestation                    = [ordered]@{ Days = 15 }
    intuneRequireMFA                      = [ordered]@{ state = (New-Option 'Required' 'required') }
    intuneDeviceReg                       = [ordered]@{ max = 20 }
    IntuneComplianceSettings              = [ordered]@{ secureByDefault = (New-Option 'Non-Compliant' 'true'); deviceComplianceCheckinThresholdDays = 30 }
    EnableAppConsentRequests              = [ordered]@{
        ReviewerRoles = @([ordered]@{
            label = 'Cloud Application Administrator'
            value = '158c047a-c907-4556-b7ef-446551a6b5f7'
        })
    }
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
    SpamFilterPolicy                     = [ordered]@{
        name                                  = 'Shoothill Default Anti-Spam Policy'
        BulkThreshold                         = 6
        SpamAction                            = (New-Option 'Move message to Junk Email folder' 'MoveToJmf')
        SpamQuarantineTag                     = (New-Option 'AdminOnlyAccessPolicy' 'AdminOnlyAccessPolicy')
        HighConfidenceSpamAction              = (New-Option 'Quarantine the message' 'Quarantine')
        HighConfidenceSpamQuarantineTag       = (New-Option 'AdminOnlyAccessPolicy' 'AdminOnlyAccessPolicy')
        BulkSpamAction                        = (New-Option 'Move message to Junk Email folder' 'MoveToJmf')
        BulkQuarantineTag                     = (New-Option 'AdminOnlyAccessPolicy' 'AdminOnlyAccessPolicy')
        PhishSpamAction                       = (New-Option 'Quarantine the message' 'Quarantine')
        PhishQuarantineTag                    = (New-Option 'AdminOnlyAccessPolicy' 'AdminOnlyAccessPolicy')
        HighConfidencePhishQuarantineTag      = (New-Option 'AdminOnlyAccessPolicy' 'AdminOnlyAccessPolicy')
        IncreaseScoreWithImageLinks           = $false
        IncreaseScoreWithBizOrInfoUrls        = $false
        MarkAsSpamFramesInHtml                = $false
        MarkAsSpamObjectTagsInHtml            = $false
        MarkAsSpamEmbedTagsInHtml             = $false
        MarkAsSpamFormTagsInHtml              = $false
        MarkAsSpamWebBugsInHtml               = $false
        MarkAsSpamSensitiveWordList           = $false
        EnableLanguageBlockList               = $false
        LanguageBlockList                     = @()
        EnableRegionBlockList                 = $false
        RegionBlockList                       = @()
        AllowedSenderDomains                  = @()
    }
    EmptyFilterIPAllowList                = [ordered]@{}
    RestrictThirdPartyStorageServices     = [ordered]@{}
    # Every switch is set explicitly. CIPP's code and its catalog disagree on two
    # defaults when a switch is absent (forceToolbarPin and enableCippReporting), so
    # an absent switch would not mean what the editor shows. Branding, webhook, custom
    # rules and domain lists are tenant data and stay out of the template.
    # AssignTo is AllDevices on purpose: CIPP deletes and recreates the app whenever
    # its settings change, and only re-applies an assignment it made itself.
    DeployCheckChromeExtension            = [ordered]@{
        showNotifications      = $true
        enableValidPageBadge   = $false
        enablePageBlocking     = $true
        forceToolbarPin        = $false
        enableCippReporting    = $true
        updateInterval         = 24
        enableDebugLogging     = $false
        enableGenericWebhook   = $false
        domainSquattingEnabled = $true
        AssignTo               = 'AllDevices'
    }
    # A neutral starter list. CIPP only ever adds words, so a tenant's own words
    # (company, product and place names) are added in Entra and survive every run.
    # Each word must be 4 to 16 characters: CIPP drops any that is not.
    CustomBannedPasswordList              = [ordered]@{ BannedWords = ($bannedPasswordWords -join ',') }
    intuneDeviceRetirementDays            = [ordered]@{ days = 90 }

    SmartLockout                         = [ordered]@{
        LockoutDurationInSeconds             = 60
        LockoutThreshold                     = 10
        EnableBannedPasswordCheckOnPremises  = $false
        BannedPasswordCheckOnPremisesMode    = 'Audit'
    }
    ActivityBasedTimeout                  = [ordered]@{ timeout = (New-Option '12 Hours' '12:00:00') }
    DisableOutlookAddins                  = [ordered]@{}
    EnforcePrivateGroups                  = [ordered]@{ ExcludedGroupNames = @() }
    DisableSMS                            = [ordered]@{}
    DisableVoice                          = [ordered]@{}
    DisableEmail                          = [ordered]@{}
    DisableReshare                        = [ordered]@{}
    sharingCapability                    = [ordered]@{ Level = (New-Option 'Users can share with new and existing guests. Guests must sign in or provide a verification code.' 'externalUserSharingOnly') }
    unmanagedSync                        = [ordered]@{ state = (New-Option 'Allow limited, web-only access' '1') }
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
    # Both of these block sign-in on accounts when fixed. Deletion stays off (0) and
    # guests who never accepted their invitation are left alone.
    DisableGuests                        = [ordered]@{ days = 90; deleteGraceDays = 0; IncludeNeverSignedIn = $false }
    DisableInactiveUsers                 = [ordered]@{ days = 180 }
    TeamsEmailIntegration                = [ordered]@{ AllowEmailIntoChannel = $false }
    DisableExternalCalendarSharing       = [ordered]@{}
    OWAAttachmentRestrictions            = [ordered]@{ ConditionalAccessPolicy = (New-Option 'Read Only (View/Edit via Office Online, no download)' 'ReadOnly') }

    SPDisableCustomScripts               = [ordered]@{}
    DisableExchangeOnlinePowerShell      = [ordered]@{}
    DisableUserSiteCreate                = [ordered]@{}

    intuneDeviceRegLocalAdmins           = [ordered]@{ disableRegisteringUsers = $true; enableGlobalAdmins = $true }
    DisableSelfServiceLicenses           = [ordered]@{ Exclusions = ''; DisableTrials = $true }
    GuestInvite                          = [ordered]@{ allowInvitesFrom = (New-Option 'Admins, Guest inviters and All Members' 'adminsGuestInvitersAndAllMembers') }
    DisableQRCodePin                     = [ordered]@{}

    EXODirectSend                        = [ordered]@{ state = (New-Option 'Disabled' 'disabled') }
    DefenderCompliancePolicy             = [ordered]@{ ConnectWindows = $true; windowsDeviceBlockedOnMissingPartnerData = $true }
    DisableEWS                           = [ordered]@{}
    intuneRestrictUserDeviceJoin         = [ordered]@{ disableUserDeviceJoin = $true }
    intuneRestrictUserDeviceRegistration = [ordered]@{ disableUserDeviceRegistration = $true }
}

# Standards whose catalog entry has disabledFeatures.remediate = true. The validator
# checks this list against the CIPP catalog when one is supplied.
$remediationUnavailable = @('AddDMARCToMOERA')

$coreNames = @(
    'AuditLog', 'FormsPhishingProtection', 'AnonReportDisable', 'DisableGuestDirectory',
    'laps', 'PasswordExpireDisabled', 'EnableFIDO2', 'TAP',
    'PWdisplayAppInformationRequiredState', 'DisableTenantCreation', 'DisableAppCreation',
    'AuthMethodsSettings', 'AuthMethodsPolicyMigration', 'AuthenticationMethods',
    'EnableMailboxAuditing', 'EnableMailTips', 'SpoofWarn',
    'AddDKIM', 'RotateDKIM', 'AddDMARCToMOERA', 'DisableTNEF', 'EXODisableAutoForwarding',
    'GlobalQuarantineNotifications', 'UserSubmissions', 'LegacyEmailReportAddins',
    'TeamsZAP', 'TeamsMeetingVerification', 'TeamsGuestAccess', 'TeamsDisableResourceAccounts',
    'SPDisallowInfectedFiles', 'SPAzureB2B', 'DefaultSharingLink',
    'DisableAdditionalStorageProviders', 'SPDisableStoreAccess', 'SPOVersionControl',
    'SPDisableCustomScripts', 'DisableExchangeOnlinePowerShell', 'DisableUserSiteCreate',
    'PhishProtection', 'AdminSSPR',
    'TeamsGlobalMeetingPolicy', 'TeamsExternalFileSharing', 'TeamsChatProtection'
)

$businessPremiumNames = @(
    'DisableBasicAuthSMTP', 'OauthConsent', 'EnableAppConsentRequests',
    'EXOOutboundSpamLimits',
    'DisableSharedMailbox', 'DisableResourceMailbox', 'DisableSharePointLegacyAuth',
    'SPExternalUserExpiration', 'SPEmailAttestation', 'intuneRequireMFA', 'intuneDeviceReg',
    'IntuneComplianceSettings', 'AntiPhishPolicy', 'SafeAttachmentPolicy', 'SafeLinksPolicy',
    'MalwareFilterPolicy', 'EmptyFilterIPAllowList',
    'RestrictThirdPartyStorageServices', 'intuneDeviceRegLocalAdmins', 'DisableSelfServiceLicenses',
    'GuestInvite', 'DisableQRCodePin',
    'DeployCheckChromeExtension', 'CustomBannedPasswordList', 'intuneDeviceRetirementDays'
)

# Education A1/A3 is a mutually exclusive alternative to the Business Premium
# security layer. It retains controls supported by Exchange Online Protection and
# baseline Entra/Microsoft 365 services while omitting Defender for Office 365,
# tenant-wide Intune enforcement, resource-mailbox sign-in changes, blind
# safe-sender clearing, and Education-compatible QR Code authentication.
$educationA1A3Names = @(
    'DisableBasicAuthSMTP', 'OauthConsent', 'EnableAppConsentRequests',
    'EXOOutboundSpamLimits', 'DisableSharedMailbox',
    'DisableSharePointLegacyAuth',
    'SPExternalUserExpiration', 'SPEmailAttestation',
    'MalwareFilterPolicy', 'EmptyFilterIPAllowList',
    'RestrictThirdPartyStorageServices', 'DisableSelfServiceLicenses',
    'GuestInvite'
)

$enhancedNames = @(
    'SmartLockout', 'ActivityBasedTimeout', 'DisableOutlookAddins', 'EnforcePrivateGroups',
    'DisableSMS', 'DisableVoice', 'DisableEmail', 'DisableReshare', 'sharingCapability',
    'unmanagedSync', 'DefaultPlatformRestrictions', 'StaleEntraDevices', 'AtpPolicyForO365',
    'EXODirectSend', 'DefenderCompliancePolicy', 'DisableEWS', 'intuneRestrictUserDeviceJoin',
    'intuneRestrictUserDeviceRegistration', 'OWAAttachmentRestrictions', 'SpamFilterPolicy',
    'DisableGuests', 'DisableInactiveUsers', 'TeamsEmailIntegration', 'DisableExternalCalendarSharing'
)

Write-StandardsTemplate `
    -Guid '5a007111-0000-4000-8000-000000000001' `
    -FileName 'Shoothill-Core-Foundation.json' `
    -TemplateName 'Shoothill - Core' `
    -Description '<p>Shoothill managed-tenant foundation. Broadly applicable Microsoft 365 hygiene, identity, audit, mail, Teams and SharePoint controls, including a block on automatic forwarding to outside addresses and the sign-in page check that warns users on a copied Microsoft sign-in page. Imported unassigned; assign to the approved Shoothill managed-tenant group after pilot validation.</p>' `
    -Standards (New-StandardsMap -Names $coreNames -Action Remediate)

Write-StandardsTemplate `
    -Guid '5a007111-0000-4000-8000-000000000002' `
    -FileName 'Shoothill-Business-Premium-Security.json' `
    -TemplateName 'Shoothill - Business Premium' `
    -Description '<p>Shoothill security layer for Microsoft 365 Business Premium tenants. Includes Defender for Office 365 Plan 1, Intune, legacy authentication, app consent, outbound spam limits and external-collaboration controls, a starter banned-password list and the Check by CyberDrain browser extension for Windows devices in Intune. Validate licensing, mail flow, device enrolment and customer exceptions before assignment.</p>' `
    -Standards (New-StandardsMap -Names $businessPremiumNames -Action Remediate)

Write-StandardsTemplate `
    -Guid '5a007111-0000-4000-8000-000000000003' `
    -FileName 'Shoothill-Enhanced-Hardening-Review.json' `
    -TemplateName 'Shoothill - Enhanced' `
    -Description '<p>Report-only candidates for customers with a corporate-device or enhanced-security profile. These settings can disrupt authentication, BYOD, public groups, external sharing, add-ins, long-running sessions, user-driven device join/registration, Exchange Web Services clients, Direct Send mail flows, email sent to Teams channels and calendars shared outside the organisation. Two controls block sign-in for members and guests who have not signed in for a long time, and must never be fixed automatically while a tenant has emergency-access or service accounts that are not excluded. The Safe Documents setting also requires its own qualifying Microsoft 365 licence, and the Defender compliance connector requires validating device sync before any block behavior is trusted. Convert individual actions to Remediate only after customer approval and evidence of readiness.</p>' `
    -Standards (New-StandardsMap -Names $enhancedNames -Action Report)

Write-StandardsTemplate `
    -Guid '5a007111-0000-4000-8000-000000000009' `
    -FileName 'Shoothill-Education-A1-A3-Security.json' `
    -TemplateName 'Shoothill - Education' `
    -Description '<p>Shoothill security layer for mixed Office 365 A1 and Microsoft 365 A3 Education tenants. Includes Exchange Online Protection, legacy authentication, app consent, outbound spam limits, guest lifecycle and external-collaboration controls without requiring Defender for Office 365 or tenant-wide Intune coverage. Validate SMTP dependencies, app-consent reviewers, mail flow, guest sharing and the Billing Administrator GDAP role before assignment. Resource-mailbox sign-in is excluded to protect Teams Rooms and other service accounts; Safe Senders clearing and QR Code authentication changes are excluded because they require customer-specific assessment.</p>' `
    -Standards (New-StandardsMap -Names $educationA1A3Names -Action Remediate) `
    -CreatedAt $EducationCreatedAt

Write-Output "Generated 4 CIPP StandardsTemplateV2 templates in $templateRoot."

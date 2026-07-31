# Standards matrix

## Core foundation — 37 controls

| Area | CIPP standards | Shoothill intent |
|---|---|---|
| Audit and reporting | `AuditLog`, `AnonReportDisable` | Preserve named, searchable audit evidence |
| Identity foundation | `DisableGuestDirectory`, `laps`, `PasswordExpireDisabled`, `EnableFIDO2`, `TAP`, `PWdisplayAppInformationRequiredState`, `DisableTenantCreation`, `DisableAppCreation`, `AuthMethodsSettings`, `AuthMethodsPolicyMigration`, `AuthenticationMethods` | Passwordless-ready identity hygiene, completed modern-method migration, explicit Microsoft Authenticator coverage, and reduced tenant/app sprawl |
| Exchange | `EnableMailboxAuditing`, `EnableMailTips`, `SpoofWarn`, `AddDKIM`, `RotateDKIM`, `AddDMARCToMOERA`, `DisableTNEF`, `GlobalQuarantineNotifications`, `UserSubmissions`, `LegacyEmailReportAddins` | Auditable mailboxes, visible external mail, domain authentication, daily quarantine notices, and the supported Outlook reporting workflow |
| Microsoft 365 and Teams | `FormsPhishingProtection`, `TeamsZAP`, `TeamsMeetingVerification`, `TeamsGuestAccess`, `TeamsDisableResourceAccounts` | Protect collaboration while retaining legitimate guest delivery and blocking interactive sign-in on Teams resource accounts |
| SharePoint | `SPDisallowInfectedFiles`, `SPAzureB2B`, `DefaultSharingLink`, `DisableAdditionalStorageProviders`, `SPDisableStoreAccess`, `SPOVersionControl`, `SPDisableCustomScripts`, `DisableUserSiteCreate` | Signed-in B2B sharing, direct links, malware controls, governed apps/versioning, reduced data egress, and less ungoverned site/script sprawl |
| Exchange access hygiene | `DisableExchangeOnlinePowerShell` | Removes EXO PowerShell access nobody but admins needs; admin roles are automatically excluded |

## Business Premium security — 24 controls

| Area | CIPP standards | Shoothill intent |
|---|---|---|
| Identity and legacy access | `DisableBasicAuthSMTP`, `OauthConsent`, `EnableAppConsentRequests`, `DisableQRCodePin`, `GuestInvite`, `DisableSelfServiceLicenses` | Remove legacy SMTP authentication and weak MFA methods, pair blocked user consent with a Cloud Application Administrator review workflow, narrow who can invite guests, and stop self-service licence/trial sprawl |
| Exchange account hygiene | `EXODisableAutoForwarding`, `EXOOutboundSpamLimits`, `SafeSendersDisable`, `DisableSharedMailbox`, `DisableResourceMailbox` | Reduce exfiltration and persistence paths, contain compromised senders, and disable sign-in for non-user mailboxes |
| SharePoint guest lifecycle | `DisableSharePointLegacyAuth`, `SPExternalUserExpiration`, `SPEmailAttestation` | Modern authentication and time-bound external access |
| Intune | `intuneRequireMFA`, `intuneDeviceReg`, `IntuneComplianceSettings`, `intuneDeviceRegLocalAdmins` | MFA on registration, reasonable device count, fail-closed compliance evaluation, and no standing local-admin rights for users who join their own device |
| Defender for Office 365 P1 | `AntiPhishPolicy`, `SafeAttachmentPolicy`, `SafeLinksPolicy` | Balanced anti-phishing, dynamic attachment delivery, and no Safe Links click-through |
| Exchange Online Protection | `MalwareFilterPolicy`, `EmptyFilterIPAllowList` | Quarantine malware and prevent broad IP allow-list bypasses |
| M365 web storage | `RestrictThirdPartyStorageServices` | Reduce unmanaged storage integrations in Microsoft 365 web apps |

`DisableSelfServiceLicenses` requires the Billing Administrator GDAP role to function — confirm this before assigning the tier, the same way CA104's dependency on the sensitive-action authentication context is confirmed before enabling it.

## Education A1-A3 security — 14 controls

This is a mutually exclusive alternative to the Business Premium security layer for tenants with mixed Office 365 A1 and Microsoft 365 A3 Education licensing.

| Area | CIPP standards | Shoothill intent |
|---|---|---|
| Identity and legacy access | `DisableBasicAuthSMTP`, `OauthConsent`, `EnableAppConsentRequests`, `GuestInvite`, `DisableSelfServiceLicenses` | Remove legacy SMTP authentication, govern user consent through an administrator review workflow, narrow guest invitation, and stop self-service licence/trial sprawl |
| Exchange account and transport hygiene | `EXODisableAutoForwarding`, `EXOOutboundSpamLimits`, `DisableSharedMailbox` | Reduce exfiltration and persistence paths, contain compromised senders, and disable interactive sign-in for shared mailboxes |
| SharePoint guest lifecycle | `DisableSharePointLegacyAuth`, `SPExternalUserExpiration`, `SPEmailAttestation` | Require modern authentication and time-bound external access |
| Exchange Online Protection | `MalwareFilterPolicy`, `EmptyFilterIPAllowList` | Use built-in anti-malware capabilities and prevent broad IP allow-list bypasses |
| Microsoft 365 web storage | `RestrictThirdPartyStorageServices` | Reduce unmanaged storage integrations in Microsoft 365 web apps |

The Education tier deliberately excludes `AntiPhishPolicy`, `SafeAttachmentPolicy`, and `SafeLinksPolicy` because the configured options require Defender for Office 365; all four Intune controls because A1 users do not have tenant-wide Intune coverage; and `DisableResourceMailbox` so Teams Rooms and other licensed resource accounts remain functional. It also excludes `SafeSendersDisable` because CIPP's report action cannot inventory existing Safe Senders while remediation clears the list for every mailbox, and `DisableQRCodePin` because QR Code authentication is a supported Education/shared-device workflow. Those two controls require separate customer approval and validation rather than generic Education enforcement.

## Enhanced review — 20 controls

Every item remains `Report` only in the shipped template.

| Control | Why approval is required |
|---|---|
| `SmartLockout` | Hybrid identity teams must validate on-premises password-protection behavior |
| `ActivityBasedTimeout` | Can interrupt long-running browser sessions |
| `DisableOutlookAddins` | Can break customer-approved Outlook integrations |
| `EnforcePrivateGroups` | Changes how users collaborate and discover groups |
| `DisableSMS`, `DisableVoice`, `DisableEmail` | Requires completion of strong-method registration and recovery design |
| `DisableReshare` | Can disrupt project-based external collaboration |
| `sharingCapability` | Removes anonymous links and requires customer sign-off |
| `unmanagedSync` | Limits unmanaged device access and must align with Conditional Access |
| `DefaultPlatformRestrictions` | Blocks personally owned device enrolment across platforms |
| `StaleEntraDevices` | Device disablement needs service-desk ownership; deletion remains off |
| `AtpPolicyForO365` | Safe Documents needs a qualifying Microsoft 365 licence beyond Business Premium |
| `intuneRestrictUserDeviceJoin`, `intuneRestrictUserDeviceRegistration` | Default value blocks all user-driven device join/registration; only safe once a tenant is confirmed Autopilot-only |
| `DisableEWS` | CIPP's own catalog warns this can break Office web add-ins on older builds; legacy backup/LOB tools still use it |
| `EXODirectSend` | A currently-exploited spoofing vector, but disabling it can break scan-to-email and multifunction-device mail flows — test alongside the SMTP AUTH dependencies already called out in DEPLOYMENT.md |
| `DefenderCompliancePolicy` | Connecting Windows forces Microsoft's own "block if partner data unavailable" coupling on; too aggressive to enforce before device sync is validated per tenant |
| `OWAAttachmentRestrictions` | Read-only web access on unmanaged devices must align with Conditional Access and customer BYOD requirements |
| `SpamFilterPolicy` | A named priority-zero anti-spam policy can conflict with Microsoft Standard/Strict preset policies or existing custom policies |

## Drift — 40 controls

The drift template contains all 24 Business Premium controls and the following 16 high-value Core controls:

`AuditLog`, `FormsPhishingProtection`, `DisableGuestDirectory`, `laps`, `PasswordExpireDisabled`, `EnableFIDO2`, `DisableTenantCreation`, `DisableAppCreation`, `AuthMethodsSettings`, `EnableMailboxAuditing`, `SpoofWarn`, `AddDKIM`, `AddDMARCToMOERA`, `TeamsZAP`, `SPDisallowInfectedFiles`, and `DefaultSharingLink`.

This keeps each drift template at CIPP's 40-control recommendation exactly. All Business Premium controls take priority in drift because that tier owns the highest-risk mail, app-consent, Defender, Intune, and external-collaboration settings. Lower-signal Core controls, including Teams meeting CAPTCHA and SharePoint B2B integration, remain checked by the full Core template but are omitted from drift to preserve the cap.

The current drift pair is Business Premium-specific and must not be assigned to Education tenants. Until a dedicated Education drift design exists, recurring Education review uses the report-only Education standards template.

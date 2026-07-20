# Standards matrix

## Core foundation — 30 controls

| Area | CIPP standards | Shoothill intent |
|---|---|---|
| Audit and reporting | `AuditLog`, `AnonReportDisable` | Preserve named, searchable audit evidence |
| Identity foundation | `DisableGuestDirectory`, `laps`, `PasswordExpireDisabled`, `EnableFIDO2`, `TAP`, `PWdisplayAppInformationRequiredState`, `DisableTenantCreation`, `DisableAppCreation`, `AuthMethodsSettings` | Passwordless-ready identity hygiene and reduced tenant/app sprawl |
| Exchange | `EnableMailboxAuditing`, `EnableMailTips`, `SpoofWarn`, `AddDKIM`, `RotateDKIM`, `AddDMARCToMOERA`, `DisableTNEF`, `GlobalQuarantineNotifications` | Auditable mailboxes, visible external mail, domain authentication, and usable quarantine notifications |
| Microsoft 365 and Teams | `FormsPhishingProtection`, `TeamsZAP`, `TeamsMeetingVerification`, `TeamsGuestAccess` | Protect collaboration while retaining legitimate guest delivery |
| SharePoint | `SPDisallowInfectedFiles`, `SPAzureB2B`, `DefaultSharingLink`, `DisableAdditionalStorageProviders`, `SPDisableCustomScripts`, `DisableUserSiteCreate` | Signed-in B2B sharing, direct links, malware controls, reduced data egress, and less ungoverned site/script sprawl |
| Exchange access hygiene | `DisableExchangeOnlinePowerShell` | Removes EXO PowerShell access nobody but admins needs; admin roles are automatically excluded |

## Business Premium security — 22 controls

| Area | CIPP standards | Shoothill intent |
|---|---|---|
| Identity and legacy access | `DisableBasicAuthSMTP`, `OauthConsent`, `DisableQRCodePin`, `GuestInvite`, `DisableSelfServiceLicenses` | Remove legacy SMTP authentication and weak MFA methods, require controlled app consent, narrow who can invite guests without closing off collaboration, and stop self-service license/trial sprawl |
| Exchange account hygiene | `EXODisableAutoForwarding`, `SafeSendersDisable`, `DisableSharedMailbox`, `DisableResourceMailbox` | Reduce exfiltration and persistence paths; disable sign-in for non-user mailboxes |
| SharePoint guest lifecycle | `DisableSharePointLegacyAuth`, `SPExternalUserExpiration`, `SPEmailAttestation` | Modern authentication and time-bound external access |
| Intune | `intuneRequireMFA`, `intuneDeviceReg`, `IntuneComplianceSettings`, `intuneDeviceRegLocalAdmins` | MFA on registration, reasonable device count, fail-closed compliance evaluation, and no standing local-admin rights for users who join their own device |
| Defender for Office 365 P1 | `AntiPhishPolicy`, `SafeAttachmentPolicy`, `SafeLinksPolicy` | Balanced anti-phishing, dynamic attachment delivery, and no Safe Links click-through |
| Exchange Online Protection | `MalwareFilterPolicy`, `EmptyFilterIPAllowList` | Quarantine malware and prevent broad IP allow-list bypasses |
| M365 web storage | `RestrictThirdPartyStorageServices` | Reduce unmanaged storage integrations in Microsoft 365 web apps |

`DisableSelfServiceLicenses` requires the Billing Administrator GDAP role to function — confirm this before assigning the tier, the same way CA104's dependency on the sensitive-action authentication context is confirmed before enabling it.

## Enhanced review — 18 controls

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

## Drift — 40 controls

The drift template contains all 22 Business Premium controls and the following 18 high-value Core controls:

`AuditLog`, `FormsPhishingProtection`, `DisableGuestDirectory`, `laps`, `PasswordExpireDisabled`, `EnableFIDO2`, `DisableTenantCreation`, `DisableAppCreation`, `AuthMethodsSettings`, `EnableMailboxAuditing`, `SpoofWarn`, `AddDKIM`, `AddDMARCToMOERA`, `TeamsZAP`, `TeamsMeetingVerification`, `SPDisallowInfectedFiles`, `SPAzureB2B`, and `DefaultSharingLink`.

This keeps the single drift template at CIPP's 40-control recommendation exactly. `RotateDKIM` and `PWdisplayAppInformationRequiredState` were dropped from the drift subset (they're still enforced and reported by the Core standards template) to make room for the four new Business Premium controls without exceeding the limit — they were judged the lowest drift-signal items in the original 20: DKIM rotation is an automatic background process once `AddDKIM` is on, and app-info display during MFA prompts is cosmetic rather than security-critical. The remaining Core controls continue to be enforced and reported by the Core standards template but are omitted from drift to keep its signal focused.

# Standards matrix

## Core foundation — 27 controls

| Area | CIPP standards | Shoothill intent |
|---|---|---|
| Audit and reporting | `AuditLog`, `AnonReportDisable` | Preserve named, searchable audit evidence |
| Identity foundation | `DisableGuestDirectory`, `laps`, `PasswordExpireDisabled`, `EnableFIDO2`, `TAP`, `PWdisplayAppInformationRequiredState`, `DisableTenantCreation`, `DisableAppCreation`, `AuthMethodsSettings` | Passwordless-ready identity hygiene and reduced tenant/app sprawl |
| Exchange | `EnableMailboxAuditing`, `EnableMailTips`, `SpoofWarn`, `AddDKIM`, `RotateDKIM`, `AddDMARCToMOERA`, `DisableTNEF`, `GlobalQuarantineNotifications` | Auditable mailboxes, visible external mail, domain authentication, and usable quarantine notifications |
| Microsoft 365 and Teams | `FormsPhishingProtection`, `TeamsZAP`, `TeamsMeetingVerification`, `TeamsGuestAccess` | Protect collaboration while retaining legitimate guest delivery |
| SharePoint | `SPDisallowInfectedFiles`, `SPAzureB2B`, `DefaultSharingLink`, `DisableAdditionalStorageProviders` | Signed-in B2B sharing, direct links, malware controls, and reduced data egress |

## Business Premium security — 18 controls

| Area | CIPP standards | Shoothill intent |
|---|---|---|
| Identity and legacy access | `DisableBasicAuthSMTP`, `OauthConsent` | Remove legacy SMTP authentication and require controlled app consent |
| Exchange account hygiene | `EXODisableAutoForwarding`, `SafeSendersDisable`, `DisableSharedMailbox`, `DisableResourceMailbox` | Reduce exfiltration and persistence paths; disable sign-in for non-user mailboxes |
| SharePoint guest lifecycle | `DisableSharePointLegacyAuth`, `SPExternalUserExpiration`, `SPEmailAttestation` | Modern authentication and time-bound external access |
| Intune | `intuneRequireMFA`, `intuneDeviceReg`, `IntuneComplianceSettings` | MFA on registration, reasonable device count, and fail-closed compliance evaluation |
| Defender for Office 365 P1 | `AntiPhishPolicy`, `SafeAttachmentPolicy`, `SafeLinksPolicy` | Balanced anti-phishing, dynamic attachment delivery, and no Safe Links click-through |
| Exchange Online Protection | `MalwareFilterPolicy`, `EmptyFilterIPAllowList` | Quarantine malware and prevent broad IP allow-list bypasses |
| M365 web storage | `RestrictThirdPartyStorageServices` | Reduce unmanaged storage integrations in Microsoft 365 web apps |

## Enhanced review — 13 controls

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

## Drift — 38 controls

The drift template contains all 18 Business Premium controls and the following 20 high-value Core controls:

`AuditLog`, `FormsPhishingProtection`, `DisableGuestDirectory`, `laps`, `PasswordExpireDisabled`, `EnableFIDO2`, `PWdisplayAppInformationRequiredState`, `DisableTenantCreation`, `DisableAppCreation`, `AuthMethodsSettings`, `EnableMailboxAuditing`, `SpoofWarn`, `AddDKIM`, `RotateDKIM`, `AddDMARCToMOERA`, `TeamsZAP`, `TeamsMeetingVerification`, `SPDisallowInfectedFiles`, `SPAzureB2B`, and `DefaultSharingLink`.

This keeps the single drift template below CIPP's 40-control recommendation. The remaining Core controls continue to be enforced and reported by the Core standards template but are omitted from drift to keep its signal focused.

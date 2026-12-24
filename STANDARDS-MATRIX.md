# Standards matrix

## Core foundation — 37 controls

| Area | CIPP standards | Shoothill intent |
|---|---|---|
| Audit and reporting | `AuditLog`, `AnonReportDisable` | Preserve named, searchable audit evidence |
| Identity foundation | `DisableGuestDirectory`, `laps`, `PasswordExpireDisabled`, `EnableFIDO2`, `TAP`, `PWdisplayAppInformationRequiredState`, `DisableTenantCreation`, `DisableAppCreation`, `AuthMethodsSettings`, `AuthMethodsPolicyMigration`, `AuthenticationMethods` | Passwordless-ready identity hygiene, completed modern-method migration, explicit Microsoft Authenticator coverage, and reduced tenant/app sprawl |
| Exchange | `EnableMailboxAuditing`, `EnableMailTips`, `SpoofWarn`, `AddDKIM`, `RotateDKIM`, `AddDMARCToMOERA`, `DisableTNEF`, `GlobalQuarantineNotifications`, `UserSubmissions`, `LegacyEmailReportAddins` | Auditable mailboxes, visible external mail, domain authentication, daily quarantine notices, and the supported Outlook reporting workflow |
| Microsoft 365 and Teams | `FormsPhishingProtection`, `TeamsZAP`, `TeamsMeetingVerification`, `TeamsGuestAccess`, `TeamsDisableResourceAccounts` | Protect collaboration while retaining legitimate guest delivery and blocking interactive sign-in on Teams resource accounts |
| SharePoint | `SPDisallowInfectedFiles`, `SPAzureB2B`, `DefaultSharingLink`, `DisableAdditionalStorageProviders`, `SPDisableStoreAccess`, `SPOVersionControl`, `SPDisableCustomScripts`, `DisableUserSiteCreate` | Signed-in B2B sharing, direct links, malware controls, governed apps/versioning, reduced data egress, and less ungoverned site/script sprawl |
| Exchange access hygiene | `DisableExchangeOnlinePowerShell` | Removes EXO PowerShell access nobody but admins needs. CIPP leaves alone anyone with an active Entra role assignment, direct or through a group. An administrator whose role is only eligible in PIM, and not active when the standard runs, is treated as an ordinary user and loses it |

## Business Premium security — 23 controls

| Area | CIPP standards | Shoothill intent |
|---|---|---|
| Identity and legacy access | `DisableBasicAuthSMTP`, `OauthConsent`, `EnableAppConsentRequests`, `DisableQRCodePin`, `GuestInvite`, `DisableSelfServiceLicenses` | Remove legacy SMTP authentication and the QR code PIN sign-in method, pair blocked user consent with a Cloud Application Administrator review workflow, narrow who can invite guests, and stop self-service licence/trial sprawl |
| Exchange account hygiene | `EXODisableAutoForwarding`, `EXOOutboundSpamLimits`, `DisableSharedMailbox`, `DisableResourceMailbox` | Reduce exfiltration and persistence paths, contain compromised senders, and disable sign-in for non-user mailboxes |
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

The Education tier deliberately excludes `AntiPhishPolicy`, `SafeAttachmentPolicy`, and `SafeLinksPolicy` because the configured options require Defender for Office 365; all four Intune controls because A1 users do not have tenant-wide Intune coverage; and `DisableResourceMailbox`, which blocks sign-in on every unlicensed room and equipment mailbox account, until a school's own use of those accounts has been checked. CIPP leaves licensed accounts such as Teams Rooms alone. It also excludes `SafeSendersDisable` because CIPP's report action cannot inventory existing Safe Senders while remediation clears the list for every mailbox, and `DisableQRCodePin` because QR Code authentication is a supported Education/shared-device workflow. Those two controls require separate customer approval and validation rather than generic Education enforcement.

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

## Drift — 39 controls

The drift template contains all 23 Business Premium controls and the following 16 high-value Core controls:

`AuditLog`, `FormsPhishingProtection`, `DisableGuestDirectory`, `laps`, `PasswordExpireDisabled`, `EnableFIDO2`, `DisableTenantCreation`, `DisableAppCreation`, `AuthMethodsSettings`, `EnableMailboxAuditing`, `SpoofWarn`, `AddDKIM`, `AddDMARCToMOERA`, `TeamsZAP`, `SPDisallowInfectedFiles`, and `DefaultSharingLink`.

This keeps each drift template to 40 controls. The ceiling is this repository's own; CIPP's documentation gives no limit. All Business Premium controls take priority in drift because that tier owns the highest-risk mail, app-consent, Defender, Intune, and external-collaboration settings. Lower-signal Core controls, including Teams meeting CAPTCHA and SharePoint B2B integration, remain checked by the full Core template but are omitted from drift to preserve the cap.

The current drift pair is Business Premium-specific and must not be assigned to Education tenants. Until a dedicated Education drift design exists, recurring Education review uses the report-only Education standards template.

## Design decisions

- Business Premium is the default security tier because it provides Entra ID P1, Intune, and Defender for Office 365 Plan 1 capabilities used by the templates.
- Education A1-A3 is a mutually exclusive security-layer alternative for mixed Education tenants. It uses Exchange Online Protection and baseline tenant controls, and deliberately excludes Defender for Office 365, tenant-wide Intune enforcement, resource-mailbox sign-in changes, blind Safe Senders clearing, and QR Code authentication changes.
- Guest access remains available for normal Teams and SharePoint project collaboration, but directory visibility, sharing-link defaults, guest expiry, reauthentication, and infected-file handling are controlled.
- Disruptive choices such as disabling SMS/voice/email authentication, blocking personal-device enrolment, restricting unmanaged sync, forcing private groups, and limiting external sharing remain report-only.
- Drift begins in observation mode. `autoRemediate` is explicitly `false` for every drift control, preventing an unexpected tenant change during the burn-in period.
- Authentication methods stay cleanly split: the Core tier checks Microsoft Authenticator, FIDO2, TAP, system-preferred MFA, and prompt hardening, while disruptive removal of SMS, voice, and email remains in Enhanced.
- The anti-spam policy remains Enhanced Report-only because a named custom policy can overlap a tenant's existing Standard/Strict preset security policies.
- Outbound spam limits are standardized, but the separate outbound-spam notification control remains excluded until Shoothill supplies a real monitored mailbox; the templates never embed a guessed address.
- Safe Documents is not placed in the Business Premium template because Microsoft does not include it in Defender for Office 365 Plan 1 or Plan 2. It appears only in the enhanced review template.
- Conditional Access is kept in the separate `TJKANZLER/ConditionalAccessBaseline` repository. CIPP assigns local template identifiers during community import, so this repository does not guess a non-portable `ConditionalAccessTemplate` RowKey.
- Every single-choice dropdown setting is stored as `{ label, value }`, the shape CIPP's own editor saves. Several CIPP standards read only `.value` and quietly fall back to their own default when given a bare string, so the validator rejects a bare value.
- `AddDMARCToMOERA` is always `Report`, including in the Core remediation template. CIPP has no remediation for it, so `Remediate` could only ever report.
- `SafeSendersDisable` is intentionally never used: remediation clears the Safe Senders list of every mailbox on every run with no export or undo, and CIPP's report result for it is always compliant, so it cannot be previewed or monitored.
- `Disablex509Certificate` is intentionally never used: the Shoothill Conditional Access baseline explicitly allows certificate-based authentication as an accepted phishing-resistant MFA method for administrators, and disabling it tenant-wide here would silently break that.
- `DisableSecurityGroupUsers` is intentionally never used: CIPP's own catalog documents that it also breaks Teams self-service creation for ordinary users, which is too disruptive for a standards suite that otherwise keeps everyday collaboration working.
- Device-join and device-registration restrictions (`intuneRestrictUserDeviceJoin`, `intuneRestrictUserDeviceRegistration`), Exchange Web Services removal (`DisableEWS`), Direct Send lockdown (`EXODirectSend`), and the Defender for Endpoint compliance connector (`DefenderCompliancePolicy`) stay in the Enhanced Report-only tier rather than Business Premium: each has a documented way to break a normal workflow (self-service device provisioning, legacy backup/add-in tooling, scan-to-email, or Microsoft's forced device-block coupling) that needs per-tenant validation first.

## Left out on purpose

- Security Defaults and per-user MFA because Shoothill uses Conditional Access.
- P2 user/sign-in risk standards because the Shoothill CA baseline owns those policies and Business Premium does not include Entra ID P2.
- Automatic guest deletion because project retention and legal requirements vary by customer.
- Tenant-wide guest disablement because Shoothill customers commonly use Teams and SharePoint B2B collaboration.
- Anonymous-link and unmanaged-device blocking because customer collaboration and BYOD models differ.
- Custom password lists, allowed domains, IP ranges, app IDs, contacts, branding, and Autopilot profiles because those are tenant data.
- Automatic stale-device deletion; the enhanced template disables after 90 days but sets deletion to `0`.
- Defender for Office 365 and tenant-wide Intune controls from the Education A1-A3 tier because mixed A1/A3 assignment does not license every affected user for those benefits.
- Resource-mailbox sign-in enforcement from the Education A1-A3 tier because Education tenants can contain licensed Teams Rooms and other interactive service accounts.
- `DisableQRCodePin` from the Education A1-A3 tier because Microsoft supports QR Code authentication for qualifying Education users and shared devices. Disable it separately only where the customer has confirmed that workflow is not required.
- The existing drift templates from Education assignments because their 39 controls are explicitly composed from Core and Business Premium, including licence-gated and Education-excluded controls. Education uses its report-only standards template until a dedicated drift template exists.
- `DisableM365GroupUsers` for the same reason as `DisableSecurityGroupUsers`; it can be reconsidered individually if a customer wants that trade-off.

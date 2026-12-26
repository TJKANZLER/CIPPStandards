# Standards matrix

## Core foundation — 42 controls

| Area | CIPP standards | Shoothill intent |
|---|---|---|
| Audit and reporting | `AuditLog`, `AnonReportDisable` | Preserve named, searchable audit evidence |
| Identity foundation | `DisableGuestDirectory`, `laps`, `PasswordExpireDisabled`, `EnableFIDO2`, `TAP`, `PWdisplayAppInformationRequiredState`, `DisableTenantCreation`, `DisableAppCreation`, `AuthMethodsSettings`, `AuthMethodsPolicyMigration`, `AuthenticationMethods`, `AdminSSPR` | Passwordless-ready identity hygiene, completed modern-method migration, explicit Microsoft Authenticator coverage, reduced tenant/app sprawl, and no self-service password reset for administrators |
| Sign-in page | `PhishProtection` | Warns the user when the Microsoft sign-in page they are looking at is a copy on another address |
| Exchange | `EnableMailboxAuditing`, `EnableMailTips`, `SpoofWarn`, `AddDKIM`, `RotateDKIM`, `AddDMARCToMOERA`, `DisableTNEF`, `GlobalQuarantineNotifications`, `UserSubmissions`, `LegacyEmailReportAddins` | Auditable mailboxes, visible external mail, domain authentication, daily quarantine notices, and the supported Outlook reporting workflow |
| Microsoft 365 and Teams | `FormsPhishingProtection`, `TeamsZAP`, `TeamsMeetingVerification`, `TeamsGuestAccess`, `TeamsDisableResourceAccounts`, `TeamsGlobalMeetingPolicy`, `TeamsExternalFileSharing`, `TeamsChatProtection` | Protect collaboration while retaining legitimate guest delivery and blocking interactive sign-in on Teams resource accounts. Meetings: only people in the organisation skip the lobby, and nobody outside it can start a meeting or take control of a shared screen. Teams chat scans links and blocks dangerous file types. Third-party storage (Google Drive, ShareFile, Box, Dropbox, Egnyte) is not offered in Teams |
| SharePoint | `SPDisallowInfectedFiles`, `SPAzureB2B`, `DefaultSharingLink`, `DisableAdditionalStorageProviders`, `SPDisableStoreAccess`, `SPOVersionControl`, `SPDisableCustomScripts`, `DisableUserSiteCreate` | Signed-in B2B sharing, direct links, malware controls, governed apps/versioning, reduced data egress, and less ungoverned site/script sprawl |
| Exchange access hygiene | `DisableExchangeOnlinePowerShell` | Removes EXO PowerShell access nobody but admins needs. CIPP leaves alone anyone with an active Entra role assignment, direct or through a group. An administrator whose role is only eligible in PIM, and not active when the standard runs, is treated as an ordinary user and loses it |

## Business Premium security — 26 controls

| Area | CIPP standards | Shoothill intent |
|---|---|---|
| Identity and legacy access | `DisableBasicAuthSMTP`, `OauthConsent`, `EnableAppConsentRequests`, `DisableQRCodePin`, `GuestInvite`, `DisableSelfServiceLicenses`, `CustomBannedPasswordList` | Remove legacy SMTP authentication and the QR code PIN sign-in method, pair blocked user consent with a Cloud Application Administrator review workflow, narrow who can invite guests, stop self-service licence/trial sprawl, and switch on the custom banned password list with a neutral starter list |
| Exchange account hygiene | `EXODisableAutoForwarding`, `EXOOutboundSpamLimits`, `DisableSharedMailbox`, `DisableResourceMailbox` | Reduce exfiltration and persistence paths, contain compromised senders, and disable sign-in for non-user mailboxes |
| SharePoint guest lifecycle | `DisableSharePointLegacyAuth`, `SPExternalUserExpiration`, `SPEmailAttestation` | Modern authentication and time-bound external access |
| Intune | `intuneRequireMFA`, `intuneDeviceReg`, `IntuneComplianceSettings`, `intuneDeviceRegLocalAdmins`, `intuneDeviceRetirementDays` | MFA on registration, reasonable device count, fail-closed compliance evaluation, no standing local-admin rights for users who join their own device, and devices hidden from Intune after 90 days without a check-in |
| Browser phishing protection | `DeployCheckChromeExtension` | Installs the Check by CyberDrain extension in Chrome and Edge on every Windows device in Intune. It blocks pages that imitate the Microsoft sign-in page and reports what it blocks to CIPP |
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

The Education tier deliberately excludes `AntiPhishPolicy`, `SafeAttachmentPolicy`, and `SafeLinksPolicy` because the configured options require Defender for Office 365; all six Intune controls, including `intuneDeviceRetirementDays` and `DeployCheckChromeExtension`, because A1 users do not have tenant-wide Intune coverage; `CustomBannedPasswordList` because it needs Entra ID P1 for every user it protects; and `DisableResourceMailbox`, which blocks sign-in on every unlicensed room and equipment mailbox account, until a school's own use of those accounts has been checked. CIPP leaves licensed accounts such as Teams Rooms alone. It also excludes `SafeSendersDisable` because CIPP's report action cannot inventory existing Safe Senders while remediation clears the list for every mailbox, and `DisableQRCodePin` because QR Code authentication is a supported Education/shared-device workflow. Those two controls require separate customer approval and validation rather than generic Education enforcement.

## Enhanced review — 24 controls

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
| `DisableInactiveUsers` | Blocks sign-in for every cloud-only member whose last successful sign-in was more than 180 days ago. An account that has never signed in is left alone. Emergency-access accounts and service accounts that signed in once are exactly what it catches, so the report needs a person to read it |
| `DisableGuests` | Blocks sign-in for guests who have not signed in for 90 days. Deletion is off and guests who never accepted their invitation are left alone |
| `TeamsEmailIntegration` | Switches off channel email addresses. Alerts, scanners and suppliers that email a Teams channel stop arriving |
| `DisableExternalCalendarSharing` | Stops users sharing their calendar with people outside the organisation |

## Design decisions

- Business Premium is the default security tier because it provides Entra ID P1, Intune, and Defender for Office 365 Plan 1 capabilities used by the templates.
- Education A1-A3 is a mutually exclusive security-layer alternative for mixed Education tenants. It uses Exchange Online Protection and baseline tenant controls, and deliberately excludes Defender for Office 365, tenant-wide Intune enforcement, resource-mailbox sign-in changes, blind Safe Senders clearing, and QR Code authentication changes.
- `TeamsGlobalMeetingPolicy` sets the tenant's default (Global) meeting policy and does not follow every CIS value. Enforced: anonymous users cannot start a meeting, only people in the organisation skip the lobby (guests, other organisations and dial-in callers wait), and external participants cannot give or request control. Left usable on purpose, against CIPP's CIS-recommended value: people without a Teams account can still join, meeting chat stays on for everyone, anyone can present, and colleagues can still give each other control. External meeting chat and cloud recording are not managed: the tenant keeps what it has.
- `TeamsGlobalMeetingPolicy` is written with every switch stated. CIPP rewrites the whole policy and treats a switch that is missing as off, so the validator fails if one is left out.
- `AdminSSPR` switches self-service password reset off for administrators. Microsoft fixes the reset policy for administrators: it accepts an email address and a phone number as its two proofs and does not follow the tenant's Authentication methods policy, so it can be weaker than the sign-in rules Conditional Access applies to the same administrator. An administrator who forgets a password is reset by another administrator or by Shoothill.
- `PhishProtection` adds a small style rule to the tenant's sign-in page. It loads an image from CyberDrain's `clone.cipp.app` service, which shows a warning when the page is being served from anywhere other than Microsoft and raises an alert in CIPP. Any existing sign-in page styling is kept. CIPP's classic catalog offers only Remediate for this control; in Baselines it reports like any other.
- `DeployCheckChromeExtension` is assigned to all devices rather than left unassigned. CIPP deletes and recreates the app whenever its settings change and only puts back an assignment it made itself, so a hand-made assignment in Intune would be lost without warning. Branding, webhook and domain lists are tenant data and are not set.
- `CustomBannedPasswordList` carries 28 neutral words: common defaults, seasons, months and days. Microsoft's guidance is that this list is for an organisation's own terms, on top of Microsoft's global list of common weak passwords, so the starter words mainly switch the check on and hold the place for the tenant's own words. CIPP only ever adds words, so company, product and place names added in Entra stay. No customer word belongs in this repository.
- `DisableInactiveUsers` and `DisableGuests` sit in Enhanced, never in a tier that is enforced in bulk. The classic standard has no exclusions; Baselines adds an excluded-users setting for members, which is filled in per tenant in CIPP.
- Guest access remains available for normal Teams and SharePoint project collaboration, but directory visibility, sharing-link defaults, guest expiry, reauthentication, and infected-file handling are controlled.
- Disruptive choices such as disabling SMS/voice/email authentication, blocking personal-device enrolment, restricting unmanaged sync, forcing private groups, and limiting external sharing remain report-only.
- There is one template per tier, with no report-only copies and no drift templates. CIPP Baselines brings every control in with automatic fixing off, so the same baseline first reports and later enforces.
- `Remediate` on a control marks it as one meant to be enforced. It has no effect while the template is brought into Baselines as report-only.
- Authentication methods stay cleanly split: the Core tier checks Microsoft Authenticator, FIDO2, TAP, system-preferred MFA, and prompt hardening, while disruptive removal of SMS, voice, and email remains in Enhanced.
- The anti-spam policy remains Enhanced Report-only because a named custom policy can overlap a tenant's existing Standard/Strict preset security policies.
- Outbound spam limits are standardized, but the separate outbound-spam notification control remains excluded until Shoothill supplies a real monitored mailbox; the templates never embed a guessed address.
- Safe Documents is not placed in the Business Premium template because Microsoft does not include it in Defender for Office 365 Plan 1 or Plan 2. It appears only in the enhanced review template.
- Conditional Access is kept in the separate `TJKANZLER/ConditionalAccessBaseline` repository. CIPP assigns local template identifiers during community import, so this repository does not guess a non-portable `ConditionalAccessTemplate` RowKey.
- Every single-choice dropdown setting is stored as `{ label, value }`, the shape CIPP's own editor saves. Several CIPP standards read only `.value` and quietly fall back to their own default when given a bare string, so the validator rejects a bare value.
- `AddDMARCToMOERA` is always `Report`, including in the Core template. CIPP cannot fix it, so `Remediate` could only ever report.
- `SafeSendersDisable` is intentionally never used: remediation clears the Safe Senders list of every mailbox on every run with no export or undo, and CIPP's report result for it is always compliant, so it cannot be previewed or monitored.
- `Disablex509Certificate` is intentionally never used: the Shoothill Conditional Access baseline explicitly allows certificate-based authentication as an accepted phishing-resistant MFA method for administrators, and disabling it tenant-wide here would silently break that.
- `DisableSecurityGroupUsers` is intentionally never used: CIPP's own catalog documents that it also breaks Teams self-service creation for ordinary users, which is too disruptive for a standards suite that otherwise keeps everyday collaboration working.
- Device-join and device-registration restrictions (`intuneRestrictUserDeviceJoin`, `intuneRestrictUserDeviceRegistration`), Exchange Web Services removal (`DisableEWS`), Direct Send lockdown (`EXODirectSend`), and the Defender for Endpoint compliance connector (`DefenderCompliancePolicy`) stay in the Enhanced Report-only tier rather than Business Premium: each has a documented way to break a normal workflow (self-service device provisioning, legacy backup/add-in tooling, scan-to-email, or Microsoft's forced device-block coupling) that needs per-tenant validation first.

## Left out on purpose

- Security Defaults and per-user MFA because Shoothill uses Conditional Access.
- P2 user/sign-in risk standards because the Shoothill CA baseline owns those policies and Business Premium does not include Entra ID P2.
- Automatic guest deletion because project retention and legal requirements vary by customer. `DisableGuests` is report-only with deletion set to `0`.
- Blocking guest access altogether because Shoothill customers commonly use Teams and SharePoint B2B collaboration.
- Anonymous-link and unmanaged-device blocking because customer collaboration and BYOD models differ.
- Tenant-specific banned password words, allowed domains, IP ranges, app IDs, contacts, branding, and Autopilot profiles because those are tenant data.
- The CIS values that stop people without a Teams account joining a meeting, switch meeting chat off for them, limit presenting to the organiser and switch recording off, because each breaks ordinary meetings with customers and suppliers.
- Automatic stale-device deletion; the enhanced template disables after 90 days but sets deletion to `0`.
- Defender for Office 365 and tenant-wide Intune controls from the Education A1-A3 tier because mixed A1/A3 assignment does not license every affected user for those benefits.
- Resource-mailbox sign-in enforcement from the Education A1-A3 tier because Education tenants can contain licensed Teams Rooms and other interactive service accounts.
- `DisableQRCodePin` from the Education A1-A3 tier because Microsoft supports QR Code authentication for qualifying Education users and shared devices. Disable it separately only where the customer has confirmed that workflow is not required.
- `DisableM365GroupUsers` for the same reason as `DisableSecurityGroupUsers`; it can be reconsidered individually if a customer wants that trade-off.
- A mail flow rule that blocks automatic forwarding to outside addresses. `EXODisableAutoForwarding` in Business Premium and Education already blocks it in the outbound spam policy, and that covers forwarding set on the mailbox as well as forwarding by an Inbox rule. Microsoft documents that a mail flow rule does not see forwarding set on the mailbox, so a rule would be the weaker control, and it would be a second place to record every approved exception. CIPP ships such a rule as a built-in template for a tenant that wants its own wording in the bounce message.
- The email signature rule from every tier. It is a customer's choice, not a security control, so it is deployed per customer. See `EMAIL-SIGNATURE.md`.

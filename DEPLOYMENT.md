# Shoothill deployment and drift runbook

## 1. Prepare

Before assignment, record the tenant's licences, accepted domains, current forwarding use, SMTP AUTH dependencies, app-consent process, shared/resource mailbox sign-in state, guest-sharing requirements, Intune enrolment model, third-party storage integrations, and the Billing Administrator GDAP role needed for `DisableSelfServiceLicenses`.

Also identify the monitored security mailbox that should eventually receive outbound-spam alerts. `OutBoundSpamAlert` is intentionally not embedded until that address is provided; a placeholder or unmonitored address would create false assurance.

Deploy the Shoothill Conditional Access baseline separately. In particular, complete emergency-access testing, MFA registration, Conditional Access report-only analysis, and GDAP/CIPP service-provider exclusions before enforcing authentication changes.

## 2. Import safely

Import all ten templates from `TJKANZLER/CIPPStandards`. They arrive with the placeholder target `Template Tenant`, empty exclusions, and manual execution enabled. Import alone does not modify tenants.

When a template file later changes in the repository, CIPP's import keeps only the tenant assignment and tenant exclusions of the stored template. A control promoted to `Remediate`, the run-on-schedule setting, and drift alert or auto-remediation settings edited in CIPP are all replaced by the repository version. Keep per-tenant variations in a separate tenant-specific template.

The five templates prefixed `SHOOTHILL | Report Only` mirror their five originals. Assign only one version of each tier to a tenant. Use a report-only template when CIPP must assess desired-state deviations without changing tenant configuration. Although the original Enhanced and Drift templates were already report-only, their prefixed copies keep the observation-only suite separately identifiable.

Create the Shoothill tenant groups in CIPP, then map:

| CIPP tenant group | Templates |
|---|---|
| Core | Core foundation remediation **or** Core foundation report-only |
| Business Premium | Matching-posture Core + Business Premium templates |
| Education A1-A3 | Matching-posture Core + Education A1-A3 templates; do not also assign Business Premium |
| Enhanced Approved | Enhanced controls promoted individually after approval |
| Standards Exceptions | Exclude from the affected template while an exception is active |

Avoid assigning two versions of the same Shoothill template to one tenant. CIPP gives more specific tenant targeting precedence and uses the newer template when specificity is equal, which can hide accidental duplicates.

## 3. Pilot Core

1. Select one internal or low-complexity tenant.
2. Run the Core template manually.
3. Review the CIPP standards result and service health.
4. Validate guest access, Forms, mail tips, external-mail marking, quarantine notifications, Outlook's built-in Report button, DKIM status, Teams meetings/resource accounts, and SharePoint sharing/version control.
5. Resolve expected exceptions in CIPP; do not edit generated JSON per tenant.
6. Expand to the Core tenant group only after a clean pilot.

Remediation sets each control to the template's value whichever direction that is from the tenant's current setting. Check these Core effects before the first remediation run:

- `DefaultSharingLink` sets the default SharePoint and OneDrive link to specific people with view permission.
- `TeamsGuestAccess` turns Teams guest access on if the customer has turned it off.
- `UserSubmissions` enables reporting to Microsoft and clears any custom reporting mailbox addresses already configured.
- `AuthenticationMethods` targets Microsoft Authenticator at all users, replacing any group-scoped targeting.
- `AddDMARCToMOERA` only reports. CIPP cannot create the record, so a missing DMARC record on the `onmicrosoft.com` domain has to be added by hand.

## 4. Pilot Business Premium

Confirm Business Premium or equivalent licences first. Then specifically test:

- SMTP AUTH applications, scanners, and multifunction devices;
- legitimate external forwarding and transport workflows;
- outbound-spam thresholds and the process for unblocking a legitimate sender;
- user app-consent and admin-consent request handling;
- shared and resource mailbox sign-in dependencies;
- Safe Links and Safe Attachments behavior;
- quarantine release and false-positive escalation;
- Intune enrolment MFA, the 20-device ceiling, and the 30-day compliance validity period;
- guest expiry and verification-code reauthentication;
- required third-party storage providers;
- any user relying on QR Code Pin sign-in (frontline/shared-device scenarios) before `DisableQRCodePin` runs;
- confirm the Billing Administrator GDAP role is present before `DisableSelfServiceLicenses` runs, and confirm no legitimate self-service license/trial workflow depends on the current behavior;
- confirm `GuestInvite`'s `adminsGuestInvitersAndAllMembers` value doesn't block a guest-inviting workflow the tenant relies on today.

The named anti-spam policy remains in Enhanced Report-only. Compare it with any Microsoft Standard/Strict preset security policies and existing custom policies before promotion; do not create two competing priority-zero policies.

Before the first Business Premium remediation run, also account for these effects:

- `SafeSendersDisable` clears the Safe Senders list of every mailbox in the tenant on every remediation run. CIPP takes no export and there is no undo, and the control always reports as compliant, so report-only mode gives no preview. Export the junk-email configuration and get customer approval first, or exclude the tenant.
- `AntiPhishPolicy`, `SafeAttachmentPolicy`, `SafeLinksPolicy` and `MalwareFilterPolicy` each create a new policy with the Shoothill name and a rule at priority 0 covering every accepted domain. They do not adopt an existing policy, so they take precedence over the customer's existing custom policies.
- `EmptyFilterIPAllowList` empties the connection-filter IP allow list. Check for third-party mail gateways and phishing-simulation senders that rely on it.
- `intuneRequireMFA` sets the Entra device setting that requires MFA to register or join devices. Microsoft requires that setting to be off once a Conditional Access policy using the Register or join devices user action is enforced, so change this control to `Not required (enforce with Conditional Access)` at the same time as that policy is enforced, not before.
- `GuestInvite` sets who can invite guests to admins, guest inviters and all members. That widens a tenant currently restricted to admins or to nobody.

Run remediation only after exceptions have an owner, reason, approval, and review date.

## 5. Pilot Education A1-A3

Use the Education security layer instead of Business Premium for mixed Office 365 A1 and Microsoft 365 A3 tenants. Start with the report-only copy and validate:

- SMTP AUTH applications, scanners, and multifunction devices;
- legitimate forwarding, outbound-spam thresholds, and sender-unblock procedures;
- the Cloud Application Administrator consent-request review workflow;
- shared-mailbox sign-in dependencies;
- guest expiry, verification-code reauthentication, and guest invitation workflows;
- required third-party storage providers;
- the Billing Administrator GDAP role required by `DisableSelfServiceLicenses`;
- whether mailbox Safe Senders lists need separate review after exporting the existing junk-email configuration;
- whether the customer wants QR Code authentication enabled for shared-device or classroom workflows.

Do not add Defender for Office 365 or tenant-wide Intune controls unless every benefiting user has appropriate licensing. Resource-mailbox sign-in is excluded so Teams Rooms and other service accounts are not disabled. `SafeSendersDisable` is excluded because its report action does not inventory existing entries while remediation clears every mailbox list. `DisableQRCodePin` is excluded because Microsoft supports QR Code authentication for qualifying Education users and shared devices; apply either control separately only after customer approval and a documented rollback/export plan.

## 6. Enable drift

CIPP supports one drift template per tenant. The repository's current drift template is built from Core plus all Business Premium controls, so assign `SHOOTHILL | Drift | Managed Tenant` only after the Core and Business Premium desired state has been accepted. Do not assign either current drift template to an Education tenant. Use the report-only Education standards results for recurring review until a dedicated Education drift template is designed and validated.

Keep all drift entries in `Report` with `autoRemediate: false` for an initial 30-day burn-in. Review deviations at least weekly and classify each as:

- unauthorized drift — remediate and investigate;
- approved exception — document owner and expiry;
- template defect — correct centrally and regenerate;
- licensing or unsupported workload — move the tenant to the correct tier.

After burn-in, Shoothill may enable auto-remediation for a small allow-list of low-risk, well-tested controls. Do not automatically remediate authentication methods, app consent, forwarding, sharing, device enrolment, or Defender policy settings without a change-control decision.

## 7. Enhanced hardening

The Enhanced template is evidence gathering, not a universal service baseline. Obtain explicit customer approval before changing any action from `Report` to `Remediate`. Coordinate unmanaged-device restrictions with Conditional Access so a customer is not unintentionally blocked on both the identity and SharePoint control planes.

Safe Documents is deliberately isolated here because it is not included in Defender for Office 365 Plan 1 or Plan 2. Verify the tenant has a qualifying Microsoft 365 product before enabling that standard.

Before converting any of the following to `Remediate`, complete the specific validation each one needs:

- `intuneRestrictUserDeviceJoin` / `intuneRestrictUserDeviceRegistration` — confirm the tenant provisions every device through Autopilot or another admin-driven path; the default value blocks all user-initiated device join and registration.
- `DisableEWS` — confirm no backup vendor, LOB integration, or Outlook build older than 16.0.19127 depends on Exchange Web Services.
- `EXODirectSend` — test scan-to-email and multifunction-device mail flows the same way SMTP AUTH is tested before Business Premium rollout.
- `DefenderCompliancePolicy` — validate Windows device sync with Defender before setting `windowsDeviceBlockedOnMissingPartnerData`; Microsoft forces this on automatically once `ConnectWindows` is enabled, so a device that hasn't synced yet can be blocked. The template sets only the Windows connector options; CIPP treats every option the template leaves out as off, so a tenant with the Android, iOS or macOS connectors enabled reports as non-compliant and would have them switched off by remediation. Set every connector option explicitly before promoting this control.

## 8. Rollback

CIPP standards are desired-state enforcement, not transactional deployments. Before each rollout, export the affected workload configuration or record it in the change ticket. If a standard causes an incident:

1. remove or exclude the tenant from the template;
2. restore the prior workload value;
3. confirm the standard no longer reapplies;
4. document the exception and review date;
5. update the central template only when the change is valid for the whole Shoothill tier.

## 9. Tenant-specific reporting

Use the same centrally maintained templates for every tenant, but generate and review results tenant by tenant. A useful customer report should include:

| Field | Purpose |
|---|---|
| Control and workload | Identifies the CIPP standard and affected Microsoft 365 service |
| Current and desired state | Shows exactly what was observed and what the Shoothill baseline expects |
| Result | Compliant, deviation, error, not licensed, or not applicable |
| Risk and user impact | Explains why the control matters and what changing it could affect |
| Agreed action | Remediate manually, schedule a change, accept an exception, or investigate |
| Owner and due date | Makes the outcome operationally accountable |
| Exception review date | Prevents permanent undocumented exceptions |

Do not maintain tenant-specific copies of the repository JSON. Store targeting and exclusions in CIPP so central template updates remain consistent across customers.

# How to deploy

These templates run through **Baselines**, which replaced the classic Standards and Drift pages in CIPP 11.6. A baseline only reports until automatic fixing is switched on for a control, so nothing here changes a tenant before step 7.

> Steps 1 to 4 were carried out on our own CIPP (11.6) on 25 December 2026 and went as described. Steps 5 to 10 were written from CIPP's Baselines documentation and source and have not been done here yet. If a screen differs from what is described, follow the screen and correct this guide.

## Before you start

Before assignment, record the tenant's licences, accepted domains, current forwarding use, SMTP AUTH dependencies, app-consent process, shared/resource mailbox sign-in state, guest-sharing requirements, Intune enrolment model, third-party storage integrations, and the Billing Administrator GDAP role needed for `DisableSelfServiceLicenses`.

Also identify the monitored security mailbox that should eventually receive outbound-spam alerts. `OutBoundSpamAlert` is intentionally not embedded until that address is provided; a placeholder or unmonitored address would create false assurance.

Deploy the Shoothill Conditional Access baseline separately. In particular, complete emergency-access testing, MFA registration, Conditional Access report-only analysis, and GDAP/CIPP service-provider exclusions before enforcing authentication changes.

## 1. Get the templates into CIPP

The repository must be registered as a template source. To add it, open **Tools → Catalog**, select **Add Source**, and enter `TJKANZLER/CIPPStandards`.

Then open **Tools → Template Library**, choose the repository under **Community Repository**, leave the branch as `main`, and select **Submit**. CIPP imports the four templates and re-imports them every seven days.

To re-import the same day, open **Tools → Scheduler**, find the task `CIPP Template TJKANZLER/CIPPStandards`, and choose **Run Now** from its actions menu.

They are stored as classic Standards templates, assigned to the placeholder `Template Tenant` and set to run manually. Importing changes no tenant. With Baselines switched on, CIPP hides the Standards pages, but the stored templates are still updated by the weekly import and are what step 3 reads.

## 2. Turn on Baselines (once)

1. Open **CIPP Settings**, select the view name at the top of the page and choose **Features**.
2. Open the actions menu on the **Baselines** row, choose **Enable Feature** and select **Confirm**.
3. Reload the page. **Baselines** now appears under Tenant Administration in place of Standards.

Turning Baselines on hides the classic Standards and Drift pages and stops their scheduled runs. The stored Standards templates are not changed. Turning the feature off again brings the Standards pages and their schedules back as they were.

## 3. Bring the templates into Baselines

Migrating needs permission to edit baselines and access to all tenants.

1. Open **Baselines** and select the **Baselines** tab.
2. Select **Migrate from Standards**. The flyout lists every stored Standards template, with the ones it can convert already ticked. Nothing is changed yet.
3. Leave the four `Shoothill` templates ticked and clear the tick on anything else.
4. Read the notes under each template.
5. Leave **Import everything as report-only (recommended)** switched on. With it off, every Core, Business Premium and Education control starts correcting tenants on the first run.
6. Leave the option about migrated drift templates switched off. There are no drift templates here.
7. Select **Migrate 4 templates**. Each of the four should show **Migrated**, and the list of baselines shows **Report** in the **Remediation** column for each.

Each template becomes a baseline with the same name and the same number of controls: 42, 26, 14 and 24. It has one stage called **Default**, automatic fixing is off on every control, and **Disable Scheduled Runs** is on, so it does nothing until someone runs it. In place of tenants it carries the placeholder `Exported Template`.

A stored template that already has tenants assigned brings them with it. CIPP matches them by tenant ID, so a tenant whose default domain has changed since it was assigned is still found.

Expect these notes in the preview. None needs action:

- on every template, that it was assigned to the `Template Tenant` placeholder and that run-manually was carried over;
- on Core, that `state` was dropped from `AdminSSPR`;
- on Business Premium, that `disableRegisteringUsers` was dropped from `intuneDeviceRegLocalAdmins`;
- on Enhanced, that `disableUserDeviceJoin` and `disableUserDeviceRegistration` were dropped from the two device-restriction controls.

Baselines replaced those three switches with a choice that defaults to no users, which is what the switches were set to. It replaced the `AdminSSPR` setting with a switch that defaults to off, which is what the template asks for. Any other note about a dropped setting or a skipped control is unexpected: stop and check it. `tools/Test-BaselineMigration.ps1` shows the same notes before anything is done in CIPP.

## 4. Assign tenants

For each baseline the tenant needs:

1. Open **Baselines**, open the actions menu on the baseline's row and choose **Edit Baseline**.
2. Under **Assigned Tenants**, pick the tenant or tenant group, then remove `Exported Template`.
3. Check that **Disable Scheduled Runs** is still on and that the stage shows **Auto-remediate (0)**.
4. Select **Save Baseline** and then **Confirm**.

Assigning changes nothing on the tenant. Saving does not start a run, the twice-daily run skips a baseline with **Disable Scheduled Runs** on, and a run corrects only a control that has automatic fixing switched on or that someone has chosen to fix in step 7.

| Baseline | Assign to |
|---|---|
| `Shoothill - Core` | Every managed tenant |
| `Shoothill - Business Premium` | Tenants on Business Premium or equivalent |
| `Shoothill - Education` | Mixed Office 365 A1 / Microsoft 365 A3 tenants, instead of Business Premium |
| `Shoothill - Enhanced` | Only a tenant being assessed for stricter controls |

Give a tenant Business Premium or Education, never both. Use **Excluded Tenants** for a tenant that a group assignment would otherwise include.

## 5. Check a tenant without changing it

1. Open **Baselines**, select the **Alignment** tab, and select the tenant.
2. Select **Run All Assigned Baselines**. With automatic fixing off, a run only compares.
3. When the run has finished, read each control's state in the Tenant View: **Compliant**, **Drift**, **Skipped - No License** and so on. Select a row to see the expected and current values side by side.
4. Select **What-If Report** for a customer-ready preview of what the baselines would change. It can be downloaded as a PDF.

CIPP compares against the data it last collected from the tenant, not the live settings. After changing something in the tenant, run **Refresh CIPPDB Cache** for it from the Tenants page before comparing again.

Agree with the customer what to do about each difference:

- **Accept Deviation** records a difference the tenant is allowed to keep. It asks for a reason, an optional expiry date, and whether to correct the setting when the acceptance runs out.
- **Create Tenant Override** gives one tenant its own value for a control. It asks for a reason and an optional expiry date, and takes effect on the next run.

## 6. Keep checking on a schedule

When the first check looks right, open the baseline in the editor, clear **Disable Scheduled Runs** and select **Save Baseline**. CIPP then checks every assigned tenant twice a day. It still only reports.

## 7. Enforce

Work through the tier's checklist below first. Then choose how far to go:

| To do this | Use |
|---|---|
| Fix one control on one tenant, once | On the control's row in **Alignment**: **Remediate Now** applies it straight away, **Deny & Fix Deviation** on the next run. Neither keeps it fixed, so if the setting drifts again it shows as a new deviation. |
| Keep a control fixed on every tenant in the baseline | **Automatically fix this when the setting drifts** on that control in the baseline editor |
| Enforce a whole tier one tenant at a time | An `Enforce` stage, described next |

To add an `Enforce` stage to a baseline:

1. In the baseline editor, with the **Default** stage open, select **Add Stage** and choose to copy the current stage. Name it `Enforce`.
2. Under **Graduation Conditions**, add **Manual approval by an operator**.
3. In the new stage, choose **Set all standards to** and then **Automatically fix when settings drift**. In Core, switch it back off on `AddDMARCToMOERA`, which CIPP cannot fix.
4. Select **Save Baseline**. Saving never moves a tenant forward.
5. To enforce a tenant, open the **Alignment** tab, select the tenant, and select **Move to next stage** on the baseline's card. The `Enforce` stage applies on the next run.

**Move back a stage** stops the `Enforce` stage applying to that tenant from the next run. Settings already applied stay as they are.

Once a tenant has an override, start runs with **Run All Assigned Baselines** on the **Alignment** tab. **Run Baseline Now** applies that one baseline as it stands and ignores tenant overrides for that run.

Which controls to fix automatically:

| Baseline | Automatic fixing |
|---|---|
| Core | All except `AddDMARCToMOERA` |
| Business Premium | All 26 |
| Education A1-A3 | All 14 |
| Enhanced | None, until a control is approved for that customer (see *Enhanced hardening*). Never use **Set all standards to** on this baseline |

Automatic fixing sets each control to the template's value whichever direction that is from the tenant's current setting, and puts it back after any later manual change.

### Before enforcing Core

Start with one internal or low-complexity tenant. Validate guest access, Forms, mail tips, external-mail marking, quarantine notifications, Outlook's built-in Report button, DKIM status, Teams meetings/resource accounts, and SharePoint sharing/version control.

Check these Core effects first:

- `DefaultSharingLink` sets the default SharePoint and OneDrive link to specific people with view permission.
- `TeamsGuestAccess` turns Teams guest access on if the customer has turned it off.
- `UserSubmissions` enables reporting to Microsoft and clears any custom reporting mailbox addresses already configured.
- `AuthenticationMethods` targets Microsoft Authenticator at all users, replacing any group-scoped targeting.
- `AddDMARCToMOERA` only reports. CIPP cannot create the record, so a missing DMARC record on the `onmicrosoft.com` domain has to be added by hand.
- `TeamsGlobalMeetingPolicy` rewrites the tenant's default meeting policy. Guests, people from other organisations and dial-in callers now wait in the lobby, and an external participant can no longer be given control of a shared screen. Tell the customer before it is enforced, and record a tenant override for one that relies on either. It also switches back on anything the template states as on: joining without a Teams account, meeting chat for everyone, anyone presenting, and colleagues giving each other control. A customer who has deliberately switched one of those off needs a tenant override first.
- `TeamsExternalFileSharing` removes Google Drive, ShareFile, Box, Dropbox and Egnyte from the storage users can add in Teams. Check whether anyone uses one.
- `AdminSSPR` stops administrators resetting their own password. Confirm the tenant has a second administrator or an emergency-access account, and that our partner access can reset an administrator, before it is enforced.
- `PhishProtection` changes the tenant's sign-in page styling. It appends to any styling already there. It needs the CIPP address to be set under **CIPP Settings** and reachable from the internet, because the warning service calls back to it. Tenants without a licence that includes company branding are skipped. After enforcing, open the tenant's sign-in page in a private window and confirm it looks as before.

### Before enforcing Business Premium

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
- confirm `GuestInvite`'s `adminsGuestInvitersAndAllMembers` value doesn't block a guest-inviting workflow the tenant relies on today;
- the Check by CyberDrain browser extension on a pilot group of Windows devices (see below);
- a password change that uses one of the banned words, to confirm it is refused.

The named anti-spam policy stays in Enhanced with automatic fixing off. Compare it with any Microsoft Standard/Strict preset security policies and existing custom policies before switching it on; do not create two competing priority-zero policies.

Before automatic fixing is first switched on, also account for these effects:

- `AntiPhishPolicy`, `SafeAttachmentPolicy`, `SafeLinksPolicy` and `MalwareFilterPolicy` each create a new policy with the Shoothill name and a rule at priority 0 covering every accepted domain. They do not adopt an existing policy, so they take precedence over the customer's existing custom policies.
- `EmptyFilterIPAllowList` empties the connection-filter IP allow list. Check for third-party mail gateways and phishing-simulation senders that rely on it.
- `intuneRequireMFA` sets the Entra device setting that requires MFA to register or join devices. Microsoft requires that setting to be off once a Conditional Access policy using the Register or join devices user action is enforced, so change this control to `Not required (enforce with Conditional Access)` at the same time as that policy is enforced, not before.
- `GuestInvite` sets who can invite guests to admins, guest inviters and all members. That widens a tenant currently restricted to admins or to nobody.
- `DeployCheckChromeExtension` creates an Intune app called `Check by CyberDrain - Browser Extension` and assigns it as required to **all devices**. Every Windows device in Intune then has the extension forced into Chrome and Edge, where it blocks pages that imitate the Microsoft sign-in page. To pilot it first, use **Create Tenant Override** on the control and set **Assign to Custom Group** with the pilot group's name, then remove the override to roll out. Do not assign the app by hand in Intune: CIPP deletes and recreates the app when its settings change, and a hand-made assignment is lost. Where an application-control product is installed, check that it allows the Intune install script.
- `CustomBannedPasswordList` switches on the Entra custom banned password list and adds 28 neutral words. It never removes a word. Add the customer's own words (company, product and place names) in Entra under **Authentication methods → Password protection**; CIPP keeps them.
- `intuneDeviceRetirementDays` sets the Intune device clean-up rule for all platforms to 90 days. A device that has not checked in for 90 days is hidden from the Intune admin centre and its reports. Microsoft documents that nothing is done to the device (no wipe or retire), that it reappears if it checks in before its device certificate expires, and that it stays in Entra ID. If the tenant also has a clean-up rule for one platform, Intune applies whichever has fewer days.

Enforce only after exceptions have an owner, reason, approval, and review date.

### Before enforcing Education A1-A3

Use the Education baseline instead of Business Premium for mixed Office 365 A1 and Microsoft 365 A3 tenants. Validate:

- SMTP AUTH applications, scanners, and multifunction devices;
- legitimate forwarding, outbound-spam thresholds, and sender-unblock procedures;
- the Cloud Application Administrator consent-request review workflow;
- shared-mailbox sign-in dependencies;
- guest expiry, verification-code reauthentication, and guest invitation workflows;
- required third-party storage providers;
- the Billing Administrator GDAP role required by `DisableSelfServiceLicenses`;
- whether mailbox Safe Senders lists need separate review after exporting the existing junk-email configuration;
- whether the customer wants QR Code authentication enabled for shared-device or classroom workflows.

Do not add Defender for Office 365 or tenant-wide Intune controls unless every benefiting user has appropriate licensing. `DisableResourceMailbox` is excluded because it blocks sign-in on every unlicensed room and equipment mailbox account, and a school may sign in to those directly: check before adding it. CIPP leaves licensed accounts such as Teams Rooms alone. `SafeSendersDisable` is excluded because its report does not inventory existing entries while fixing it clears every mailbox list. `DisableQRCodePin` is excluded because Microsoft supports QR Code authentication for qualifying Education users and shared devices; apply either control separately only after customer approval and a documented rollback/export plan.

## 8. Enhanced hardening

The Enhanced baseline is evidence gathering, not a universal service baseline. Obtain explicit customer approval before switching automatic fixing on for any of its controls. Coordinate unmanaged-device restrictions with Conditional Access so a customer is not unintentionally blocked on both the identity and SharePoint control planes.

Safe Documents is deliberately isolated here because it is not included in Defender for Office 365 Plan 1 or Plan 2. Verify the tenant has a qualifying Microsoft 365 product before enabling that standard.

Before switching automatic fixing on for any of the following, complete the specific validation each one needs:

- `DisableInactiveUsers` — read the report first. It lists every cloud-only member who has not signed in for 180 days, including accounts that have never signed in. Emergency-access accounts, service accounts and staff on long leave all appear. The control must not be switched on for a tenant until every account that has to stay enabled is excluded. CIPP 11.6.1 gives the control an excluded-users setting in Baselines for this; if the control in the baseline editor does not offer it, leave automatic fixing off and act on the report by hand. An account an administrator re-enabled in the last seven days is left alone. Accounts synced from on-premises Active Directory are always skipped.
- `DisableGuests` — read the report with the customer. Blocking a guest stops their access to every team and shared file. Deletion is off in the template; leave it off.
- `TeamsEmailIntegration` — list what emails a Teams channel today: alerts, scanners, forwarded mail, suppliers. All of it stops.
- `DisableExternalCalendarSharing` — check for users who share a calendar with someone outside the organisation, such as an external assistant or a partner firm.

- `intuneRestrictUserDeviceJoin` / `intuneRestrictUserDeviceRegistration` — confirm the tenant provisions every device through Autopilot or another admin-driven path; the default value blocks all user-initiated device join and registration.
- `DisableEWS` — confirm no backup vendor, LOB integration, or Outlook build older than 16.0.19127 depends on Exchange Web Services.
- `EXODirectSend` — test scan-to-email and multifunction-device mail flows the same way SMTP AUTH is tested before Business Premium rollout.
- `DefenderCompliancePolicy` — validate Windows device sync with Defender before setting `windowsDeviceBlockedOnMissingPartnerData`; Microsoft forces this on automatically once `ConnectWindows` is enabled, so a device that hasn't synced yet can be blocked. The template sets only the Windows connector options; CIPP treats every option the template leaves out as off, so a tenant with the Android, iOS or macOS connectors enabled reports as non-compliant and would have them switched off by automatic fixing. Set every connector option explicitly before switching it on for this control.

## 9. When a template changes in this repository

The weekly import updates the stored Standards template, not the baseline. **Run Now** in step 1 imports a change the same day. To bring the change across, select **Migrate from Standards** again: a template that has changed shows **Will update**, and **Updated** once it is done.

Updating keeps the deviations already accepted or denied, and nothing else. CIPP rebuilds the baseline from the stored template, so it comes back as it first arrived: one **Default** stage, automatic fixing off on every control, the `Enforce` stage gone, and the tenants reset to the ones on the stored template. Tenants picked in the baseline editor are not on the stored template, so the baseline comes back with `Exported Template`, and nothing is checked or fixed on any tenant until they are assigned again.

So for a small change, make the same edit in the baseline editor and clear that template's tick. Update a baseline in full only when the change is too large to repeat by hand, and note its tenants and automatic-fixing choices first.

A template that has changed is ticked for update every time the flyout is opened, whoever opens it and for whatever reason. Clear the tick unless the update is meant.

## 10. Roll back

A baseline is desired-state enforcement, not a transactional deployment. Before enforcing, export the affected workload configuration or record it in the change ticket. If a control causes an incident:

1. On the **Alignment** tab, use **Move back a stage** for the tenant, or switch automatic fixing off on the control in the baseline editor. For one tenant only, use **Create Tenant Override** or add the tenant to **Excluded Tenants**.
2. Restore the prior workload value by hand. CIPP does not put a setting back.
3. Run the baseline and confirm the control is no longer corrected.
4. Record the exception and its review date.
5. Update the template here only when the change is valid for the whole tier.

To go back to classic Standards altogether, disable the **Baselines** feature under **CIPP Settings → Features**. The Standards pages and their schedules return as they were.

## 11. Report per tenant

Use the same centrally maintained baselines for every tenant, but review results tenant by tenant. The **What-If Report** gives the customer-facing preview. A useful customer report should include:

| Field | Purpose |
|---|---|
| Control and workload | Identifies the CIPP standard and affected Microsoft 365 service |
| Current and desired state | Shows exactly what was observed and what the Shoothill baseline expects |
| Result | Compliant, deviation, error, not licensed, or not applicable |
| Risk and user impact | Explains why the control matters and what changing it could affect |
| Agreed action | Remediate manually, schedule a change, accept an exception, or investigate |
| Owner and due date | Makes the outcome operationally accountable |
| Exception review date | Prevents permanent undocumented exceptions |

Do not maintain tenant-specific copies of the repository JSON. Keep targeting, accepted deviations and tenant overrides in CIPP so central template updates stay consistent across customers.

# How to deploy

These templates run through **Baselines**, which replaced the classic Standards and Drift pages in CIPP 11.6. A baseline only reports until automatic fixing is switched on for a control, so nothing here changes a tenant before step 7.

> Steps 1 to 4 have been carried out on our own CIPP (11.6): steps 1 and 2 on 25 December 2026, and steps 3 and 4 on 26 December 2026 with the four tiers and the DLP add-on. Step 9 was carried out the same day: three changed baselines were imported and each kept its tenants and **Disable Scheduled Runs**. No baseline there had automatic fixing on, so losing it on an update has only been seen with CIPP's own import code against stand-in tables (`tools/Test-ShoothillBaselines.ps1`). Steps 5 to 8 and 10 were written from CIPP's Baselines documentation and source and have not been done here yet. If a screen differs from what is described, follow the screen and correct this guide.

## Before you start

Before assignment, record the tenant's licences, accepted domains, current forwarding use, SMTP AUTH dependencies, app-consent process, shared/resource mailbox sign-in state, guest-sharing requirements, Intune enrolment model, third-party storage integrations, and the Billing Administrator GDAP role needed for `DisableSelfServiceLicenses`.

Also identify the monitored security mailbox that should eventually receive outbound-spam alerts. `OutBoundSpamAlert` is intentionally not embedded until that address is provided; a placeholder or unmonitored address would create false assurance.

Deploy the Shoothill Conditional Access baseline separately. In particular, complete emergency-access testing, MFA registration, Conditional Access report-only analysis, and GDAP/CIPP service-provider exclusions before enforcing authentication changes.

## 1. Get the templates into CIPP

The repository must be registered as a template source. To add it, open **Tools → Catalog**, select **Add Source**, and enter `TJKANZLER/CIPPStandards`.

Then open **Tools → Template Library**, choose the repository under **Community Repository**, leave the branch as `main`, and select **Submit**. CIPP imports the templates and re-imports them every seven days.

To re-import the same day, open **Tools → Scheduler**, find the task `CIPP Template TJKANZLER/CIPPStandards`, and choose **Run Now** from its actions menu.

The four tier templates are stored as classic Standards templates, assigned to the placeholder `Template Tenant` and set to run manually. Importing changes no tenant. With Baselines switched on, CIPP hides the Standards pages and nothing runs those stored templates. The baselines in step 3 are made from them in this repository, not in CIPP.

The weekly import is also handed the baseline files in `BaselineTemplate/`. It cannot import a baseline and reports each of those files as not imported. That is expected: baselines come in through step 3.

## 2. Turn on Baselines (once)

1. Open **CIPP Settings**, select the view name at the top of the page and choose **Features**.
2. Open the actions menu on the **Baselines** row, choose **Enable Feature** and select **Confirm**.
3. Reload the page. **Baselines** now appears under Tenant Administration in place of Standards.

Turning Baselines on hides the classic Standards and Drift pages and stops their scheduled runs. The stored Standards templates are not changed. Turning the feature off again brings the Standards pages and their schedules back as they were.

## 3. Bring the baselines in

The baselines are the files in `BaselineTemplate/`. CIPP imports each one from its catalog. Importing needs permission to edit baselines.

1. Open **Baselines** and select the **Baselines** tab.
2. Select **Browse Catalog**. The flyout lists the files of every repository on the Catalog page, and other template files appear in it with the type **Other**. Search for `Shoothill` to see only these eight.
3. Select **Import** on each baseline wanted. CIPP answers that the baseline was imported and that it arrives assigned to the `Exported Template` placeholder.
4. Open each imported baseline with **Edit Baseline**, switch **Disable Scheduled Runs** on, select **Save Baseline** and then **Confirm**. Wait for the page to finish loading first, and check that the switch is still on before saving: a switch set while the page loads goes back to off.

The save dialog says the baseline is synchronized from this repository and that saving keeps the changes in CIPP only. That is right: which customers are assigned must never reach this repository. If the dialog offers to save to GitHub, leave that off.

Do not leave step 4 for later. CIPP gives an imported baseline scheduled runs. With only the placeholder assigned nothing runs, but the switch must be on before any tenant is assigned, or CIPP starts checking that tenant twice a day without being asked.

| Baseline | Controls | Use it for |
|---|---:|---|
| `Shoothill - Core` | 43 | Every managed tenant |
| `Shoothill - Business Premium` | 25 | Business Premium or equivalent |
| `Shoothill - Education` | 13 | Mixed Office 365 A1 / Microsoft 365 A3 tenants, instead of Business Premium |
| `Shoothill - Enhanced` | 24 | Stricter controls that need customer approval first |
| `Shoothill - Add-on: Sensitivity labels` | 4 | Customers who have agreed to the four sensitivity labels |
| `Shoothill - Add-on: DLP simulation` | 1 | Customers who have agreed to the DLP policy in simulation |
| `Shoothill - Add-on: Keep email for 7 years` | 1 | Customers who have agreed to keep email for 7 years |
| `Shoothill - Add-on: Keep files for 7 years` | 1 | Customers who have asked to keep files for 7 years |

Each arrives with one stage called **Default**, and automatic fixing and alerts off on every control. The list of baselines shows **Report** in the **Remediation** column for each.

An add-on holds the controls for one decision a customer makes. Read [DATA-PROTECTION.md](DATA-PROTECTION.md) before assigning one. Importing an add-on also brings the templates it points at, so it does not depend on the weekly import having run.

The tier baselines are made from the templates in `StandardsTemplateV2/` by CIPP's own conversion code, which `tools/New-ShoothillBaselines.ps1` runs offline. The conversion drops four classic settings:

- on Core, `state` from `AdminSSPR`;
- on Business Premium, `disableRegisteringUsers` from `intuneDeviceRegLocalAdmins`;
- on Enhanced, `disableUserDeviceJoin` and `disableUserDeviceRegistration` from the two device-restriction controls.

Baselines replaced those three switches with a choice that defaults to no users, which is what the switches were set to. It replaced the `AdminSSPR` setting with a switch that defaults to off, which is what the template asks for. `tools/Test-BaselineMigration.ps1` fails if anything else is dropped.

Do not use **Migrate from Standards** for these templates. It makes a baseline of the same name that is not linked to this repository, so the tier is then in CIPP twice and the catalog can update only one of them. The catalog may show **Update Available** on a tier whose copy in CIPP was made that way, but **Import** then adds a second, linked baseline beside it. Assign the linked one, check it, and delete the unlinked one, which has nothing under **Synced From**. The flyout ticks the four stored `Shoothill` templates every time it is opened: close it without migrating.

## 4. Assign tenants

For each baseline the tenant needs:

1. Open **Baselines**, open the actions menu on the baseline's row and choose **Edit Baseline**.
2. Check that **Disable Scheduled Runs** is on and that the stage shows **Auto-remediate (0)**. If the switch is off, switch it on and save before going further.
3. Under **Assigned Tenants**, pick the tenant or tenant group, then remove `Exported Template`.
4. Select **Save Baseline** and then **Confirm**.

Assigning changes nothing on the tenant. Saving does not start a run, the twice-daily run skips a baseline with **Disable Scheduled Runs** on, and a run corrects only a control that has automatic fixing switched on or that someone has chosen to fix in step 7.

| Baseline | Assign to |
|---|---|
| `Shoothill - Core` | Every managed tenant |
| `Shoothill - Business Premium` | Tenants on Business Premium or equivalent |
| `Shoothill - Education` | Mixed Office 365 A1 / Microsoft 365 A3 tenants, instead of Business Premium |
| `Shoothill - Enhanced` | Only a tenant being assessed for stricter controls |
| An add-on | Only a customer who has agreed to what it deploys |

Give a tenant Business Premium or Education, never both. Use **Excluded Tenants** for a tenant that a group assignment would otherwise include.

A tenant group is made under **Tenant Administration → Administration → Tenants**, on the **Groups** tab, with **Add Tenant Group**. Assigning a baseline to a group means a customer is added to or taken off the baseline by changing the group, without opening the baseline.

An add-on left to report shows which of its tenants lack the labels or the policy. To create them on a tenant, use **Remediate Now** on the control's row for that tenant (step 7). Leave automatic fixing off on an add-on.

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

Work through the tier's checklist below first. Then choose how far to go.

Automatic fixing and an `Enforce` stage are set in CIPP, and an update from this repository puts the baseline back to what its file holds: one **Default** stage with automatic fixing off. Read step 9 before importing an update to a baseline that enforces anything.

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
| Business Premium | All 25 |
| Education A1-A3 | All 13 |
| Enhanced | None, until a control is approved for that customer (see *Enhanced hardening*). Never use **Set all standards to** on this baseline |

Automatic fixing sets each control to the template's value whichever direction that is from the tenant's current setting, and puts it back after any later manual change.

### Before enforcing Core

Start with one internal or low-complexity tenant. Validate guest access, Forms, mail tips, external-mail marking, quarantine notifications, Outlook's built-in Report button, DKIM status, Teams meetings/resource accounts, and SharePoint sharing/version control.

Check these Core effects first:

- `EXODisableAutoForwarding` stops mail being forwarded automatically to outside addresses, whether by an Inbox rule or by forwarding set on the mailbox. List what forwards today and agree each case with the customer before it is enforced. Forwarding inside the organisation is not affected.
- `DefaultSharingLink` sets the default SharePoint and OneDrive link to specific people with view permission.
- `TeamsGuestAccess` turns Teams guest access on if the customer has turned it off.
- `UserSubmissions` enables reporting to Microsoft and clears any custom reporting mailbox addresses already configured.
- `AuthenticationMethods` targets Microsoft Authenticator at all users, replacing any group-scoped targeting.
- `AddDMARCToMOERA` only reports. CIPP cannot create the record, so a missing DMARC record on the `onmicrosoft.com` domain has to be added by hand.
- `TeamsGlobalMeetingPolicy` rewrites the tenant's default meeting policy. Guests, people from other organisations and dial-in callers now wait in the lobby, and an external participant can no longer be given control of a shared screen. Tell the customer before it is enforced, and record a tenant override for one that relies on either. It also switches back on anything the template states as on: joining without a Teams account, meeting chat for everyone, anyone presenting, and colleagues giving each other control. A customer who has deliberately switched one of those off needs a tenant override first.
- `TeamsExternalFileSharing` removes Google Drive, ShareFile, Box, Dropbox and Egnyte from the storage users can add in Teams. Check whether anyone uses one.
- `AdminSSPR` stops administrators resetting their own password. Confirm the tenant has a second administrator or an emergency-access account, and that our partner access can reset an administrator, before it is enforced.
- `PhishProtection` changes the tenant's sign-in page styling. It appends to any styling already there. It uses CIPP's own web address, which CIPP records by itself and which has no setting. That address must be reachable from the internet, because the warning service calls back to it. Tenants without a licence that includes company branding are skipped. After enforcing, open the tenant's sign-in page in a private window and confirm it looks as before.

### Before enforcing Business Premium

Confirm Business Premium or equivalent licences first. Then specifically test:

- SMTP AUTH applications, scanners, and multifunction devices;
- transport workflows;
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
- a password change to one of the banned words with no more than three other characters, to confirm it is refused. Microsoft scores a new password: a banned word counts as one point, every other character as one point, and five points pass. A banned word with four or more other characters is accepted, and that is not a fault.

The named anti-spam policy stays in Enhanced with automatic fixing off. Compare it with any Microsoft Standard/Strict preset security policies and existing custom policies before switching it on; do not create two competing priority-zero policies.

Before automatic fixing is first switched on, also account for these effects:

- `AntiPhishPolicy`, `SafeAttachmentPolicy`, `SafeLinksPolicy` and `MalwareFilterPolicy` each create a new policy with the Shoothill name and a rule at priority 0 covering every accepted domain. They do not adopt an existing policy, so they take precedence over the customer's existing custom policies.
- `EmptyFilterIPAllowList` empties the connection-filter IP allow list. Check for third-party mail gateways and phishing-simulation senders that rely on it.
- `intuneRequireMFA` sets the Entra device setting that requires MFA to register or join devices. Microsoft requires that setting to be off once a Conditional Access policy using the Register or join devices user action is enforced, so change this control to `Not required (enforce with Conditional Access)` at the same time as that policy is enforced, not before.
- `GuestInvite` sets who can invite guests to admins, guest inviters and all members. That widens a tenant currently restricted to admins or to nobody.
- `DeployCheckChromeExtension` creates an Intune app called `Check by CyberDrain - Browser Extension` and assigns it as required to **all devices**. Every Windows device in Intune then has the extension forced into Chrome and Edge, where it blocks pages that imitate the Microsoft sign-in page. To pilot it first, use **Create Tenant Override** on the control and set **Assign to Custom Group** with the pilot group's name. To roll out afterwards, remove the override and then change the app's assignment in Intune to all devices. Removing the override alone leaves the app on the pilot group: CIPP does not touch the assignment of an app whose settings are unchanged, and still reports the control as in place. Otherwise leave the app's assignment alone in Intune: CIPP deletes and recreates the app when its settings change, and assigns the new one as the baseline says. Where an application-control product is installed, check that it allows the Intune install script.
- `CustomBannedPasswordList` switches on the Entra custom banned password list and adds 28 neutral words. It never removes a word. Add the customer's own words (company, product and place names) in Entra under **Authentication methods → Password protection**; CIPP keeps them.
- `intuneDeviceRetirementDays` sets the Intune device clean-up rule for all platforms to 90 days. A device that has not checked in for 90 days is hidden from the Intune admin centre and its reports. Microsoft documents that nothing is done to the device (no wipe or retire), that it reappears if it checks in before its device certificate expires, and that it stays in Entra ID. If the tenant also has a clean-up rule for one platform, Intune applies whichever has fewer days. Look at the tenant's clean-up rules before enforcing. Where a tenant has rules for single platforms and none for all platforms, CIPP does not add a rule: it rewrites the first one it finds as the all-platforms rule at 90 days, and that customer rule is gone.

Enforce only after exceptions have an owner, reason, approval, and review date.

### Before enforcing Education A1-A3

Use the Education baseline instead of Business Premium for mixed Office 365 A1 and Microsoft 365 A3 tenants. Validate:

- SMTP AUTH applications, scanners, and multifunction devices;
- outbound-spam thresholds, and sender-unblock procedures;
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

- `DisableInactiveUsers` — read the report first. It lists every cloud-only member whose last successful sign-in was more than 180 days ago. An account that has never signed in is not listed, so the report is not a list of unused accounts. Emergency-access accounts, service accounts and staff on long leave all appear once they have signed in at least once. The control must not be switched on for a tenant until every account that has to stay enabled is excluded. CIPP 11.6.1 gives the control an excluded-users setting in Baselines for this; if the control in the baseline editor does not offer it, leave automatic fixing off and act on the report by hand. An account an administrator re-enabled in the last seven days is left alone. Accounts synced from on-premises Active Directory are always skipped.
- `DisableGuests` — read the report with the customer. Blocking a guest stops their access to every team and shared file. Deletion is off in the template; leave it off.
- `TeamsEmailIntegration` — list what emails a Teams channel today: alerts, scanners, forwarded mail, suppliers. All of it stops.
- `DisableExternalCalendarSharing` — check for users who share a calendar with someone outside the organisation, such as an external assistant or a partner firm.

- `intuneRestrictUserDeviceJoin` / `intuneRestrictUserDeviceRegistration` — confirm the tenant provisions every device through Autopilot or another admin-driven path; the default value blocks all user-initiated device join and registration.
- `DisableEWS` — confirm no backup vendor, LOB integration, or Outlook build older than 16.0.19127 depends on Exchange Web Services.
- `EXODirectSend` — test scan-to-email and multifunction-device mail flows the same way SMTP AUTH is tested before Business Premium rollout.
- `DefenderCompliancePolicy` — validate Windows device sync with Defender before setting `windowsDeviceBlockedOnMissingPartnerData`; Microsoft forces this on automatically once `ConnectWindows` is enabled, so a device that hasn't synced yet can be blocked. The template sets only the Windows connector options; CIPP treats every option the template leaves out as off, so a tenant with the Android, iOS or macOS connectors enabled reports as non-compliant and would have them switched off by automatic fixing. Set every connector option explicitly before switching it on for this control.

## 9. When a baseline changes in this repository

The weekly import does not update baselines. Open **Baselines**, select **Browse Catalog**, and look at the baseline's card. **Imported** means CIPP has the current file. **Update Available** means the file has changed: select **Import** on it. Importing a file that has not changed does nothing.

CIPP updates the baseline it already has. It keeps:

- the tenants and tenant groups assigned, and the excluded tenants;
- the alert settings;
- **Disable Scheduled Runs**.

It takes from the file, replacing what CIPP held:

- the stages;
- every control, its settings, and whether it is fixed automatically.

Every file here holds one **Default** stage with automatic fixing off on every control. So importing an update switches off any automatic fixing that was switched on in the editor and removes an `Enforce` stage. Before importing an update to a baseline that enforces anything, note what it enforces, and set it again afterwards. Fixing that should survive an update has to be written into the file, which is a change to `tools/New-ShoothillBaselines.ps1`.

A control's value is never changed in the baseline editor for the same reason: the next update would put the file's value back. Change it in this repository.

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

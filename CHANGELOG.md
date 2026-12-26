# Changelog

## 2.2.0 — 2026-12-26

- **`EXODisableAutoForwarding` moved into Core** from Business Premium and Education, so every managed tenant is covered and no control is in two tiers. Core 42 to 43, Business Premium 26 to 25, Education 14 to 13. A tenant with Core and either of the others has the same controls as before; a tenant with Core alone gains one.
- Import the update to all three baselines from **Browse Catalog**. The block is still report only until it is switched to fix.

## 2.1.0 — 2026-12-26

Baseline files, new in this release. Each tier is now a file that CIPP's **Baselines** page imports from its catalog, so an update is one import and the customers assigned to the baseline are kept.

- **Eight files in `BaselineTemplate/`**: the four tiers, and four add-ons that each hold one decision a customer makes (`Sensitivity labels`, `DLP simulation`, `Keep email for 7 years`, `Keep files for 7 years`). Every file is unassigned, has one stage, and has automatic fixing and alerts off on every control.
- **Migrate from Standards is no longer used.** It rebuilt a baseline from the stored template and lost the tenants picked in the editor. A baseline imported from the catalog keeps its tenants, exclusions, alert settings and schedule when it is updated. It takes its controls and stages from the file, so automatic fixing switched on in CIPP is switched off by an update.
- **CIPP imports a baseline with scheduled runs on.** `DEPLOYMENT.md` has them switched off before any tenant is assigned.
- `tools/New-ShoothillBaselines.ps1` makes the files: the tiers with CIPP's own conversion code, the add-ons from the template files they point at. `tools/Test-ShoothillBaselines.ps1` checks them and runs CIPP's own import code on each: a first import, the same file again, and a changed file after tenants have been assigned.
- The stray-file check now also finds a JSON file in a hidden folder or with an ending such as `.JSON`, both of which CIPP is handed.
- Imported into our own CIPP on 26 December 2026: the four tiers and the DLP add-on, all report only with scheduled runs off. `DEPLOYMENT.md` corrected from that run. Nothing has been run on a tenant.

Twelve more controls. Core, Business Premium and Enhanced change, so CIPP re-imports those three; Education is unchanged apart from its date.

- **Core, 37 to 42.** `PhishProtection` (warning on a copied Microsoft sign-in page), `AdminSSPR` (no self-service password reset for administrators), `TeamsGlobalMeetingPolicy` (lobby and control rules for meetings), `TeamsExternalFileSharing` (no third-party storage in Teams) and `TeamsChatProtection` (link and file checks in Teams chat).
- **Business Premium, 23 to 26.** `DeployCheckChromeExtension` (Check by CyberDrain in Chrome and Edge on Windows devices in Intune), `CustomBannedPasswordList` (the check switched on, with 28 neutral starter words) and `intuneDeviceRetirementDays` (90 days).
- **Enhanced, 20 to 24, report only.** `DisableInactiveUsers` (180 days), `DisableGuests` (90 days, deletion off), `TeamsEmailIntegration` and `DisableExternalCalendarSharing`.
- `TeamsGlobalMeetingPolicy` does not take every CIS value. People without a Teams account can still join, meeting chat stays on, anyone can present and recording is not touched. `STANDARDS-MATRIX.md` lists what is enforced and what is left alone.
- The validator now checks the new controls: every Teams meeting and extension switch stated outright, recording and external chat left unmanaged, banned words of 4 to 16 lower-case letters, guest deletion off, and the two account-blocking controls kept out of every enforced tier. It also fails if a control CIPP's classic catalog cannot report on is carried as `Report`.
- `tools/Test-BaselineMigration.ps1` accepts one more dropped setting: `AdminSSPR.state`. Baselines replaced it with a switch whose default, off, is what the template asks for. On CIPP `16b0a7d` all four templates convert with all 106 controls.
- `DEPLOYMENT.md` corrected on four controls: rolling the Check extension out after a pilot means changing the app's assignment in Intune; a banned word is refused only with up to three other characters; `intuneDeviceRetirementDays` can replace a clean-up rule the customer set for one platform; and `DisableInactiveUsers` leaves alone an account that has never signed in.
- Checked against the standards catalog of CIPP 11.6.0 and 11.6.1. Not yet run on a tenant.

An opt-in email signature rule, new in this release. It belongs to no tier and changes nothing until a customer's variables are set.

- **Two mail flow rule templates in `TransportTemplate/`**, which CIPP imports with the standards templates: `Shoothill - Email signature` (the sender's name and job title) and `Shoothill - Email signature with mobile` (the same plus the sender's mobile number). Both add the logo, company phone number, website and small print, from six CIPP variables set on the tenant.
- **A safety catch.** The rule's mode is the variable `signaturemode`. Until it is set, Exchange refuses to create the rule, so the template cannot reach a tenant nobody has prepared. `Audit` creates the rule without adding anything; `Enforce` switches it on.
- The rule adds the signature once per conversation, skips meeting invitations, and delivers a message it cannot alter without the signature. It sets no position, on or off state or stop-processing flag, so CIPP never undoes a technician's ordering, and a condition added by hand in Exchange is kept.
- `tools/New-SignaturePreview.ps1` checks a customer's values and draws the finished signature before anything goes into CIPP. `tools/Test-TransportTemplates.ps1` checks the two files and, with a CIPP clone, runs CIPP's own variable code on them offline. `tools/Test-ShoothillStandards.ps1` now accepts JSON in `TransportTemplate/` and still fails on a JSON file anywhere else.
- `EMAIL-SIGNATURE.md` has what to tell the customer first, the variables and every step.
- No mail flow rule for blocking external forwarding was added. `STANDARDS-MATRIX.md` says why.
- Checked offline against CIPP 11.6.1. Not yet deployed to a tenant.

JIT admin templates, new in this release. They only fill in CIPP's JIT Admin form and change nothing on a tenant by themselves.

- **Eight JIT admin templates in `JITAdminTemplate/`**: `Shoothill - Read only` (Global Reader, 8 hours), `Users and sign-in`, `Exchange`, `Teams and SharePoint`, `Devices`, `Security` and `Compliance` (4 hours each, the narrowest roles for the job) and `Global admin` (1 hour). Each creates a new account named after the technician, issues a Temporary Access Pass instead of a password, and has CIPP delete the account at the end. None is a default, none sends a notification, and the reason is left empty so the form cannot be submitted without one.
- **One JIT role template in `JITRoleTemplate/`**: `Shoothill - Technician JIT roles`, every role the templates use except Global Administrator. Chosen on a CIPP custom role, it limits that role's members to those roles. It does nothing until then.
- The account name uses `%cipptechnician%` only. CIPP 11.6.0 does not fill in the technician's first and last name; 11.6.1 does.
- **Conditional Access.** A JIT account is a member of the customer's tenant, so the Conditional Access baseline treats it as one of their own accounts. Where the device, country or administrator policies are switched on, it can be blocked at sign-in. `JIT-ADMIN.md` lists the policies, marks the templates they apply to and says what to do instead.
- `tools/Test-JitTemplates.ps1` holds every name, role, length and ID, checks the guide's table against them, and fails if the technicians' list ever holds a role that can take a tenant over. With a CIPP clone it runs CIPP's own listing and role-limit code on the files, and with the Conditional Access baseline it checks the 14 administrator roles the guide names.
- Checked offline against CIPP 11.6.0 and 11.6.1. Not yet imported into a CIPP or used on a tenant.

Data protection templates, new in this release. None is in a tier, and nothing reaches a tenant until a technician deploys one there.

- **Four sensitivity labels in `SensitivityLabelTemplate/`**: `Public`, `General`, `Confidential` and `Highly Confidential`, for files and email. None encrypts. The top two add a footer in the wording Microsoft's own default labels use. Each is published to everyone by a policy of its own, `Shoothill - Publish` and the label's name, with no default label and nothing mandatory. A policy each means the four can be created in any order and a first deployment never changes a policy that already exists. In the tenant each label is named `Shoothill - ` and its display name, so CIPP never finds and rewrites a label the customer already has.
- **One DLP policy in `DlpCompliancePolicyTemplate/`**: `Shoothill - UK financial and personal data`. It watches email, SharePoint and OneDrive for card numbers, National Insurance numbers, passport numbers and NHS numbers going outside the organisation, split at the count Microsoft's own U.K. templates use: 1 to 9 is the low rule, 10 or more the high one. It runs in simulation and neither rule blocks, notifies or alerts. SWIFT codes and IBANs are left out, because they sit in the footer of every invoice.
- **Two retention policies in `RetentionCompliancePolicyTemplate/`**: `Shoothill - Keep email for 7 years` (every mailbox) and `Shoothill - Keep files for 7 years` (SharePoint, OneDrive and Microsoft 365 groups, counted from a file's last change). Both only keep. Neither covers Teams messages and neither asks for Preservation Lock.
- `DATA-PROTECTION.md` says what each one changes for the customer. Three things to know before deploying: do not deploy the labels to a tenant that already has labels, because Microsoft's own defaults use the same four names; the policy that keeps files stops anyone deleting a SharePoint site, library or list and uses the customer's storage; and how long to keep personal data is the customer's decision.
- `tools/Test-PurviewTemplates.ps1` holds every setting that decides what a template does and checks the guide's tables against them. With a CIPP clone it runs CIPP's own code on the files against a stand-in tenant: the repository import, saving, listing, and the Baselines code that checks a tenant and deploys to it. That is where the guide's account of what CIPP puts back, and what it reports but cannot take off, comes from.
- `tools/Test-ShoothillStandards.ps1` now accepts JSON in the three new folders.
- Checked offline against CIPP 11.6.0 and 11.6.1. Not yet imported into a CIPP or deployed to a tenant, so nothing here shows that Microsoft accepts every setting.

A baseline already made from a standards template does not pick the twelve new controls up by itself. See step 9 of `DEPLOYMENT.md`: either add the new controls in the baseline editor, or migrate again and re-assign the tenants.

## 2.0.1 — 2026-12-25

Documentation only: `DEPLOYMENT.md` corrected after steps 1 to 4 were carried out on a live CIPP 11.6. No template changed, so CIPP has nothing to re-import.

- **Save Baseline** asks for confirmation and does not start a run. The guide said CIPP offers a check of the assigned tenants.
- Assigning a tenant changes nothing on it, and the guide now says why.
- **Run Now** on the `CIPP Template` task under **Tools → Scheduler** re-imports the templates the same day.
- Migrating a changed template again resets the baseline's tenants to the ones on the stored template. That is `Exported Template` only when the tenants were picked in the baseline editor.

## 2.0.0 — 2026-12-25

One template per tier, run through CIPP Baselines. The four tier templates keep their settings and IDs and get shorter names, so CIPP re-imports all four.

- Renamed the four templates: `Shoothill - Core`, `Shoothill - Business Premium`, `Shoothill - Education` and `Shoothill - Enhanced`. They were `SHOOTHILL | Core | M365 Foundation`, `SHOOTHILL | Business Premium | Security`, `SHOOTHILL | Education A1-A3 | Security` and `SHOOTHILL | Enhanced | Review Required`. File names and IDs are unchanged, so CIPP updates the stored templates in place and keeps their tenants. A baseline already made from one shows **Will update** in **Migrate from Standards**.
- Removed the five `Report Only` copies and both drift templates. A baseline reports first and fixes only the controls with automatic fixing switched on, which is what those copies were for. Ten templates become four: Core, Business Premium, Education A1-A3 and Enhanced.
- The drift templates could not work as shipped. A repository template arrives assigned to the `Template Tenant` placeholder and set to run manually, and an import of a changed file puts it back to manual.
- `DEPLOYMENT.md` and the README now describe the Baselines process: turn the feature on, **Migrate from Standards** as report-only, assign tenants, check, then enforce per control or per tenant through an `Enforce` stage. Turning Baselines on and the migration were done on our own CIPP on 25 December 2026; the later steps are written from CIPP's documentation and source.
- New `tools/Test-BaselineMigration.ps1` runs CIPP's own migration code offline against the templates. On CIPP `16b0a7d` all four convert with all 94 controls. Three switches are dropped (`disableRegisteringUsers`, `disableUserDeviceJoin`, `disableUserDeviceRegistration`); the Baselines default for each means the same as the value they held.
- Generator and validator build and check four templates. The validator now fails on a drift template, on any `autoRemediate` field and on any unexpected template. The 40-control ceiling went with the drift templates it was written for.

After updating, delete these six stored templates in CIPP, or they stay behind as orphans: `SHOOTHILL | Drift | Managed Tenant` and the five `SHOOTHILL | Report Only | …` templates. CIPP's import adds and updates templates but never removes one.

## 1.3.2 — 2026-12-24

Documentation only: four statements the review found to be wrong or unsourced. No template changed, so CIPP has nothing to re-import.

- Business Premium disables the QR code PIN sign-in method only. The matrix no longer says it removes "weak MFA methods"; SMS, voice and email removal stay report-only in Enhanced.
- `DisableExchangeOnlinePowerShell` only spares users with an active Entra role assignment. Administrators who are only eligible in PIM lose Exchange Online PowerShell; the matrix now says so.
- Corrected why Education leaves out `DisableResourceMailbox`. CIPP never touches licensed accounts such as Teams Rooms; the control blocks sign-in on unlicensed room and equipment accounts.
- The 40-control ceiling on a drift template is this repository's own. It was described as a CIPP recommendation, which CIPP's documentation does not contain.

## 1.3.1 — 2026-12-24

Fixes from a full review against CIPP 11.6.1 (`CyberDrain/CIPP` `16b0a7d`).

- Fixed three settings CIPP was ignoring because they were stored as bare strings. `DefaultSharingLink` was applying organisation-wide links instead of specific people, `unmanagedSync` was evaluating block instead of limited web-only access, and `OWAAttachmentRestrictions` failed on every run.
- Stored every single-choice dropdown setting as `{ label, value }`, the shape CIPP's editor saves, and added the `state` field CIPP now requires on `intuneRequireMFA`.
- Changed `AddDMARCToMOERA` to `Report` in the Core remediation template, because CIPP cannot remediate it, so `Remediate` could only ever report.
- Validator: prints every error instead of stopping at the first, accepts a relative repository root, checks dropdown shape and unavailable remediation against the CIPP catalog, pins the three fixed settings without a catalog, and requires `runManually` to be a real boolean.
- Documented what a template update from this repository overwrites in CIPP, and the tenant effects of the Core and Business Premium remediation runs that the pilot checklists did not mention.
- Corrected the CIPP catalog location and stated that PowerShell 7 is required.
- Tidied the documentation: the README is now a short overview with the deployment steps, `DEPLOYMENT.md` uses the menu and button names in CIPP 11.6, and the design decisions and exclusions moved into `STANDARDS-MATRIX.md`. `SOURCE-MAPPING.md` is removed.
- Removed `SafeSendersDisable` from Business Premium and both drift templates (Business Premium is now 23 controls, drift 39). Remediation clears every mailbox's Safe Senders list with no export or undo, and its report result is always compliant. The validator now rejects it in any template.

## 1.3.0 — 2026-07-31

- Added remediation and report-only `Education A1-A3 | Security` templates with 14 Exchange Online Protection, identity, mail-flow, guest-lifecycle, and external-collaboration controls.
- Made the Education layer a documented alternative to Business Premium rather than an additional overlapping assignment.
- Excluded Defender for Office 365, tenant-wide Intune, resource-mailbox sign-in, blind Safe Senders clearing, and QR Code authentication disablement from the Education templates to respect mixed A1/A3 licensing and Education/shared-device workflows.
- Expanded generator and validator coverage from eight to ten templates, including exact report-only parity and Education-specific exclusion checks.
- Clarified that the current Core-plus-Business-Premium drift templates must not be assigned to Education tenants; Education uses report-only standards review until a dedicated drift template exists.
- Updated the deployment runbook, standards matrix, source mapping, and tenant-group guidance for Education rollout.

## 1.2.0 — 2026-07-23

- Added a complete four-template report-only suite, copying Core, Business Premium, Enhanced, and Drift under separately identifiable names.
- Expanded Core from 30 to 37 controls with authentication-method migration/Authenticator coverage, Outlook reporting cleanup, Teams resource-account sign-in blocking, SharePoint Store governance, and Microsoft-managed version trimming.
- Expanded Business Premium from 22 to 24 controls with outbound-spam containment limits and a Cloud Application Administrator app-consent request workflow.
- Expanded Enhanced Report-only from 18 to 20 controls with unmanaged-device OWA attachment restrictions and a review-only anti-spam policy comparison.
- Deliberately kept `OutBoundSpamAlert` out until a real monitored Shoothill notification mailbox is supplied; no placeholder address is embedded.
- Rebalanced Drift to retain all 24 Business Premium controls plus the 16 highest-value Core controls while remaining at CIPP's 40-control limit.
- Added validation that each report-only copy has the same controls and settings as its original source and that every copied action remains `Report`.
- Corrected the managed-tenant drift description to state its current 40-control count.
- Added a tenant-specific reporting model that keeps shared templates central and stores customer targeting, exceptions, owners, and review dates in CIPP.

## 1.1.0 — 2026-07-20

- Added three Core controls: `SPDisableCustomScripts`, `DisableExchangeOnlinePowerShell`, `DisableUserSiteCreate` (27 → 30).
- Added four Business Premium controls: `intuneDeviceRegLocalAdmins`, `DisableSelfServiceLicenses`, `GuestInvite`, `DisableQRCodePin` (18 → 22).
- Added five Enhanced (Report-only) controls: `EXODirectSend`, `DefenderCompliancePolicy`, `DisableEWS`, `intuneRestrictUserDeviceJoin`, `intuneRestrictUserDeviceRegistration` (13 → 18).
- Grew the drift template to cover all 22 Business Premium controls (38 → 40), trading out `RotateDKIM` and `PWdisplayAppInformationRequiredState` from the tracked Core subset — the two lowest drift-signal items — to stay at CIPP's 40-control recommendation. Both remain enforced by the Core template itself.
- Evaluated `Disablex509Certificate` and `DisableSecurityGroupUsers` and deliberately excluded both: the former conflicts with the Shoothill Conditional Access baseline's admin certificate-based-authentication option, the latter breaks Teams self-service creation per CIPP's own catalog documentation. Added validator checks so neither can be silently reintroduced.
- Extended `Test-ShoothillStandards.ps1` expected counts and the drift-membership check to match.

## 1.0.0 — 2026-07-20

- Added a 27-control Shoothill Core foundation template.
- Added an 18-control Business Premium security template.
- Added a 13-control Enhanced hardening review template.
- Added one 38-control managed-tenant drift template with auto-remediation disabled.
- Added generation and validation tooling for CIPP `StandardsTemplateV2` rows.
- Added Shoothill rollout, exception, drift, source-mapping, and rollback guidance.

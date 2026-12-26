# Shoothill CIPP Standards

Microsoft 365 standards templates for CIPP, split by licence tier. CIPP imports the four files in `StandardsTemplateV2/` straight from this repository, and they are run through CIPP **Baselines**. The repository also holds an opt-in [email signature rule](#email-signature-rule), a set of [JIT admin templates](#jit-admin-templates) and seven [data protection templates](#data-protection-templates). Conditional Access is kept in the separate `TJKANZLER/ConditionalAccessBaseline` repository.

## Templates

| Template | Controls | Meant to be | Use it for |
|---|---:|---|---|
| `Shoothill - Core` | 42 | Enforced | Every managed tenant |
| `Shoothill - Business Premium` | 26 | Enforced | Business Premium or equivalent |
| `Shoothill - Education` | 14 | Enforced | Mixed Office 365 A1 / Microsoft 365 A3 tenants, instead of Business Premium |
| `Shoothill - Enhanced` | 24 | Reported only | Stricter controls that need customer approval first |

Every template arrives unassigned and set to run manually, so importing them changes no tenant. Brought into Baselines, every control starts as report only: CIPP shows what differs and changes nothing until automatic fixing is switched on for that control.

There are no `Report Only` copies and no drift templates any more. One baseline per tier now does both jobs.

## Deploy

This is the short version. [DEPLOYMENT.md](DEPLOYMENT.md) has every step and the checks for each tier.

1. **Get the templates into CIPP.** Open **Tools → Template Library**, choose `TJKANZLER/CIPPStandards` under **Community Repository**, and select **Submit**. CIPP imports all four and re-imports them every seven days.
2. **Turn on Baselines.** Open **CIPP Settings**, switch to **Features**, and choose **Enable Feature** on the **Baselines** row. This hides the classic Standards pages.
3. **Bring the templates across.** Open **Baselines**, the **Baselines** tab, and select **Migrate from Standards**. Keep the four `Shoothill` templates ticked, leave **Import everything as report-only (recommended)** switched on, and select **Migrate 4 templates**.
4. **Assign tenants.** Open each baseline with **Edit Baseline**, pick the tenants under **Assigned Tenants**, and select **Save Baseline**. Assigning changes nothing on the tenant.
5. **Check the tenant.** On the **Alignment** tab, select the tenant and then **Run All Assigned Baselines**. Nothing is changed. **What-If Report** gives a preview to share with the customer.
6. **Enforce.** Agree the differences with the customer, work through the tier's checklist in DEPLOYMENT.md, then switch on automatic fixing.

Three rules:

- Never switch off **Import everything as report-only (recommended)**. With it off, the Core, Business Premium and Education controls start correcting tenants on the first run.
- Give a tenant Business Premium or Education, never both.
- Change a control's value here, not in CIPP. Tenants, automatic fixing, accepted deviations and tenant overrides are set in CIPP.

## Email signature rule

Two Exchange mail flow rule templates in `TransportTemplate/` add a company signature to everything a tenant sends: logo, the sender's name and job title from their 365 account, the company phone number, website and small print. One of the two also shows the sender's mobile number. CIPP imports them with the standards templates.

They are opt-in per customer and belong to no tier. The logo, colour, phone number, website and footer are CIPP variables set on the tenant, and the rule cannot be created on a tenant until its `signaturemode` variable is set. [EMAIL-SIGNATURE.md](EMAIL-SIGNATURE.md) has what to tell the customer, the variables and every step.

## JIT admin templates

Eight templates in `JITAdminTemplate/` for CIPP's **JIT Admin** form, one per kind of job: read only, users and sign-in, Exchange, Teams and SharePoint, devices, security, compliance and, as the last resort, Global admin. Each creates a new account named after the technician, with the narrowest roles for the job, a Temporary Access Pass instead of a password, and a fixed length of 1, 4 or 8 hours, after which CIPP deletes the account. `JITRoleTemplate/` holds one list of the roles a technician may grant, which is every role the templates use except Global Administrator.

A template only fills in the form. Nothing reaches a tenant until a technician submits it, and the role list does nothing until it is chosen on a CIPP custom role. On a tenant with the Conditional Access baseline enforced, a JIT account can be blocked at sign-in. [JIT-ADMIN.md](JIT-ADMIN.md) has that, the CIPP settings to make first and every step.

## Data protection templates

Seven templates for Microsoft Purview. `SensitivityLabelTemplate/` holds four sensitivity labels (`Public`, `General`, `Confidential`, `Highly Confidential`) with no encryption, published to everyone by one policy that sets no default and makes nothing mandatory. `DlpCompliancePolicyTemplate/` holds one DLP policy that watches email, SharePoint and OneDrive for card numbers and UK personal identifiers going outside the organisation. It runs in simulation and its rules take no action. `RetentionCompliancePolicyTemplate/` holds two policies that keep email and files for seven years and delete nothing.

They belong to no tier and each is a decision for one customer: the labels put a new button in Office, and the policy that keeps files stops anyone deleting a SharePoint site or library. [DATA-PROTECTION.md](DATA-PROTECTION.md) has what each one changes, what to agree with the customer first, and every step.

## What is in the repository

| Path | Purpose |
|---|---|
| `StandardsTemplateV2/` | The four templates CIPP imports. Generated, so never edit them by hand. |
| `tools/New-ShoothillStandards.ps1` | Generates the templates. Every setting lives here. |
| `tools/Test-ShoothillStandards.ps1` | Checks the generated templates. |
| `tools/Test-BaselineMigration.ps1` | Runs CIPP's own migration code offline to check the templates reach Baselines intact. |
| `TransportTemplate/` | The two email signature rule templates CIPP imports. Generated, so never edit them by hand. |
| `tools/New-ShoothillTransportTemplates.ps1` | Generates the signature templates. The layout and the rule's settings live here. |
| `tools/Test-TransportTemplates.ps1` | Checks the signature templates, and with a CIPP clone runs CIPP's own variable code on them offline. |
| `tools/New-SignaturePreview.ps1` | Checks one customer's signature values and draws the finished signature. Run before the values go into CIPP. |
| [EMAIL-SIGNATURE.md](EMAIL-SIGNATURE.md) | How to deploy the signature rule. |
| `JITAdminTemplate/`, `JITRoleTemplate/` | The eight JIT admin templates and the technicians' role list CIPP imports. Generated, so never edit them by hand. |
| `tools/New-ShoothillJitTemplates.ps1` | Generates the JIT templates. The roles, lengths and account naming live here. |
| `tools/Test-JitTemplates.ps1` | Checks the JIT templates and the table in the guide, and with a CIPP clone runs CIPP's own listing and role-limit code on them offline. |
| [JIT-ADMIN.md](JIT-ADMIN.md) | How to set up and use the JIT admin templates. |
| `SensitivityLabelTemplate/`, `DlpCompliancePolicyTemplate/`, `RetentionCompliancePolicyTemplate/` | The four sensitivity labels, the DLP policy and the two retention policies CIPP imports. Generated, so never edit them by hand. |
| `tools/New-ShoothillPurviewTemplates.ps1` | Generates the data protection templates. The label wording, the DLP rules and the retention periods live here. |
| `tools/Test-PurviewTemplates.ps1` | Checks the data protection templates and the tables in the guide, and with a CIPP clone runs CIPP's own import, save, list and deploy code on them against a stand-in tenant. |
| [DATA-PROTECTION.md](DATA-PROTECTION.md) | What the data protection templates do and how to deploy them. |
| [DEPLOYMENT.md](DEPLOYMENT.md) | How to deploy, tier by tier. |
| [STANDARDS-MATRIX.md](STANDARDS-MATRIX.md) | What each template sets, the design decisions, and what is left out on purpose. |
| [CHANGELOG.md](CHANGELOG.md) | What changed in each release. |

No tenant names, tenant IDs, addresses or other customer data belong in this repository. Targeting, exceptions and each customer's signature details are set in CIPP.

CIPP imports every JSON file in the repository, whatever folder it is in. `StandardsTemplateV2/`, `TransportTemplate/`, `JITAdminTemplate/`, `JITRoleTemplate/`, `SensitivityLabelTemplate/`, `DlpCompliancePolicyTemplate/` and `RetentionCompliancePolicyTemplate/` are the only folders that may hold one, and the checks fail on any other.

## Change a template

PowerShell 7 is required.

1. Edit the setting in `tools/New-ShoothillStandards.ps1`.
2. Regenerate and check:

   ```powershell
   ./tools/New-ShoothillStandards.ps1
   ./tools/Test-ShoothillStandards.ps1
   ```

3. Before a release, also check against current CIPP. Both checks need a local clone of `CyberDrain/CIPP` and neither contacts a CIPP instance:

   ```powershell
   ./tools/Test-ShoothillStandards.ps1 `
     -CippStandardsCatalogPath /path/to/CIPP/backend/Config/standards.json
   ./tools/Test-BaselineMigration.ps1 -CippRepositoryPath /path/to/CIPP
   ```

   The first checks every control and setting against CIPP's standards catalog. The second runs CIPP's **Migrate from Standards** code on the templates and fails if a control would be skipped or a setting lost.

4. Add a `CHANGELOG.md` entry and bump `$UpdatedAt` in the generator.

The signature templates work the same way, from their own generator:

```powershell
./tools/New-ShoothillTransportTemplates.ps1
./tools/Test-TransportTemplates.ps1
./tools/Test-TransportTemplates.ps1 -CippRepositoryPath /path/to/CIPP
./tools/Test-ShoothillStandards.ps1
```

The second run of the test feeds the templates through CIPP's own variable code with sample values. Never change a template's `RowKey` or its rule name: CIPP stores the template under the first and finds the rule on a tenant by the second.

The JIT templates have their own generator and check too:

```powershell
./tools/New-ShoothillJitTemplates.ps1
./tools/Test-JitTemplates.ps1
./tools/Test-JitTemplates.ps1 -CippRepositoryPath /path/to/CIPP `
  -ConditionalAccessRepositoryPath /path/to/ConditionalAccessBaseline
./tools/Test-ShoothillStandards.ps1
```

The check holds every template's name, roles, length and `RowKey`, and the table in `JIT-ADMIN.md`. Change those together.

So do the data protection templates:

```powershell
./tools/New-ShoothillPurviewTemplates.ps1
./tools/Test-PurviewTemplates.ps1
./tools/Test-PurviewTemplates.ps1 -CippRepositoryPath /path/to/CIPP
./tools/Test-ShoothillStandards.ps1
```

The check holds every setting that decides what a template does, and the tables in `DATA-PROTECTION.md`. The descriptions people read can be reworded in the generator alone, as long as each still says what its template does not do: no encryption, simulation only, deletes nothing. Never change a `RowKey` or a name: CIPP finds a label, a policy or a rule on a tenant by its name, so a renamed one is created again next to the old one.

Each check prints every error it finds and exits non-zero. Review the suite quarterly and whenever CIPP changes its standards catalog or Microsoft changes licensing or security guidance.

## References

- [CIPP Baselines](https://docs.cipp.app/user-documentation/tenant/baselines)
- [Migrating from Standards](https://docs.cipp.app/user-documentation/tenant/baselines/migrating-from-standards)
- [Add or Edit Baseline](https://docs.cipp.app/user-documentation/tenant/baselines/template)
- [Baseline Alignment](https://docs.cipp.app/user-documentation/tenant/baselines/alignment)
- [CIPP standards catalog](https://github.com/CyberDrain/CIPP/blob/main/backend/Config/standards.json)
- Microsoft: [disclaimers, signatures, footers or headers in Exchange Online](https://learn.microsoft.com/en-us/exchange/security-and-compliance/mail-flow-rules/disclaimers-signatures-footers-or-headers) · [controlling automatic external forwarding](https://learn.microsoft.com/en-us/defender-office-365/outbound-spam-policies-external-email-forwarding)
- Microsoft: [administrator password reset policy](https://learn.microsoft.com/en-us/entra/identity/authentication/concept-sspr-policy#administrator-reset-policy-differences) · [custom banned passwords](https://learn.microsoft.com/en-us/entra/identity/authentication/concept-password-ban-bad) · [Intune device clean-up rules](https://learn.microsoft.com/en-us/intune/governance/configure-cleanup-rules)

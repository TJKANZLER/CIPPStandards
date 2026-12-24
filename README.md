# Shoothill CIPP Standards

A licence-aware Microsoft 365 standards and drift suite for Shoothill-managed tenants. The repository is formatted for direct use through CIPP Community Repositories and is intentionally separate from the Shoothill Conditional Access library.

The suite combines the strongest practical ideas from CIPP's current standards catalog, CyberDrain's CIPP community templates, the maintained CIPP template library, Microsoft 365 Business Premium security guidance, and the existing Shoothill Conditional Access baseline.

## Included templates

| Template | Controls | Posture | Intended assignment |
|---|---:|---|---|
| `SHOOTHILL \| Core \| M365 Foundation` | 37 | Remediate when run | All supported managed tenants |
| `SHOOTHILL \| Business Premium \| Security` | 23 | Remediate when run | Business Premium or equivalent |
| `SHOOTHILL \| Education A1-A3 \| Security` | 14 | Remediate when run | Mixed Office 365 A1 / Microsoft 365 A3 Education tenants |
| `SHOOTHILL \| Report Only \| Core \| M365 Foundation` | 37 | Report only | Observation-only alternative to Core remediation |
| `SHOOTHILL \| Report Only \| Business Premium \| Security` | 23 | Report only | Observation-only alternative to Business Premium remediation |
| `SHOOTHILL \| Report Only \| Education A1-A3 \| Security` | 14 | Report only | Observation-only alternative to Education remediation |
| `SHOOTHILL \| Report Only \| Enhanced \| Review Required` | 20 | Report only | Report-only suite copy of Enhanced review |
| `SHOOTHILL \| Report Only \| Drift \| Managed Tenant` | 39 | Report only; auto-remediation off | Report-only suite drift template |
| `SHOOTHILL \| Enhanced \| Review Required` | 20 | Report only | Customer-approved enhanced tier |
| `SHOOTHILL \| Drift \| Managed Tenant` | 39 | Report only; auto-remediation off | The single drift template for managed Business Premium tenants |

All ten imports start unassigned with `Template Tenant` and `runManually: true`. Importing the files does not change a customer tenant. The five templates prefixed `SHOOTHILL | Report Only` mirror their five originals: they contain the same controls and desired values, every action is `Report`, and drift auto-remediation is explicitly disabled.

## Shoothill design decisions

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
- `AddDMARCToMOERA` is always `Report`, including in the Core remediation template. CIPP has no remediation for it, so a `Remediate` action would make the control do nothing.
- `SafeSendersDisable` is intentionally never used: remediation clears the Safe Senders list of every mailbox on every run with no export or undo, and CIPP's report result for it is always compliant, so it cannot be previewed or monitored.
- `Disablex509Certificate` is intentionally never used: the Shoothill Conditional Access baseline explicitly allows certificate-based authentication as an accepted phishing-resistant MFA method for administrators, and disabling it tenant-wide here would silently break that.
- `DisableSecurityGroupUsers` is intentionally never used: CIPP's own catalog documents that it also breaks Teams self-service creation for ordinary users, which is too disruptive for a standards suite that otherwise keeps everyday collaboration working.
- Device-join and device-registration restrictions (`intuneRestrictUserDeviceJoin`, `intuneRestrictUserDeviceRegistration`), Exchange Web Services removal (`DisableEWS`), Direct Send lockdown (`EXODirectSend`), and the Defender for Endpoint compliance connector (`DefenderCompliancePolicy`) stay in the Enhanced Report-only tier rather than Business Premium: each has a documented way to break a normal workflow (self-service device provisioning, legacy backup/add-in tooling, scan-to-email, or Microsoft's forced device-block coupling) that needs per-tenant validation first.

## Import into CIPP

1. Open **Tools → Community Repositories → Find a Repository**.
2. Add `TJKANZLER/CIPPStandards`.
3. Import the ten JSON files under `StandardsTemplateV2`.
4. Open each imported template, select the intended tenant or Shoothill tenant group, and save it.
5. Choose either an original or its matching `SHOOTHILL | Report Only` copy; never assign both versions of the same tier to one tenant.
6. Use the report-only Core template for the first observation pass, or pilot the remediation Core template if changes are intended.
7. Use the report-only Business Premium template for observation, or run the remediation version only after confirming licensing and the exceptions in [DEPLOYMENT.md](DEPLOYMENT.md).
8. For mixed A1/A3 Education tenants, use the Education security layer instead of Business Premium; do not assign both security layers.
9. For Business Premium tenants only, assign exactly one drift template and leave auto-remediation off for at least the initial review period. Do not assign the current Business Premium-based drift template to Education tenants.

Do not assign all templates blindly. CIPP resolves overlapping standards by targeting specificity and template recency, so Shoothill should maintain one source-of-truth assignment per tier.

## Recommended reporting model

Use shared templates and tenant-specific results; do not fork the JSON files for individual tenants.

1. Assign the report-only Core template to every supported managed tenant.
2. Assign the report-only Business Premium template only where the required licences are present.
3. Assign the report-only Education A1-A3 template instead of Business Premium for mixed Education licensing.
4. Run Enhanced separately as a review queue, not as an assumed customer baseline.
5. For Business Premium tenants, assign exactly one Drift template. For Education tenants, use the report-only Education standards results until a dedicated Education drift template exists; do not assign the current drift template.
6. Review results per tenant and record each deviation as **remediate**, **accepted exception**, **not licensed/not applicable**, or **investigate**.
7. Keep tenant-specific exclusions in CIPP, with an owner, reason, approval, and review date.
8. Produce a tenant report containing the current state, desired state, variance, risk, agreed action, and exception expiry.

This keeps one centrally maintained standard while still giving every customer an evidence-based, tenant-specific report.

## Recommended tenant groups

- `Shoothill - Managed - Core`
- `Shoothill - Managed - Business Premium`
- `Shoothill - Managed - Education A1-A3`
- `Shoothill - Managed - Enhanced Approved`
- `Shoothill - Managed - Standards Exceptions`

These are operational names, not embedded IDs. Create or map them in CIPP, then replace `Template Tenant` in the imported templates. Tenant assignment and tenant exclusions stay in CIPP and are preserved when a community template is updated. Nothing else is: when a template file changes in this repository, CIPP's import replaces the rest of the stored template, including any control switched between `Report` and `Remediate`, the run-on-schedule setting, and drift alert or auto-remediation settings changed in CIPP. Make those changes here, or in a separate tenant-specific template, not by editing an imported template in CIPP.

## Validate or regenerate

PowerShell 7 is required:

```powershell
./tools/New-ShoothillStandards.ps1
./tools/Test-ShoothillStandards.ps1
```

To validate every referenced control, field, dropdown shape, and unavailable remediation against a current CIPP checkout (the catalog is `backend/Config/standards.json` in `CyberDrain/CIPP`):

```powershell
./tools/Test-ShoothillStandards.ps1 `
  -CippStandardsCatalogPath /path/to/CIPP/backend/Config/standards.json
```

Run the catalog check before every release. The validator prints every error it finds and exits non-zero.

See [STANDARDS-MATRIX.md](STANDARDS-MATRIX.md) for coverage and [DEPLOYMENT.md](DEPLOYMENT.md) for the rollout and drift workflow.

## Sources

- [CIPP standards templates](https://docs.cipp.app/user-documentation/tenant/standards/template)
- [CIPP Standards and Drift](https://docs.cipp.app/user-documentation/tenant/standards)
- [CIPP Standards vs Drift](https://docs.cipp.app/troubleshooting/frequently-asked-questions/standards-v-drift)
- [CyberDrain CIPP templates](https://github.com/CyberDrain/CIPP-Templates)
- [CIPP standards catalog](https://github.com/CyberDrain/CIPP/blob/main/backend/Config/standards.json)
- [Microsoft 365 Business Premium security best practices](https://learn.microsoft.com/en-us/microsoft-365/admin/security-and-compliance/m365b-security-best-practices)
- [Microsoft 365 Education service description](https://learn.microsoft.com/en-us/office365/servicedescriptions/office-365-platform-service-description/microsoft-365-education)
- [Office 365 Education service description](https://learn.microsoft.com/en-us/office365/servicedescriptions/office-365-platform-service-description/office-365-education)
- [QR Code authentication deployment guide for Education](https://learn.microsoft.com/en-us/microsoft-365/education/guide/1-reference/qr-code-authentication-deployment-guide-education)
- [Microsoft Defender for Office 365 service description](https://learn.microsoft.com/en-us/office365/servicedescriptions/office-365-advanced-threat-protection-service-description)

Review the suite quarterly and whenever CIPP changes its standards schema or Microsoft changes licensing, service behavior, or security guidance.

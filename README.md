# Shoothill CIPP Standards

A licence-aware Microsoft 365 standards and drift suite for Shoothill-managed tenants. The repository is formatted for direct use through CIPP Community Repositories and is intentionally separate from the Shoothill Conditional Access library.

The suite combines the strongest practical ideas from CIPP's current standards catalog, CyberDrain's CIPP community templates, the maintained CIPP template library, Microsoft 365 Business Premium security guidance, and the existing Shoothill Conditional Access baseline.

## Included templates

| Template | Controls | Posture | Intended assignment |
|---|---:|---|---|
| `SHOOTHILL \| Core \| M365 Foundation` | 30 | Remediate when run | All supported managed tenants |
| `SHOOTHILL \| Business Premium \| Security` | 22 | Remediate when run | Business Premium or equivalent |
| `SHOOTHILL \| Enhanced \| Review Required` | 18 | Report only | Customer-approved enhanced tier |
| `SHOOTHILL \| Drift \| Managed Tenant` | 40 | Report only; auto-remediation off | The single drift template for managed Business Premium tenants |

All four imports start unassigned with `Template Tenant` and `runManually: true`. Importing the files does not change a customer tenant.

## Shoothill design decisions

- Business Premium is the default security tier because it provides Entra ID P1, Intune, and Defender for Office 365 Plan 1 capabilities used by the templates.
- Guest access remains available for normal Teams and SharePoint project collaboration, but directory visibility, sharing-link defaults, guest expiry, reauthentication, and infected-file handling are controlled.
- Disruptive choices such as disabling SMS/voice/email authentication, blocking personal-device enrolment, restricting unmanaged sync, forcing private groups, and limiting external sharing remain report-only.
- Drift begins in observation mode. `autoRemediate` is explicitly `false` for every drift control, preventing an unexpected tenant change during the burn-in period.
- Safe Documents is not placed in the Business Premium template because Microsoft does not include it in Defender for Office 365 Plan 1 or Plan 2. It appears only in the enhanced review template.
- Conditional Access is kept in the separate `TJKANZLER/ConditionalAccessBaseline` repository. CIPP assigns local template identifiers during community import, so this repository does not guess a non-portable `ConditionalAccessTemplate` RowKey.
- `Disablex509Certificate` is intentionally never used: the Shoothill Conditional Access baseline explicitly allows certificate-based authentication as an accepted phishing-resistant MFA method for administrators, and disabling it tenant-wide here would silently break that.
- `DisableSecurityGroupUsers` is intentionally never used: CIPP's own catalog documents that it also breaks Teams self-service creation for ordinary users, which is too disruptive for a standards suite that otherwise keeps everyday collaboration working.
- Device-join and device-registration restrictions (`intuneRestrictUserDeviceJoin`, `intuneRestrictUserDeviceRegistration`), Exchange Web Services removal (`DisableEWS`), Direct Send lockdown (`EXODirectSend`), and the Defender for Endpoint compliance connector (`DefenderCompliancePolicy`) stay in the Enhanced Report-only tier rather than Business Premium: each has a documented way to break a normal workflow (self-service device provisioning, legacy backup/add-in tooling, scan-to-email, or Microsoft's forced device-block coupling) that needs per-tenant validation first.

## Import into CIPP

1. Open **Tools → Community Repositories → Find a Repository**.
2. Add `TJKANZLER/CIPPStandards`.
3. Import the four JSON files under `StandardsTemplateV2`.
4. Open each imported template, select the intended tenant or Shoothill tenant group, and save it.
5. Run the Core template against a pilot tenant first.
6. Run the Business Premium template only after confirming licensing and the exceptions in [DEPLOYMENT.md](DEPLOYMENT.md).
7. Assign exactly one drift template to a tenant. Leave drift auto-remediation off for at least the initial review period.

Do not assign all templates blindly. CIPP resolves overlapping standards by targeting specificity and template recency, so Shoothill should maintain one source-of-truth assignment per tier.

## Recommended tenant groups

- `Shoothill - Managed - Core`
- `Shoothill - Managed - Business Premium`
- `Shoothill - Managed - Enhanced Approved`
- `Shoothill - Managed - Standards Exceptions`

These are operational names, not embedded IDs. Create or map them in CIPP, then replace `Template Tenant` in the imported templates. Tenant-specific exclusions stay in CIPP and are preserved when a community template is updated.

## Validate or regenerate

PowerShell 7 is recommended:

```powershell
./tools/New-ShoothillStandards.ps1
./tools/Test-ShoothillStandards.ps1
```

To validate every referenced control and field against a current CIPP checkout:

```powershell
./tools/Test-ShoothillStandards.ps1 `
  -CippStandardsCatalogPath C:\path\to\CIPP-API\Config\standards.json
```

See [STANDARDS-MATRIX.md](STANDARDS-MATRIX.md) for coverage and [DEPLOYMENT.md](DEPLOYMENT.md) for the rollout and drift workflow.

## Sources

- [CIPP standards templates](https://docs.cipp.app/user-documentation/tenant/standards/template)
- [CIPP Standards and Drift](https://docs.cipp.app/user-documentation/tenant/standards)
- [CIPP Standards vs Drift](https://docs.cipp.app/troubleshooting/frequently-asked-questions/standards-v-drift)
- [CyberDrain CIPP templates](https://github.com/CyberDrain/CIPP-Templates)
- [CIPP API standards catalog](https://github.com/KelvinTegelaar/CIPP-API/blob/master/Config/standards.json)
- [Microsoft 365 Business Premium security best practices](https://learn.microsoft.com/en-us/microsoft-365/admin/security-and-compliance/m365b-security-best-practices)
- [Microsoft Defender for Office 365 service description](https://learn.microsoft.com/en-us/office365/servicedescriptions/office-365-advanced-threat-protection-service-description)

Review the suite quarterly and whenever CIPP changes its standards schema or Microsoft changes licensing, service behavior, or security guidance.

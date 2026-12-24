# Shoothill CIPP Standards

Microsoft 365 standards templates for CIPP, split by licence tier. CIPP imports the ten files in `StandardsTemplateV2/` straight from this repository. Conditional Access is kept in the separate `TJKANZLER/ConditionalAccessBaseline` repository.

## Templates

| Template | Controls | When it is run | Use it for |
|---|---:|---|---|
| `SHOOTHILL \| Core \| M365 Foundation` | 37 | Changes the tenant | Every managed tenant |
| `SHOOTHILL \| Business Premium \| Security` | 23 | Changes the tenant | Business Premium or equivalent |
| `SHOOTHILL \| Education A1-A3 \| Security` | 14 | Changes the tenant | Mixed Office 365 A1 / Microsoft 365 A3 tenants, instead of Business Premium |
| `SHOOTHILL \| Enhanced \| Review Required` | 20 | Reports only | Stricter controls that need customer approval first |
| `SHOOTHILL \| Drift \| Managed Tenant` | 39 | Reports only | Drift monitoring for Business Premium tenants |
| `SHOOTHILL \| Report Only \| Core \| M365 Foundation` | 37 | Reports only | Checking a tenant against Core |
| `SHOOTHILL \| Report Only \| Business Premium \| Security` | 23 | Reports only | Checking a tenant against Business Premium |
| `SHOOTHILL \| Report Only \| Education A1-A3 \| Security` | 14 | Reports only | Checking a tenant against Education |
| `SHOOTHILL \| Report Only \| Enhanced \| Review Required` | 20 | Reports only | Report-only suite copy of Enhanced |
| `SHOOTHILL \| Report Only \| Drift \| Managed Tenant` | 39 | Reports only | Report-only suite copy of Drift |

Every template arrives unassigned and set to run manually, so importing them changes no tenant. Each `Report Only` template has the same controls and values as its original with every action set to `Report`.

## Deploy

This is the short version. [DEPLOYMENT.md](DEPLOYMENT.md) has every step and the checks for each tier.

1. **Get the templates into CIPP.** Open **Tools → Template Library**, choose `TJKANZLER/CIPPStandards` under **Community Repository**, and select **Submit**. CIPP imports all ten and re-imports them every seven days.
2. **Assign a report-only template.** On the Standards **Templates** page, select **Edit Template** on `SHOOTHILL | Report Only | Core`, pick the tenant under **Included Tenants**, and select **Save Template**. Add the report-only Business Premium or Education template that matches the tenant's licences.
3. **Check the tenant.** Select **Run Template Now**, pick the tenant, then **View Tenant Report**. Nothing is changed.
4. **Apply.** Agree the differences with the customer, work through the tier's checklist in DEPLOYMENT.md, then swap the tenant onto the matching non-report template and select **Run Template Now**.
5. **Keep it applied.** Once the pilot is clean, select **Set Schedule** so CIPP re-applies the template every twelve hours.

Two rules:

- Assign either a template or its `Report Only` copy to a tenant, never both, and only one of Business Premium or Education.
- Do not edit an imported template in CIPP. The next update from this repository replaces everything except the tenant assignment. Change it here, or use **Clone & Edit Template** for a one-tenant variation.

## What is in the repository

| Path | Purpose |
|---|---|
| `StandardsTemplateV2/` | The ten templates CIPP imports. Generated, so never edit them by hand. |
| `tools/New-ShoothillStandards.ps1` | Generates the templates. Every setting lives here. |
| `tools/Test-ShoothillStandards.ps1` | Checks the generated templates. |
| [DEPLOYMENT.md](DEPLOYMENT.md) | How to deploy, tier by tier. |
| [STANDARDS-MATRIX.md](STANDARDS-MATRIX.md) | What each template sets, the design decisions, and what is left out on purpose. |
| [CHANGELOG.md](CHANGELOG.md) | What changed in each release. |

No tenant names, tenant IDs, addresses or other customer data belong in this repository. Targeting and exceptions are set in CIPP.

## Change a template

PowerShell 7 is required.

1. Edit the setting in `tools/New-ShoothillStandards.ps1`.
2. Regenerate and check:

   ```powershell
   ./tools/New-ShoothillStandards.ps1
   ./tools/Test-ShoothillStandards.ps1
   ```

3. Before a release, also check against the current CIPP standards catalog, which is `backend/Config/standards.json` in `CyberDrain/CIPP`:

   ```powershell
   ./tools/Test-ShoothillStandards.ps1 `
     -CippStandardsCatalogPath /path/to/CIPP/backend/Config/standards.json
   ```

4. Add a `CHANGELOG.md` entry and bump `$UpdatedAt` in the generator.

The checker prints every error it finds and exits non-zero. Review the suite quarterly and whenever CIPP changes its standards catalog or Microsoft changes licensing or security guidance.

## References

- [CIPP Standards and Drift](https://docs.cipp.app/user-documentation/tenant/standards)
- [CIPP standards templates](https://docs.cipp.app/user-documentation/tenant/standards/template)
- [CIPP Standards vs Drift](https://docs.cipp.app/troubleshooting/frequently-asked-questions/standards-v-drift)
- [CIPP standards catalog](https://github.com/CyberDrain/CIPP/blob/main/backend/Config/standards.json)

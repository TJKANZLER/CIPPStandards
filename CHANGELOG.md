# Changelog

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

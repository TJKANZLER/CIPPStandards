# Source mapping and rationale

| Source | What was retained | What was changed for Shoothill |
|---|---|---|
| CIPP current standards catalog | Current standard identifiers, field names, option values, impact metadata, and native `StandardsTemplateV2` wrapper | Every generated field is validated against the catalog rather than relying on old exports |
| CyberDrain CIPP recommended templates | Category split, practical low/medium/high-impact grouping, and broad MSP tenant hygiene | Reworked into Core, Business Premium, and Enhanced tiers; removed dated overlaps and customer-specific deployment items |
| CIPP template-library guidance | Importable community-repository layout and portable template metadata | Stable Shoothill GUIDs, placeholder targeting, regeneration, and validation added |
| Microsoft Business Premium guidance | Entra P1, Intune, Defender for Office 365 P1, Safe Links, Safe Attachments, and anti-phishing posture | Safe Documents excluded from Business Premium because it needs separate qualifying licensing |
| Microsoft Education service descriptions and QR Code authentication guidance | Office 365 A1, Microsoft 365 A3, Exchange Online Protection, Entra, Intune, Defender entitlement boundaries, and supported shared-device QR sign-in | Added a mutually exclusive A1/A3 security layer that omits Defender, tenant-wide Intune, resource-mailbox enforcement, and generic QR Code authentication disablement |
| Shoothill Conditional Access baseline | Separate ownership of identity enforcement, emergency access, GDAP exclusions, device compliance, and P2 controls | No guessed CIPP CA template RowKeys; standards and CA can evolve without importer collisions |

## Deliberately excluded from automatic enforcement

- Security Defaults and per-user MFA because Shoothill uses Conditional Access.
- P2 user/sign-in risk standards because the Shoothill CA baseline owns those policies and Business Premium does not include Entra ID P2.
- Automatic guest deletion because project retention and legal requirements vary by customer.
- Tenant-wide guest disablement because Shoothill customers commonly use Teams and SharePoint B2B collaboration.
- Anonymous-link and unmanaged-device blocking because customer collaboration and BYOD models differ.
- Outbound spam alert recipients because no universal Shoothill notification mailbox was provided.
- Custom password lists, allowed domains, IP ranges, app IDs, contacts, branding, and Autopilot profiles because those are tenant data.
- Automatic stale-device deletion; the enhanced template disables after 90 days but sets deletion to `0`.
- Conditional Access template references because CIPP community imports assign installation-local template identifiers.
- Defender for Office 365 and tenant-wide Intune controls from the Education A1-A3 tier because mixed A1/A3 assignment does not license every affected user for those benefits.
- Resource-mailbox sign-in enforcement from the Education A1-A3 tier because Education tenants can contain licensed Teams Rooms and other interactive service accounts.
- `SafeSendersDisable` from the Education A1-A3 tier because CIPP's report action does not inventory the current lists while remediation clears `TrustedSendersAndDomains` for every mailbox. Safe Senders changes require an export, customer approval, and rollback plan.
- `DisableQRCodePin` from the Education A1-A3 tier because Microsoft supports QR Code authentication for qualifying Education users and shared devices. Disable it separately only where the customer has confirmed that workflow is not required.
- The existing drift templates from Education assignments because their 40 controls are explicitly composed from Core and Business Premium, including licence-gated and Education-excluded controls. Education uses its report-only standards template until a dedicated drift template exists.
- `Disablex509Certificate` because it would disable certificate-based authentication tenant-wide, which the Shoothill Conditional Access baseline explicitly permits as an administrator phishing-resistant MFA method.
- `DisableSecurityGroupUsers` because CIPP's own catalog documents that it also breaks Teams self-service creation for ordinary users; `DisableM365GroupUsers` was left out of scope for the same reason and can be reconsidered individually if a customer wants that trade-off.

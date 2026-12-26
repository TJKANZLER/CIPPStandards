# JIT admin templates

Eight templates for CIPP's **JIT Admin** form, and one list of the roles a
technician may grant. CIPP imports them from this repository with the standards
templates.

A template only fills in the form. Nothing reaches a tenant until a technician
chooses a tenant, chooses a template, types a reason and submits. The result is
a new administrator account in the customer's tenant that CIPP deletes when the
time is up.

Read *Conditional Access* below before using one on a tenant that has the
Conditional Access baseline enforced. There the account can be blocked at
sign-in.

## The templates

| Template | Roles | Lasts | Admin policies apply |
|---|---|---|---|
| `Shoothill - Read only` | Global Reader | 8 hours | No |
| `Shoothill - Users and sign-in` | User Administrator, Authentication Administrator | 4 hours | Yes |
| `Shoothill - Exchange` | Exchange Administrator | 4 hours | Yes |
| `Shoothill - Teams and SharePoint` | Teams Administrator, SharePoint Administrator | 4 hours | Yes |
| `Shoothill - Devices` | Intune Administrator | 4 hours | No |
| `Shoothill - Security` | Security Administrator | 4 hours | Yes |
| `Shoothill - Compliance` | Compliance Administrator | 4 hours | No |
| `Shoothill - Global admin` | Global Administrator | 1 hour | Yes |

*Admin policies apply* is explained under *Conditional Access*.

Pick the template for the job, not the widest one. `Shoothill - Global admin`
is for work no other role can do.

Every template does the same things:

- **Creates a new account** called `jit-` followed by the technician's own CIPP
  account name, shown in the tenant as `Shoothill JIT admin (name)`. The
  technician chooses the domain on the form. Nobody's everyday account is
  given the roles.
- **Deletes the account at the end.** Nothing is left behind to disable or
  review.
- **Issues a Temporary Access Pass** instead of a password. It signs the
  account in and counts as MFA, so there is nothing to register on an account
  that lasts a few hours.
- **Leaves the reason empty.** CIPP will not submit the form until one is
  typed. Give the ticket number and the job.
- **Sends no notification.** Where a notification goes depends on how CIPP's
  own notifications are set up, so that is left to choose on the form.
- **Is never applied by itself.** No template is marked as a default.

Everything a template fills in can still be changed on the form before it is
submitted. The limits that cannot be changed there are CIPP's own, described
under *Set CIPP up first*.

## Conditional Access

A JIT account is a member of the customer's tenant. Conditional Access treats
it as one of the customer's own accounts, not as partner access. The baseline
in `TJKANZLER/ConditionalAccessBaseline` leaves partner (GDAP) sign-ins out of
the policies below on purpose. It does not leave JIT accounts out.

On a tenant where these policies are switched on, a JIT account meets them:

| Policy | Who it applies to | What it means for a JIT account |
|---|---|---|
| CA002, MFA for everyone | Every account | Met by the Temporary Access Pass. |
| CA302, CA303, compliant device on Windows and macOS | Every account | Desktop and mobile apps are blocked on a laptop that is not enrolled and compliant in the customer's tenant. A technician's own laptop is not. A browser is not covered by these two. |
| CA306, compliant device on Linux | Every account | Blocked on a Linux laptop that is not enrolled and compliant in the customer's tenant, in a browser too. |
| CA011, allowed countries | Every account | Blocked from outside the customer's allowed countries. |
| CA100, phishing-resistant MFA for administrators | Accounts holding one of 14 administrator roles | Blocked. A Temporary Access Pass is not phishing-resistant. |
| CA102, compliant device for administrators | The same 14 roles | Blocked on a technician's own laptop, as above. |
| CA103, administrators only from trusted locations | The same 14 roles | Blocked from anywhere that is not one of the customer's trusted locations. |

The 14 roles include User Administrator, Authentication Administrator,
Exchange Administrator, SharePoint Administrator, Security Administrator and
Global Administrator. The table at the top marks the templates that hold one of
them. Global Reader, Teams Administrator, Intune Administrator and Compliance
Administrator are not among the 14, so only the policies for every account
apply to those.

Before using a template on a tenant, look at which of these policies are **On**
there (**Tenant Administration → Conditional Access → CA Policies** in CIPP).
A policy in report-only mode blocks nothing.

- **None of them on:** the templates work as described.
- **Any of them on:** expect the JIT account to be blocked at sign-in. Do the
  work through partner access instead: CIPP itself, or the Microsoft admin
  portals opened from CIPP's tenant links.
- Putting the JIT account in one of the baseline's exclusion groups would let
  it in, and would also take that protection off an administrator account. That
  is a decision for whoever owns the customer's Conditional Access. It is not a
  step in this guide.

## Set CIPP up first

These are settings in CIPP itself. The files in this repository do not set
them.

1. **Temporary Access Pass on the tenant.** `Shoothill - Core` switches it on,
   as a pass that works for one sign-in. On a tenant without it, CIPP warns on
   the form before it is submitted, and if it is submitted anyway the account
   is created with no pass and no password shown. Use **Reset Password** on the
   account in the **JIT Admins** list.
2. **A maximum length.** In **CIPP → Application Settings**, open **JIT Admin
   Settings** and set **Maximum Duration (ISO 8601)** to 8 hours (`PT8H`), the
   longest template. CIPP then refuses any request for longer, whatever is
   typed on the form.
3. **Approval for Global Administrator**, if a second person should agree to
   it. On the same page, turn on **Require approval for JIT Admin requests**
   and add a rule with Global Administrator under **Roles that need approval**
   and, under **Approver roles**, a CIPP role held by the people who should
   sign it off. An approved request is created without a pass or password: the
   requester then uses **Create Temporary Access Pass** in the **JIT Admins**
   list.
4. **The roles a technician may grant.** See the next section.

## The technicians' role list

`Shoothill - Technician JIT roles` is a JIT role template: a list of roles. It
holds every role the templates use except Global Administrator.

It does nothing until it is chosen on a CIPP custom role, under **JIT Role
Template** on that role's page. From then on, members of that CIPP role can
grant only the roles on the list. `Shoothill - Global admin` is refused for
them when they submit it, and they see only the JIT accounts whose roles are
all on the list. CIPP's built-in admin and superadmin roles are never held to a
list.

- CIPP's built-in editor and readonly roles cannot be given a list. Only a
  custom role can.
- If someone holds two custom roles that each have a list, they can grant only
  what is on both.
- If the list is deleted from CIPP while a custom role still points at it, that
  role's members can grant nothing until another list is chosen or the field is
  cleared.
- CIPP re-imports the list from this repository when the file changes. A role
  added to the file reaches every CIPP role that uses the list at the next
  weekly sync. `tools/Test-JitTemplates.ps1` fails if the file ever holds a role
  that can take a tenant over.

## Use a template

1. In CIPP open **Identity Management → Administration → JIT Admin** and select
   **Add JIT Admin**.
2. Choose the tenant, then the template under **JIT Admin Template
   (optional)**.
3. Check what it filled in: the name and username carry your own account name,
   the roles and the end time match the table above.
4. Choose the **Domain Name**. The tenant's `onmicrosoft.com` domain keeps the
   account off the customer's own domain.
5. Type the **Reason**: the ticket number and the job.
6. Submit. CIPP shows the username and the Temporary Access Pass in the
   result, once. Copy them then.
7. Sign in with the username and the pass. The pass works for one sign-in where
   `Shoothill - Core` set the tenant up. For another sign-in, use **Create
   Temporary Access Pass** on the account in the **JIT Admins** list.
8. When the work is done early, do not leave the account open until the end
   time. On the account in the **JIT Admins** list, use **Set Sign In State**
   to block sign-in and **Revoke all user sessions**. CIPP still deletes it at
   the end time.

One JIT account per technician per tenant at a time. A second request while the
first account still exists is refused, because the username is taken. Wait for
the first to end, or change the username on the form.

## Change a template

1. Edit `tools/New-ShoothillJitTemplates.ps1`, never the JSON files.
2. Run it, then run the check:

   ```powershell
   pwsh -NoProfile -File ./tools/New-ShoothillJitTemplates.ps1
   pwsh -NoProfile -File ./tools/Test-JitTemplates.ps1
   ```

   With a copy of CIPP's source, add `-CippRepositoryPath <path>` to check the
   files against CIPP's own role list and form, and to run CIPP's own listing
   and role-limit code on them. With a copy of the Conditional Access baseline,
   add `-ConditionalAccessRepositoryPath <path>` to check the 14 administrator
   roles above against its policies.
3. The check holds the names, roles, lengths and IDs. Change them there too,
   and the table in this file. Never change a `RowKey`: CIPP would keep the old
   template and add a second one beside it.
4. Add a `CHANGELOG.md` entry.

A template changed in CIPP's own editor is overwritten the next time its file
changes here.

## What the files are

| Setting | Value | Why |
|---|---|---|
| Tenant | All tenants | One set for every customer. A template for all tenants cannot name a user, group, domain or Conditional Access policy, which belong to one tenant. |
| User | New user | Keeps the roles off everyday accounts. It is also the only choice CIPP allows for all tenants. |
| Username | `jit-%cipptechnician%` | CIPP fills in the technician's account name on the form. It is the only variable used. The other one CIPP 11.6.0 fills in is the technician's full sign-in name, which holds an `@` and cannot go in a username. |
| Expiration action | Delete User | No account is left in the tenant. |
| Generate TAP | On | No password to pass on. Meets an MFA requirement with nothing registered. |
| Default for tenant | Off | A template is chosen on purpose, never applied by itself. |
| Notification | None | Left to the form. |
| Reason | Empty | The form cannot be submitted without one. |

## How far this has been tested

The files were checked offline against CIPP 11.6.0 and 11.6.1: CIPP's own code
lists all eight for a tenant, and holds a technician with the role list to its
roles and refuses Global Administrator. Nothing here has been imported into a
CIPP or used on a tenant. On first use, confirm that:

- the eight templates appear under **JIT Admin Templates** and the list under
  **JIT Role Templates** after the import;
- a template fills the form in as the table says, with your own account name
  in the username;
- the account is deleted at the end time;
- a second request, after the first account has been deleted, is accepted with
  the same username.

## References

- CIPP documentation: JIT Admin, JIT Admin Templates, JIT Role Templates and
  JIT Admin Settings, at <https://docs.cipp.app>
- [Microsoft Entra built-in roles](https://learn.microsoft.com/en-us/entra/identity/role-based-access-control/permissions-reference)
- [Configure Temporary Access Pass](https://learn.microsoft.com/en-us/entra/identity/authentication/howto-authentication-temporary-access-pass)

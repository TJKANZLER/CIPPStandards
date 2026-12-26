# Data protection templates

Seven templates for Microsoft Purview: four sensitivity labels, one data loss
prevention (DLP) policy and two retention policies. CIPP imports them from this
repository with the standards templates.

None of them is in a tier template. Each one is a decision for one customer,
and nothing reaches a tenant until a technician deploys it there.

Nothing here encrypts, blocks or deletes:

| Template | What people notice | What it cannot do |
|---|---|---|
| Sensitivity labels | A **Sensitivity** button in Word, Excel, PowerPoint and Outlook, with four labels to choose from | Encrypt a file or stop anyone opening one |
| DLP policy | Nothing | Block an email or a share, or notify anyone |
| Keep email | Nothing | Delete anything |
| Keep files | Nobody can delete a SharePoint site, library or list. SharePoint storage grows | Delete anything |

The customer needs a licence that covers them, such as Microsoft 365 Business
Premium, E3 or E5. Business Basic and Business Standard do not license DLP or
these retention policies.

## Sensitivity labels

| Order | Label | Name in the tenant | Published by | Marking |
|---|---|---|---|---|
| 1 | `Public` | `Shoothill - Public` | `Shoothill - Publish Public` | None |
| 2 | `General` | `Shoothill - General` | `Shoothill - Publish General` | None |
| 3 | `Confidential` | `Shoothill - Confidential` | `Shoothill - Publish Confidential` | Footer: "Classified as Confidential" |
| 4 | `Highly Confidential` | `Shoothill - Highly Confidential` | `Shoothill - Publish Highly Confidential` | Footer: "Classified as Highly Confidential" |

- **For files and email.** Not meetings, sites, groups or Teams.
- **No encryption.** A label records how sensitive something is. The top two
  also add a footer to the document or message, in the wording Microsoft's own
  default labels use. No label stops anyone opening, sending or sharing
  anything.
- **Nothing is applied for anyone.** Each label is published by a policy of its own
  to everyone in the tenant. None of the four policies sets a default label or
  makes people choose one.
- **Each label describes itself.** The description shows when someone points at
  the label. Read the four in the files before the first customer and reword
  them in the generator if they do not suit.

Deploy all four. Each makes its own label and its own publishing policy, and
changes nothing that is already there, so the four can be created in any order.
One policy for all four would be tidier. It is not used because CIPP would then
have to change an existing policy to add the second label, and it sends the
policy's location again when it does: see *How far this has been tested*.

### Check the tenant has no labels first

In CIPP, open **Security & Compliance → Purview Compliance → Sensitivity
Labels** for the tenant. If the list is not empty, do not deploy these.

Microsoft now creates its own default labels for new customers with a suitable
licence, and they use the same four names. CIPP tells the two sets apart by the
`Shoothill - ` in the name and leaves the customer's own labels and their
policy as they are. But people would then see two of each name in the
**Sensitivity** button, with these four listed first. On such a tenant, use
the labels that are there.

### Tell the customer first

- The **Sensitivity** button appears in Office for everyone. Microsoft allows
  up to 24 hours for a new label or a change to reach every app.
- Agree what each label means for their business. The descriptions are a
  starting point.
- Labels in Office on the web need sensitivity labels switched on for
  SharePoint and OneDrive, which is a one-off setting in the Purview portal.

### Afterwards

- **The order.** The labels should be listed least sensitive first. CIPP sets
  each label's place when it deploys it. If Microsoft refuses the place, for
  instance the fourth place when only one label exists yet, CIPP logs a warning
  and carries on. Deployed in the order above they should be right first time.
  In any other order, deploy the four again and they settle.
- **A change made in Purview does not last** once CIPP deploys the label
  again. It writes the label's settings again every time, whether that is a
  second **Remediate Now** or a baseline that fixes the label automatically.
  Change the generator instead.
- **Deploying a label a second time may report a failure.** After writing the
  label, CIPP sends the label's policy its location again. Nobody here has seen
  whether Microsoft accepts "everyone" for a policy that already covers
  everyone. If it refuses, CIPP reports "Could not deploy sensitivity label"
  although the label and its policy are as they should be. This is one reason
  to leave automatic fixing off for these labels.
- **Taking a label away.** CIPP does not remove labels. Microsoft's advice is to
  stop publishing a label and not to delete it: delete that label's own policy,
  `Shoothill - Publish` and the label's name. Content that already carries a
  deleted label stops showing the label's name.

## DLP policy

`Shoothill - UK financial and personal data` watches email, SharePoint and
OneDrive, which includes the files in every team. It does not watch Teams chat
or devices, which need a licence above Business Premium.

The DLP policy arrives in simulation (`TestWithoutNotifications`), and its rules
take no action. Nothing is blocked, nobody is notified and no policy tip is
shown. It records what it finds.

It looks for Microsoft's own built-in types:

| Microsoft's name | What it finds |
|---|---|
| `Credit Card Number` | Credit card numbers |
| `EU Debit Card Number` | Debit card numbers |
| `U.K. National Insurance Number (NINO)` | National Insurance numbers |
| `U.S. / U.K. Passport Number` | Passport numbers |
| `U.K. National Health Service Number` | NHS numbers |

It only counts what goes outside the organisation: email to an outside address,
or a file shared with someone outside.

| Rule | How many in one item | Severity |
|---|---|---|
| `Shoothill - UK data shared outside - low count` | 1 to 9 | Low |
| `Shoothill - UK data shared outside - high count` | 10 or more | High |

The split at 10 is the one Microsoft's own U.K. templates use. Theirs stop
counting at 500. The high-count rule here has no upper limit, so an item with
more than 500 still matches. SWIFT codes, which Microsoft's U.K. Financial Data
template also looks for, are left out on purpose, and so are IBANs: both sit in
the footer of every invoice and would bury the matches that matter.

### See what it found

In the Microsoft Purview portal, open the policy under data loss prevention.
Microsoft shows a simulation's results on the policy's own pages: what was
scanned and which items matched. A simulation runs for up to 15 days, and
Microsoft keeps its results for 30, so look within the month. Existing files
in SharePoint and OneDrive are checked, and only email sent after the policy
arrived.

Activity explorer shows the same matches with more detail, but needs an E5
licence.

### Switching it on is a separate decision

This template only watches. What should happen to a match (a warning, a block,
a report to a manager) is for the customer to decide after seeing what the
simulation found, and there is no template for that yet.

On a tenant where a baseline holds this policy, leave the policy as it is in
Purview. CIPP compares every setting:

- **It reports and can put back** the policy leaving simulation, a block added
  to a rule, a rule switched off, a rule widened to email inside the
  organisation, a changed severity and a location taken off. With automatic
  fixing on, it does.
- **It reports but cannot take off** a notification, an alert, an incident
  report or Teams added by hand. A template from a repository never clears a
  setting. With automatic fixing on, the control fails on every run until the
  addition is removed in Purview.
- **It does not report** a rule added to the policy by hand.

## Retention policies

| Policy | Keeps | Where |
|---|---|---|
| `Shoothill - Keep email for 7 years` | 7 years (2555 days) from the day it was sent or received | Every mailbox |
| `Shoothill - Keep files for 7 years` | 7 years (2555 days) from its last change | Every SharePoint site, OneDrive and Microsoft 365 group |

Both only keep. When someone deletes or changes an item, Microsoft holds a
copy out of sight until the seven years are up. When they are up nothing is
deleted: the policy just stops holding the item. They can be deployed
separately.

**Keep email** has almost no side effects:

- Deleted mail stays in a hidden part of the mailbox, which has its own
  storage allowance.
- When a leaver's account is deleted, the mailbox is kept without a licence.
  Microsoft calls this an inactive mailbox. With this policy in place Microsoft
  never removes one by itself: an administrator deletes it once its mail is
  past seven years.

**Keep files** changes more. Deploy it only where the customer has asked for it:

- Nobody can delete a SharePoint site, a document library or a list while the
  policy covers it. Microsoft shows an error. The site has to be taken out of
  the policy first.
- The copies count towards the customer's SharePoint storage, so storage
  grows and may need buying.
- A leaver's OneDrive files are kept for the seven years.
- A team or a Microsoft 365 group can still be deleted. Microsoft keeps its
  site, and the policy goes on covering it.
- It also keeps the mailbox of every Microsoft 365 group, which is part of a
  group in the same way its files are.

Neither policy keeps Teams chat or channel messages. Microsoft needs a separate
policy for those.

### The customer decides

How long a business keeps personal data is the customer's decision, and UK GDPR
expects them to have a reason for the period. Seven years is a common choice
because it covers the six years financial records are kept for. It is a
suggestion, not legal advice. Record the customer's agreement on the
ticket before deploying either policy.

Leave **Apply Preservation Lock (permanent)** off. With it on, nobody, an
administrator included, can ever switch the policy off or shorten it. The
templates do not ask for it and a baseline cannot apply it. Only that switch on
the deploy form can.

### To stop a policy

In CIPP, open **Security & Compliance → Purview Compliance → Retention
Policies** for the tenant and use **Disable Policy** or **Delete Policy** on its
row. Take it out of any baseline that fixes it automatically first, or the next
run puts it back. SharePoint and OneDrive go on holding their copies for 30
days after a policy is removed.

## Deploy

Use the first way for the first tenant and watch what happens. Start with
Shoothill's own tenant: see *How far this has been tested*.

### Once, from CIPP's own pages

1. Open **Security & Compliance → Purview Compliance** and then **Sensitivity
   Labels**, **DLP Policies** or **Retention Policies**.
2. Select **Deploy Sensitivity Label**, **Deploy DLP Policy** or **Deploy
   Retention Policy**.
3. Under **Select Tenants**, check the box holds only the customers you mean.
   It starts with the tenant you are on, and it offers all tenants.
4. Under **Select a template (optional)**, choose the template. Its settings
   appear under **Parameters (JSON)**. Leave them as they are.
5. For a retention policy, leave **Apply Preservation Lock (permanent)** off.
6. Select **Deploy**, and read the result for each tenant.

For the labels, do this four times in the order of the table: `Public`,
`General`, `Confidential`, `Highly Confidential`.

### From a baseline

A baseline shows which tenants lack a template, and can create it there. Use a
baseline that holds only customers who have agreed to it, not a tier baseline.

Four add-on baselines hold these controls ready-made, one for each decision:

| Baseline | Holds |
|---|---|
| `Shoothill - Add-on: Sensitivity labels` | The four labels |
| `Shoothill - Add-on: DLP simulation` | The DLP policy |
| `Shoothill - Add-on: Keep email for 7 years` | The keep-email policy |
| `Shoothill - Add-on: Keep files for 7 years` | The keep-files policy |

Import the one wanted from **Baselines**, **Browse Catalog**, switch **Disable
Scheduled Runs** on, and assign only the customers who have agreed: steps 3 and
4 of [DEPLOYMENT.md](DEPLOYMENT.md). Every control in an add-on reports only.
To create a label or a policy on a tenant, run the baseline for the tenant and
use **Remediate Now** on that control's row on the **Alignment** tab. Leave
automatic fixing off: an update from this repository switches it off again.

To build a baseline by hand instead, add the control and choose the template:

| Control | Choose the template under | Add it |
|---|---|---|
| **Sensitivity Label Template** | **Select Sensitivity Label Template** | Four times, once for each label |
| **DLP Compliance Policy Template** | **Select DLP Compliance Policy Template** | Once |
| **Retention Compliance Policy Template** | **Select Retention Compliance Policy Template** | Once for each policy wanted |

Left to report, a control changes nothing. For labels and retention policies it
shows whether one with that name exists. For the DLP policy it compares every
setting.

With **Automatically fix this when the setting drifts** on:

- a label or a retention policy is created where it is missing. On every run
  after that CIPP sends its settings again, the policy's location included,
  and that may be reported as a failure: see *How far this has been tested*;
- the DLP policy is created where it is missing, and corrected only when it
  differs.

## Change a template

Change `tools/New-ShoothillPurviewTemplates.ps1`, run it, and run the checks:

```powershell
pwsh ./tools/New-ShoothillPurviewTemplates.ps1
pwsh ./tools/Test-PurviewTemplates.ps1
pwsh ./tools/Test-PurviewTemplates.ps1 -CippRepositoryPath <path to a copy of CIPP>
```

Do not change a name or a `RowKey`. CIPP finds a label, a policy or a rule in a
tenant by its name, and its own copy of a template by the `RowKey`. A renamed
label or policy is created again next to the old one, in every tenant that has
it.

The second check runs CIPP's own code on the files: the code that imports a
repository file, the code that saves a template, the code that lists them, and
the Baselines code that checks a tenant and deploys to it. Microsoft is replaced
by a stand-in, so no tenant is contacted.

## What the files are

| Folder | Files | CIPP template type |
|---|---|---|
| `SensitivityLabelTemplate/` | Four, one for each label | Sensitivity Label Templates |
| `DlpCompliancePolicyTemplate/` | One | DLP Policy Templates |
| `RetentionCompliancePolicyTemplate/` | Two | Retention Policy Templates |

Each file is a row for CIPP's templates table, with the three columns CIPP
writes when a template is saved from its own pages. After the import they are
listed under **Security & Compliance → Purview Compliance**, on the three
template pages named in the table.

A DLP template that comes from a repository only adds and changes what it
holds. It never clears a setting or removes a location in a tenant.

## How far this has been tested

The files were checked offline against CIPP 11.6.0 and 11.6.1. CIPP's own code
imports all seven files, saves each template as the file holds it, lists all
seven, and on a stand-in tenant creates exactly what the files hold, leaves a
customer's own labels and policies alone, and puts back simulation and a removed
block.

Nothing here has been imported into a CIPP or deployed to a tenant. The
stand-in accepts whatever it is sent, so it cannot show that Microsoft accepts
every setting. Deploy each template to Shoothill's own tenant first and
confirm that:

- the seven templates appear on the three template pages after the import;
- each deploy reports success, and the label, policy and rules appear in the
  Purview portal as the tables above describe them;
- a second deploy of a label or a retention policy also reports success. CIPP
  then sends "add all locations" to a policy that already has them, and whether
  Microsoft accepts that has not been seen. The check runs it both ways. If
  Microsoft refuses, the label or the retention rule is still written and the
  policy is left as it was, but CIPP reports "Could not deploy sensitivity
  label" or "Could not update retention compliance policy". A first deploy
  never sends it;
- the four labels are listed least sensitive first, and appear in Word and
  Outlook within a day with the right descriptions and footers;
- the DLP policy shows as in simulation, and a baseline that holds it reports
  no difference once it is in place;
- a test email to an outside address holding a card number is recorded by the
  simulation and arrives as normal.

## References

- CIPP documentation, at <https://docs.cipp.app>
- [Microsoft Purview service description](https://learn.microsoft.com/en-us/office365/servicedescriptions/microsoft-365-service-descriptions/microsoft-365-tenantlevel-services-licensing-guidance/microsoft-purview-service-description), for what each licence covers
- [Default sensitivity labels and policies](https://learn.microsoft.com/en-us/purview/default-sensitivity-labels-policies)
- [Create and configure sensitivity labels and their policies](https://learn.microsoft.com/en-us/purview/create-sensitivity-labels)
- [What the DLP policy templates include](https://learn.microsoft.com/en-us/purview/dlp-policy-templates-include)
- [Learn about simulation mode](https://learn.microsoft.com/en-us/purview/dlp-simulation-mode-learn)
- [Learn about retention policies and retention labels](https://learn.microsoft.com/en-us/purview/retention)
- [Learn about retention for SharePoint and OneDrive](https://learn.microsoft.com/en-us/purview/retention-policies-sharepoint)
- [Learn about retention for Exchange](https://learn.microsoft.com/en-us/purview/retention-policies-exchange)

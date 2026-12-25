# Email signature rule

One Exchange mail flow rule that adds the company signature to every email a tenant sends. Exchange adds it after the message is sent, so it works from every device and mail app with nothing to install, and a new starter gets it as soon as their account has a job title.

It is opt-in per customer. It is not part of any tier baseline.

## Choose a template

| Template in CIPP | File | Shows from the sender's 365 account |
|---|---|---|
| `Shoothill - Email signature` | `TransportTemplate/Shoothill-Email-Signature.json` | Name, job title |
| `Shoothill - Email signature with mobile` | `TransportTemplate/Shoothill-Email-Signature-With-Mobile.json` | Name, job title, mobile number |

Both then show the company phone number, the website, and small print: the customer's footer text followed by a fixed confidentiality sentence. The logo sits to the left.

A tenant gets one of the two, never both. They differ by the mobile line and nothing else.

Use the mobile version only when the mobile numbers on the accounts are work numbers. Whatever is in an account's **Mobile phone** field is shown to everyone that person emails, and that field often holds a personal number put there for sign-in or contact.

A field the account leaves empty adds nothing: no blank line and no stray label.

## Tell the customer first

These are limits of a signature added by Exchange. None can be changed in the template.

- Staff do not see the signature while writing, and it is not on the copy in Sent Items.
- It is added once per conversation. A reply in a thread that already carries the signature gets none, so the person replying is not named at the bottom. On a reply to a thread without it, the signature goes at the very end, under the quoted messages.
- The logo is a linked picture. Some recipients see it only after choosing to download pictures.
- Encrypted and digitally signed messages go out without it, and so do meeting invitations and replies.
- Anything else sent from inside the organisation gets it too: shared mailboxes, scanners, and systems that send through a company mailbox.
- It does not remove signatures staff have set up themselves. Until those are taken out, their mail carries both.

## What to collect

Six CIPP custom variables, set on the tenant itself. Leave each variable's type as the default text type.

| Variable | What it is | Example | Rules |
|---|---|---|---|
| `signaturelogourl` | Address of the logo | `https://www.example.com/logo.png` | `https://`, public, ending `.png`, `.jpg`, `.jpeg` or `.gif`. Letters, digits and `. _ ~ / -` only. About 320 pixels wide; it is shown at 160. Use a solid background: a see-through logo with dark lettering disappears in dark mode. Host it somewhere that will not move. |
| `signaturecolour` | Colour of the name, the divider and the link | `#1F4E79` | Six-digit hex colour. |
| `signaturephone` | Company phone number | `01234 567890` | Digits, spaces and brackets, with an optional leading `+`. |
| `signaturewebsite` | Website | `www.example.com` | The site name alone: no `https://`, no path. |
| `signaturefooter` | First paragraph of the small print | `Example Trading Ltd, 1 Example Street, Exampleton EX1 1EX. Registered in England and Wales, company number 00000000.` | One line of plain text, 10 to 1,500 characters, without `<`, `>` or `%`. For a UK limited company this is where the registered name, company number, place of registration and registered office address go. |
| `signaturemode` | The safety catch | `Audit`, later `Enforce` | Set it last. See below. |

Rules for all six:

- **Set them on the tenant, never as global variables or on a tenant group.** A global `signaturemode` would switch the rule on for every tenant that has the template.
- **Never create a CIPP variable called `displayname`, `title` or `mobilephone`**, at any level that reaches the tenant. Exchange's own fields are written `%%DisplayName%%`, `%%Title%%` and `%%MobilePhone%%`, CIPP would fill the middle of them with its own value, and every signature would show that value with a percent sign either side.

### The safety catch

The rule's mode is the variable `signaturemode`, and it has no default.

- **Not set.** CIPP sends Exchange the text `%signaturemode%`, which is not a mode. Exchange refuses and no rule is made. The baseline run reports the error. That is the template refusing to deploy to a tenant nobody has prepared.
- **`Audit`.** The rule exists and adds nothing. Exchange only logs what it would have done.
- **`Enforce`.** The signature is added.

The catch covers `signaturemode` only. A different variable left unset is not refused: its name would be sent out as text, for example `%signaturephone%` in every email. Step 6 below is the check for that, and it is the reason the rule starts in `Audit`.

## Before you start

1. The customer has accepted the limits above and chosen a template.
2. Every account that sends mail has its **Job title** filled in, and for the mobile version its **Mobile phone** holds a work number or nothing.
3. Find what already adds a signature or disclaimer, and agree what happens to each:
   - signatures staff have set up in Outlook;
   - a mail flow rule that adds a disclaimer. One without an exception adds its text again on every reply;
   - a signature service that routes mail through a connector. Do not run both.
4. Look at the tenant's other mail flow rules. One that stops processing more rules, or sends mail out through a connector, has to sit below the signature rule.
5. The logo is hosted and its address opens in a private browser window.

## Deploy

1. **Check the values.** PowerShell 7, on your own computer. Nothing is sent anywhere:

   ```powershell
   ./tools/New-SignaturePreview.ps1 -LogoUrl 'https://www.example.com/logo.png' -Colour '#1F4E79' `
       -Phone '01234 567890' -Website 'www.example.com' `
       -Footer 'Example Trading Ltd, 1 Example Street, Exampleton EX1 1EX. Registered in England and Wales, company number 00000000.' `
       -OutputDirectory ~/signature-preview
   ```

   It refuses a value that would break the signature. Otherwise it writes four pages: each template, for a sender with every field filled and for one with no job title or mobile. Open them, and send the customer the one they chose. Keep the output folder outside this repository.

2. **Set five variables** on the tenant's **Custom Variables** in CIPP, with exactly the values that passed step 1. Leave `signaturemode` for now.

3. **Add the control.** Make a baseline that holds this one control and nothing else, add **Transport Rule Template** to it, and choose the template under **Select Transport Rule Template**. Leave **Overwrite existing transport rules** on. Switch on **Automatically fix this when the setting drifts** for the control: without it CIPP only reports whether a rule of that name exists. Assign the tenant.

   Do not add the control to a tier baseline. Every tenant on the tier would be given it.

4. **Set `signaturemode` to `Audit`** and run the baseline for the tenant. CIPP creates the rule at the bottom of the tenant's rule list, in test mode.

5. **Put the rule in the right place.** In the Exchange admin centre, move it above any rule from step 4 of *Before you start*. CIPP never sets or changes a rule's position.

6. **Read the rule.** Open it in the Exchange admin centre and look at the disclaimer text. It must hold the customer's own logo address, colour, phone number, website and footer. Search it for `%signature`: there must be no match. A match is a variable that was not set or was misspelled. Fix it in CIPP, run the baseline again, and look again.

7. **Pilot.** Still in the Exchange admin centre, add a condition to the rule: the sender is a member of a pilot group, or one named person. CIPP keeps conditions and exceptions it did not set.

8. **Go live for the pilot.** Change `signaturemode` to `Enforce` and run the baseline. Exchange can take up to 30 minutes to apply a rule change. Then, from a pilot mailbox, with any personal signature removed, check the copy that arrives:
   - a new email written in Outlook, and one from a phone;
   - a plain-text email;
   - a reply inside a thread that already has the signature: no second copy;
   - a meeting invitation: no signature;
   - an account with no job title: no gap where the title would be.

9. **Go live for everyone.** Remove the pilot condition from the rule.

Not everyone needs to get it. To leave a mailbox or a group out, add an exception on the sender to the rule in Exchange. To sign mail to outside recipients only, add the condition that the recipient is outside the organisation. CIPP keeps both.

Do not edit the things the template sets: the disclaimer text, the test mode, the calendar exception, or the exception on subject or body text. CIPP puts them back on the next run.

## Afterwards

| To do this | Do this |
|---|---|
| Change the phone number, colour, logo, website or footer | Run step 1 with the new values, change the variable in CIPP, and run the baseline. |
| Stop the signature now | Disable the rule in the Exchange admin centre. CIPP does not switch it back on. |
| Stop it and keep it stopped | Set `signaturemode` back to `Audit` and run the baseline. |
| Remove it | Take the tenant off the baseline, then delete the rule in Exchange. CIPP does not delete rules. |
| Move between the two templates | Change the template in the control, run the baseline, then delete the other rule in Exchange. The two rules have different names, so the old one is not replaced. |

A change to the template in this repository reaches CIPP with the weekly import and is applied to each tenant on its next run. Nobody has to do anything.

CIPP can also deploy a transport rule template to a tenant once, by hand, without a baseline. The variables and the safety catch work the same way, but nothing then keeps the rule in step with the variables or the template.

## What the rule is

| Setting | Value | Why |
|---|---|---|
| Applies to | Mail from senders inside the organisation | Internal and external recipients alike. |
| Action | Append the signature | |
| If the message cannot be changed | Deliver it without the signature | The other choices are to wrap the message inside a new one or to reject it. |
| Except | The subject or body matches the last sentence of the small print | Microsoft's own method for one signature per conversation. The pattern allows for the words being re-wrapped or quoted by a mail app. |
| Except | The message is a meeting invitation or reply | |
| Mode | `%signaturemode%` | The safety catch. |
| Position, on or off, stop processing more rules | Not set | CIPP re-applies the template on every run, so a rule that set these would undo what a technician had arranged. A new rule is switched on and goes to the bottom of the list. |

The fixed sentence at the end of the small print reads: *This email and any attachments are confidential and intended only for the person or organisation they are addressed to. If you have received it in error, please tell the sender and delete it.* The exception depends on it, so the two can only be changed together, in `tools/New-ShoothillTransportTemplates.ps1`.

Exchange allows 5,000 characters for the whole signature including the HTML. The templates use about 1,150, and step 1 checks the total with the customer's values in place.

## How far this has been tested

`tools/Test-TransportTemplates.ps1` checks the two files, and with a clone of CIPP it runs CIPP's own variable code on them offline: every value arrives intact, Exchange's sender fields are left alone, and with `signaturemode` missing the mode is not one Exchange accepts. Checked against CIPP 11.6.1.

Neither template has been deployed to a tenant from this repository. On the first deployment, confirm two things the offline check cannot: that the run with `signaturemode` unset fails and leaves no rule behind, and that a condition added by hand in step 7 is still there after the next run.

## References

- Microsoft, [Organization-wide message disclaimers, signatures, footers, or headers in Exchange Online](https://learn.microsoft.com/en-us/exchange/security-and-compliance/mail-flow-rules/disclaimers-signatures-footers-or-headers) (updated 5 December 2026): the sender fields, the fallback choices, and the exception for one disclaimer per conversation.
- Microsoft, [Mail flow rule actions in Exchange Online](https://learn.microsoft.com/en-us/exchange/security-and-compliance/mail-flow-rules/mail-flow-rule-actions) (updated 5 December 2026): the 5,000 character limit.
- Microsoft, [Mail flow rules (transport rules) in Exchange Online](https://learn.microsoft.com/en-us/exchange/security-and-compliance/mail-flow-rules/mail-flow-rules) (updated 10 July 2026): up to 30 minutes for a change to apply.

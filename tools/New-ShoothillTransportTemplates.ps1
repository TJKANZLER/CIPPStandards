#Requires -Version 7.0

<#
.SYNOPSIS
    Generates the Exchange mail flow (transport) rule templates in TransportTemplate/.
.DESCRIPTION
    Each file is a CIPP template row: CIPP writes it to its templates table under the
    file's own RowKey, so the RowKeys below must never change. A changed RowKey would
    leave the old template behind and break any baseline that selected it.
#>
[CmdletBinding()]
param(
    [string]$RepositoryRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'
$templateRoot = Join-Path $RepositoryRoot 'TransportTemplate'
New-Item -ItemType Directory -Path $templateRoot -Force | Out-Null

function Write-TransportTemplate {
    param(
        [Parameter(Mandatory)][string]$Guid,
        [Parameter(Mandatory)][string]$FileName,
        [Parameter(Mandatory)][System.Collections.IDictionary]$Rule
    )
    # JSON is kept as an object, not a string, so a change shows up readably in a diff.
    # CIPP's importer accepts either form.
    $row = [ordered]@{
        PartitionKey = 'TransportTemplate'
        RowKey       = $Guid
        GUID         = $Guid
        JSON         = $Rule
    }
    $row | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath (Join-Path $templateRoot $FileName) -Encoding utf8
}

# %%Name%% are Exchange's own tokens, filled per sender from their 365 account.
# %name% are CIPP custom variables, filled per tenant when CIPP deploys the rule.
#
# Attributes use single quotes: Exchange limits the text to 5,000 characters including
# tags, and a double quote costs extra characters once CIPP has encoded it.
#
# Every token sits in its own <div> with no label in front of it. Exchange writes
# nothing for a field the sender's account leaves empty, so the line disappears
# instead of leaving a stray "Mobile:" behind.
#
# The small print sits in its own table. In the same table as the logo it stretches
# the logo column and pushes the name to the far right.
function New-SignatureHtml {
    param([switch]$WithMobile)

    $mobileLine = if ($WithMobile) { "<div>%%MobilePhone%%</div>" } else { '' }
    $lines = @(
        "<br>"
        "<table cellpadding='0' cellspacing='0' border='0' style='font-family:Arial,Helvetica,sans-serif;color:#333333'>"
        "<tr>"
        "<td width='176' style='width:176px;padding:0 16px 0 0;vertical-align:middle'><img src='%signaturelogourl%' width='160' alt='' style='display:block;border:0;width:160px;height:auto'></td>"
        "<td style='padding:0 0 0 16px;border-left:2px solid %signaturecolour%;vertical-align:middle;font-size:10pt;line-height:14pt'>"
        "<div style='font-size:11pt;font-weight:bold;color:%signaturecolour%'>%%DisplayName%%</div>"
        "<div>%%Title%%</div>"
        $mobileLine
        "<div>%signaturephone%</div>"
        "<div><a href='https://%signaturewebsite%' style='color:%signaturecolour%;text-decoration:none'>%signaturewebsite%</a></div>"
        "</td>"
        "</tr>"
        "</table>"
        "<table cellpadding='0' cellspacing='0' border='0' style='font-family:Arial,Helvetica,sans-serif'>"
        "<tr>"
        "<td style='padding:12px 0 0 0;font-size:8pt;line-height:11pt;color:#8a8a8a'>%signaturefooter%<br><br>This email and any attachments are confidential and intended only for the person or organisation they are addressed to. If you have received it in error, please tell the sender and delete it.</td>"
        "</tr>"
        "</table>"
    )
    # One line with nothing between the tags: every character counts against the limit.
    -join $lines
}

function New-SignatureRule {
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][string]$Comments,
        [switch]$WithMobile
    )
    # No Priority, Enabled or StopRuleProcessing. CIPP re-applies a template on every
    # run, so a rule that set its own position or state would undo a technician's.
    [ordered]@{
        name                                 = $Name
        comments                             = $Comments
        # Mail from inside the organisation, to anyone. A condition or exception added
        # to the rule by hand in Exchange is kept: CIPP only sets what is listed here.
        FromScope                            = 'InOrganization'
        ApplyHtmlDisclaimerLocation          = 'Append'
        ApplyHtmlDisclaimerText              = (New-SignatureHtml -WithMobile:$WithMobile)
        # A message Exchange cannot alter (encrypted or digitally signed) goes out as
        # written, without the signature, rather than wrapped inside a new message.
        ApplyHtmlDisclaimerFallbackAction    = 'Ignore'
        # Skips a message that already carries the signature, so replies in a thread do
        # not collect one copy each. It matches the last sentence of the small print,
        # which must stay in the HTML above. \W* lets the words be split by any spacing,
        # line break or quote mark a mail app puts between them.
        ExceptIfSubjectOrBodyMatchesPatterns = @('in\W*error\W*please\W*tell\W*the\W*sender\W*and\W*delete\W*it')
        # Meeting invitations and replies are left alone.
        ExceptIfMessageTypeMatches           = 'Calendaring'
        # The safety catch. Audit = the rule exists and adds nothing; Enforce = live.
        # With the variable missing this stays as literal text, which Exchange rejects,
        # so a tenant that has not been prepared never gets the rule.
        Mode                                 = '%signaturemode%'
    }
}

$needs = 'Needs six CIPP variables on the tenant: signaturelogourl, signaturecolour, signaturephone, signaturewebsite, signaturefooter and signaturemode. Set signaturemode last: until it is set, Exchange refuses to create the rule. See EMAIL-SIGNATURE.md in the repository.'

$baseRule = New-SignatureRule -Name 'Shoothill - Email signature' -Comments "Adds the company signature to mail sent from inside the organisation: the sender's name and job title, the company phone number, website and small print. $needs"
Write-TransportTemplate -Guid '4c0ec7d2-9cc2-5e99-846f-c725905cc72c' -FileName 'Shoothill-Email-Signature.json' -Rule $baseRule

$mobileRule = New-SignatureRule -WithMobile -Name 'Shoothill - Email signature with mobile' -Comments "The company signature with the sender's mobile number added. The number comes from the sender's 365 account and is shown to everyone they email, so check the accounts hold work numbers first. Use this or 'Shoothill - Email signature' on a tenant, never both. $needs"
Write-TransportTemplate -Guid '07c53af3-c747-59e6-b650-f66637a3d9e5' -FileName 'Shoothill-Email-Signature-With-Mobile.json' -Rule $mobileRule

Write-Output "Generated 2 CIPP transport rule templates in $templateRoot."

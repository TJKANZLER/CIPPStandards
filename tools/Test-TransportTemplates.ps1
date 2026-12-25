#Requires -Version 7.0

<#
.SYNOPSIS
    Checks the transport rule templates in TransportTemplate/.
.DESCRIPTION
    Without parameters it checks the files alone. With -CippRepositoryPath it also runs
    CIPP's own variable replacement on the signature template, offline, with sample
    values: the table reads are replaced by stand-ins and no CIPP instance is contacted.
    tools/New-SignaturePreview.ps1 draws the finished signature for a look in a browser.
#>
[CmdletBinding()]
param(
    [string]$RepositoryRoot = (Split-Path -Parent $PSScriptRoot),
    [string]$CippRepositoryPath
)

$ErrorActionPreference = 'Stop'
$templateRoot = Join-Path (Resolve-Path -LiteralPath $RepositoryRoot).Path 'TransportTemplate'
$errors = [System.Collections.Generic.List[string]]::new()

# File name -> the RowKey CIPP stores it under, the rule's name and the Exchange tokens
# it may use. A RowKey must never change once published: CIPP would keep the old row and
# a baseline that selected it would break. The token lists are exact on purpose: the
# plain signature must never show a mobile number.
$expected = [ordered]@{
    'Shoothill-Email-Signature.json'             = @{
        RowKey = '4c0ec7d2-9cc2-5e99-846f-c725905cc72c'
        Name   = 'Shoothill - Email signature'
        Tokens = @('DisplayName', 'Title')
    }
    'Shoothill-Email-Signature-With-Mobile.json' = @{
        RowKey = '07c53af3-c747-59e6-b650-f66637a3d9e5'
        Name   = 'Shoothill - Email signature with mobile'
        Tokens = @('DisplayName', 'MobilePhone', 'Title')
    }
}
# The exact rule parameters a template carries. Priority, Enabled, State and
# StopRuleProcessing are deliberately absent: CIPP re-applies a template on every run,
# so a rule that set its own position or state would undo a technician's.
$ruleParameters = @('name', 'comments', 'FromScope', 'ApplyHtmlDisclaimerLocation', 'ApplyHtmlDisclaimerText',
    'ApplyHtmlDisclaimerFallbackAction', 'ExceptIfSubjectOrBodyMatchesPatterns', 'ExceptIfMessageTypeMatches', 'Mode')
$fixedValues = [ordered]@{
    FromScope                         = 'InOrganization'
    ApplyHtmlDisclaimerLocation       = 'Append'
    ApplyHtmlDisclaimerFallbackAction = 'Ignore'
    ExceptIfMessageTypeMatches        = 'Calendaring'
    Mode                              = '%signaturemode%'
}
$signatureVariables = @('signaturecolour', 'signaturefooter', 'signaturelogourl', 'signaturemode', 'signaturephone', 'signaturewebsite')
# The tokens Exchange Online fills in a disclaimer, from Microsoft's "Organization-wide
# message disclaimers, signatures, footers, or headers in Exchange Online" (5 December 2026).
# Anything else, the on-premises names included, is sent out as typed.
$exchangeTokens = @('City', 'Company', 'CountryOrRegion', 'Department', 'DisplayName', 'Fax', 'FirstName', 'HomePhone',
    'Initials', 'LastName', 'Manager', 'MobilePhone', 'Notes', 'Office', 'Pager', 'Phone', 'PostalCode', 'PostOfficeBox',
    'StateOrProvince', 'StreetAddress', 'Title', 'UserPrincipalName', 'WindowsEmailAddress')
# Names CIPP keeps for itself (Get-CIPPTextReplacement). A custom variable cannot use one.
$cippReserved = @('serial', 'systemroot', 'systemdrive', 'system32', 'osdrive', 'temp', 'tenantid', 'tenantfilter',
    'initialdomain', 'initialdomainprefix', 'tenantname', 'partnertenantid', 'samappid', 'userprofile', 'username',
    'userdomain', 'windir', 'programfiles', 'programfiles(x86)', 'programdata', 'cippuserschema', 'cippurl',
    'defaultdomain', 'organizationid', 'globaladminsid', 'deviceadminsid')
# Exchange's limit is 5,000 characters including tags. 2,000 for the template leaves
# 3,000 for the values that replace the variables, the footer above all.
$maximumTemplateLength = 2000

function Get-ExchangeTokenNames {
    param([string]$Text)
    @([regex]::Matches($Text, '%%([A-Za-z]+)%%') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
}
function Get-CippVariableNames {
    param([string]$Text)
    # %%Token%% belongs to Exchange; what is left between single % signs is CIPP's.
    $withoutExchange = [regex]::Replace($Text, '%%[A-Za-z]+%%', '')
    @([regex]::Matches($withoutExchange, '%([A-Za-z0-9_.()-]+)%') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
}

if (-not (Test-Path -LiteralPath $templateRoot -PathType Container)) {
    [Console]::Error.WriteLine("ERROR: Missing template directory: $templateRoot")
    exit 1
}

foreach ($file in Get-ChildItem -LiteralPath $templateRoot -File -Recurse) {
    if ($file.Directory.FullName -ne $templateRoot -or -not $expected.Contains($file.Name)) {
        $errors.Add("Unexpected file in TransportTemplate: $($file.Name). CIPP imports every JSON file it finds there.")
    }
}

$rules = [ordered]@{}
foreach ($fileName in $expected.Keys) {
    $want = $expected[$fileName]
    $path = Join-Path $templateRoot $fileName
    if (-not (Test-Path -LiteralPath $path)) { $errors.Add("Missing transport template file: $fileName."); continue }
    try { $row = Get-Content -LiteralPath $path -Raw | ConvertFrom-Json -Depth 30 }
    catch { $errors.Add("Invalid JSON in $fileName`: $($_.Exception.Message)"); continue }

    foreach ($column in $row.PSObject.Properties.Name) {
        if ($column -cnotin @('PartitionKey', 'RowKey', 'GUID', 'JSON')) {
            $errors.Add("$fileName carries the column '$column'. Package, SHA, Source and the like are set by CIPP, not by the repository.")
        }
    }
    if ($row.PartitionKey -cne 'TransportTemplate') { $errors.Add("$fileName must have PartitionKey TransportTemplate.") }
    if ($row.RowKey -cne $want.RowKey -or $row.GUID -cne $want.RowKey) { $errors.Add("$fileName must keep RowKey and GUID $($want.RowKey).") }
    if ($row.JSON -isnot [System.Management.Automation.PSCustomObject]) { $errors.Add("$fileName must hold its rule as a JSON object."); continue }

    $rule = $row.JSON
    $rules[$fileName] = $rule
    $present = @($rule.PSObject.Properties.Name)
    foreach ($parameter in $present) {
        if ($parameter -cnotin $ruleParameters) { $errors.Add("$fileName sets '$parameter', which is not one of the rule parameters this repository allows.") }
    }
    foreach ($parameter in $ruleParameters) {
        if ($present -cnotcontains $parameter) { $errors.Add("$fileName is missing '$parameter'.") }
    }
    if ($rule.name -cne $want.Name) { $errors.Add("$fileName must be named '$($want.Name)'. CIPP finds the rule on a tenant by this name, so a new name leaves the old rule behind.") }
    if ([string]::IsNullOrWhiteSpace("$($rule.comments)")) { $errors.Add("$fileName needs a comment saying what the rule does.") }
    foreach ($key in $fixedValues.Keys) {
        if ($rule.$key -isnot [string] -or $rule.$key -cne $fixedValues[$key]) { $errors.Add("$fileName`: $key must be '$($fixedValues[$key])'.") }
    }

    $html = "$($rule.ApplyHtmlDisclaimerText)"
    if ($html.Contains('"')) { $errors.Add("$fileName`: the HTML must use single quotes only.") }
    if ($html -match '[\r\n\t]') { $errors.Add("$fileName`: the HTML must be one line.") }
    if ($html.Length -gt $maximumTemplateLength) {
        $errors.Add("$fileName`: the HTML is $($html.Length) characters; keep it to $maximumTemplateLength so the variable values still fit in Exchange's 5,000.")
    }
    foreach ($tag in 'table', 'tr', 'td', 'div', 'a') {
        $opened = [regex]::Matches($html, "<$tag[\s>]").Count
        $closed = [regex]::Matches($html, "</$tag>").Count
        if ($opened -ne $closed) { $errors.Add("$fileName`: $opened <$tag> opened but $closed closed.") }
    }
    if ($html -match '(?i)<script|<style|<link|javascript:|\son\w+\s*=') { $errors.Add("$fileName`: the HTML must not carry scripts, style sheets or event handlers.") }

    $tokens = @(Get-ExchangeTokenNames -Text $html)
    foreach ($token in $tokens) {
        if ($token -cnotin $exchangeTokens) { $errors.Add("$fileName`: %%$token%% is not a token Exchange Online fills in.") }
    }
    if (($tokens -join ',') -cne (@($want.Tokens | Sort-Object) -join ',')) {
        $errors.Add("$fileName must use exactly these sender fields: $($want.Tokens -join ', '). It uses: $($tokens -join ', ').")
    }
    # A label in front of a token would be left behind when the sender's field is empty.
    foreach ($match in [regex]::Matches($html, '<div[^>]*>([^<]*)%%[A-Za-z]+%%([^<]*)</div>')) {
        if ($match.Groups[1].Value.Trim() -or $match.Groups[2].Value.Trim()) {
            $errors.Add("$fileName`: a sender field shares its line with other text ('$($match.Value)'), which would be left behind when the field is empty.")
        }
    }
    if ([regex]::Matches($html, '%%[A-Za-z]+%%').Count -ne [regex]::Matches($html, '<div[^>]*>%%[A-Za-z]+%%</div>').Count) {
        $errors.Add("$fileName`: every sender field must sit alone in its own <div>.")
    }

    $used = @(Get-CippVariableNames -Text ($rule | ConvertTo-Json -Depth 10))
    if (($used -join ',') -cne ($signatureVariables -join ',')) {
        $errors.Add("$fileName must use exactly these CIPP variables: $($signatureVariables -join ', '). It uses: $($used -join ', ').")
    }
    foreach ($variable in $used) {
        if ($variable -in $cippReserved) { $errors.Add("$fileName`: %$variable% is a name CIPP reserves.") }
        if ($variable -in $exchangeTokens) { $errors.Add("$fileName`: the CIPP variable %$variable% shares its name with an Exchange token.") }
    }
    # A variable inside an attribute other than these would let a value break out of it.
    foreach ($match in [regex]::Matches($html, "(\w[\w-]*)='([^']*%[a-z]+%[^']*)'")) {
        if ($match.Groups[1].Value -cnotin @('src', 'href', 'style')) { $errors.Add("$fileName`: a CIPP variable sits in the attribute '$($match.Groups[1].Value)'.") }
    }

    # The exception that stops the signature stacking up in a thread only works if it
    # matches text the rule itself adds, and only that.
    $patterns = @($rule.ExceptIfSubjectOrBodyMatchesPatterns)
    if ($rule.ExceptIfSubjectOrBodyMatchesPatterns -isnot [array] -or $patterns.Count -ne 1 -or $patterns[0] -isnot [string]) {
        $errors.Add("$fileName`: ExceptIfSubjectOrBodyMatchesPatterns must be a list holding one pattern. A bare string is split on commas.")
    }
    else {
        $pattern = $patterns[0]
        if ($pattern -match '[%,]') { $errors.Add("$fileName`: the thread exception must not hold a variable or a comma.") }
        $visible = [regex]::Replace($html, '<[^>]+>', ' ')
        $fixedText = [regex]::Replace($visible, '%%?[A-Za-z]+%%?', ' ')
        if ($fixedText -notmatch $pattern) {
            $errors.Add("$fileName`: the thread exception does not match the fixed text of the signature, so every reply would get another copy.")
        }
        foreach ($sample in @(
                "in error,`r`nplease tell the sender and delete it"
                "in error, please tell the sender and`r`n> delete it"
                'IN ERROR, PLEASE TELL THE SENDER AND DELETE IT'
                "in error, please&nbsp;tell the sender and delete it".Replace('&nbsp;', [string][char]0xA0)
            )) {
            if ($sample -notmatch $pattern) { $errors.Add("$fileName`: the thread exception misses the signature once a mail app has re-wrapped it: '$($sample -replace '\s+', ' ')'.") }
        }
        foreach ($sample in @(
                'If you have received this email in error, please notify the sender immediately and delete it.'
                'This email is confidential and intended only for the addressee.'
                'Please tell the sender if this was sent in error.'
            )) {
            if ($sample -match $pattern) { $errors.Add("$fileName`: the thread exception also matches a common disclaimer from other organisations: '$sample'.") }
        }
    }
}

foreach ($duplicate in $rules.Values | Group-Object { "$($_.name)".ToLowerInvariant() } | Where-Object Count -gt 1) {
    $errors.Add("Two transport templates share the rule name '$($duplicate.Name)'. CIPP matches rules by name.")
}

# The two signatures must differ by the mobile line and nothing else.
$plain = $rules['Shoothill-Email-Signature.json']
$mobile = $rules['Shoothill-Email-Signature-With-Mobile.json']
if ($plain -and $mobile) {
    $mobileLine = '<div>%%MobilePhone%%</div>'
    $mobileHtml = "$($mobile.ApplyHtmlDisclaimerText)"
    if ([regex]::Matches($mobileHtml, [regex]::Escape($mobileLine)).Count -ne 1 -or
        $mobileHtml.Replace($mobileLine, '') -cne "$($plain.ApplyHtmlDisclaimerText)") {
        $errors.Add('The two signatures must be identical apart from the single mobile line.')
    }
    foreach ($key in $ruleParameters | Where-Object { $_ -notin 'name', 'comments', 'ApplyHtmlDisclaimerText' }) {
        if (($plain.$key | ConvertTo-Json -Compress) -cne ($mobile.$key | ConvertTo-Json -Compress)) { $errors.Add("The two signatures must agree on $key.") }
    }
    if ("$($mobile.comments)" -notmatch 'never both') { $errors.Add('The mobile signature must say in its comment that a tenant gets one signature template, never both.') }
}

if ($CippRepositoryPath -and $rules.Count -gt 0) {
    $core = Join-Path (Resolve-Path -LiteralPath $CippRepositoryPath).Path 'backend/Modules/CIPPCore/Public'
    $sources = @('Get-CIPPTextReplacement.ps1', 'Resolve-CIPPTransportRuleTemplate.ps1', 'TenantGroups/Merge-CIPPListVariableValue.ps1') |
        ForEach-Object { Join-Path $core $_ }
    $missing = @($sources | Where-Object { -not (Test-Path -LiteralPath $_) })
    if ($missing.Count -gt 0) {
        $errors.Add("Not found in the CIPP clone: $($missing -join ', '). If the clone is current, CIPP has moved its variable code and this check needs updating.")
    }
    else {
        # Sample values only. Nothing here is a real customer's.
        $sample = [ordered]@{
            signaturelogourl = 'https://www.example.com/logo.png'
            signaturecolour  = '#1F4E79'
            signaturephone   = '01234 567890'
            signaturewebsite = 'www.example.com'
            signaturefooter  = "Example Trading Ltd, 1 Example Street, Exampleton EX1 1EX. Registered in England and Wales, company number 00000000. Example's VAT number is GB 000 0000 00 & fees of `$5 apply."
            signaturemode    = 'Audit'
        }
        # Stand-ins for the parts of CIPP the replacement code calls.
        function Get-Tenants { [pscustomobject]@{ customerId = '00000000-0000-0000-0000-000000000001'; defaultDomainName = 'example.com'; initialDomainName = 'example.onmicrosoft.com'; displayName = "Example's Trading Ltd" } }
        function Get-CIPPTable { param($tablename) @{ TableName = $tablename } }
        function Get-CIPPAzDataTableEntity {
            param($TableName, $Filter)
            if ($TableName -eq 'CippReplacemap') {
                foreach ($key in $script:offlineVariables.Keys) {
                    [pscustomobject]@{ PartitionKey = '00000000-0000-0000-0000-000000000001'; RowKey = $key; Value = $script:offlineVariables[$key] }
                }
            }
        }
        function Get-CIPPTenantGroupVariables { @{} }
        function Write-LogMessage { }
        foreach ($source in $sources) { . $source }

        $resolve = {
            param($Rule, [System.Collections.IDictionary]$Variables)
            $script:offlineVariables = $Variables
            $script:CIPPVariableMemo = $null
            Resolve-CIPPTransportRuleTemplate -Template $Rule -TenantFilter 'example.com'
        }
        foreach ($fileName in $rules.Keys) {
            $rule = $rules[$fileName]
            try {
                $resolved = & $resolve $rule $sample
                $text = "$($resolved.ApplyHtmlDisclaimerText)"
                $left = @(Get-CippVariableNames -Text ($resolved | Select-Object * -ExcludeProperty comments | ConvertTo-Json -Depth 10))
                if ($left.Count -gt 0) { $errors.Add("$fileName`: CIPP left these variables unresolved with every value set: $($left -join ', ').") }
                if ($resolved.Mode -cne 'Audit') { $errors.Add("$fileName`: CIPP resolved Mode to '$($resolved.Mode)' instead of the sample value Audit.") }
                foreach ($token in $expected[$fileName].Tokens) {
                    if (-not $text.Contains("<div>%%$token%%</div>") -and -not ($token -eq 'DisplayName' -and $text.Contains('>%%DisplayName%%</div>'))) {
                        $errors.Add("$fileName`: CIPP's replacement damaged the Exchange token %%$token%%.")
                    }
                }
                foreach ($value in $sample.Keys | Where-Object { $_ -ne 'signaturemode' }) {
                    if (-not $text.Contains($sample[$value])) { $errors.Add("$fileName`: the value of $value did not reach the signature unchanged.") }
                }
                if ($text.Length -gt 5000) { $errors.Add("$fileName`: the resolved signature is over 5,000 characters with the sample values.") }
                if ($resolved.ExceptIfSubjectOrBodyMatchesPatterns -isnot [array] -or
                    @($resolved.ExceptIfSubjectOrBodyMatchesPatterns)[0] -cne @($rule.ExceptIfSubjectOrBodyMatchesPatterns)[0]) {
                    $errors.Add("$fileName`: CIPP changed the thread exception or turned it into a single value.")
                }
                foreach ($key in 'name', 'FromScope', 'ApplyHtmlDisclaimerLocation', 'ApplyHtmlDisclaimerFallbackAction', 'ExceptIfMessageTypeMatches') {
                    if ($resolved.$key -cne $rule.$key) { $errors.Add("$fileName`: CIPP changed $key to '$($resolved.$key)'.") }
                }

                # The safety catch: with signaturemode missing, Mode must reach Exchange as
                # text Exchange cannot accept, so the rule is never created.
                foreach ($absent in $sample.Keys) {
                    $partial = [ordered]@{}
                    foreach ($key in $sample.Keys) { if ($key -ne $absent) { $partial[$key] = $sample[$key] } }
                    $unprepared = & $resolve $rule $partial
                    if ($absent -eq 'signaturemode') {
                        if ("$($unprepared.Mode)" -in @('Audit', 'AuditAndNotify', 'Enforce')) {
                            $errors.Add("$fileName`: with signaturemode missing, Mode resolved to '$($unprepared.Mode)'. The safety catch no longer holds.")
                        }
                    }
                    elseif (-not "$($unprepared.ApplyHtmlDisclaimerText)".Contains("%$absent%")) {
                        # The deployment guide tells the technician to search the rule for
                        # "%signature" before going live. That only works if a missing value
                        # stays visible as its variable name.
                        $errors.Add("$fileName`: with $absent missing, its name no longer shows in the rule text, so the pre-live check in EMAIL-SIGNATURE.md would miss it.")
                    }
                }
            }
            catch {
                $errors.Add("$fileName`: CIPP's variable replacement could not be run offline: $($_.Exception.Message)")
            }
        }
    }
}

if ($errors.Count -gt 0) {
    foreach ($message in $errors) { [Console]::Error.WriteLine("ERROR: $message") }
    [Console]::Error.WriteLine("FAIL: $($errors.Count) error(s).")
    exit 1
}
$replacementMessage = if ($CippRepositoryPath) { " CIPP's own variable replacement fills every value, leaves Exchange's sender fields alone and keeps the safety catch." } else { '' }
Write-Output "PASS: $($rules.Count) transport rule templates with fixed IDs and names, allowed parameters only, no rule order or state set.$replacementMessage"

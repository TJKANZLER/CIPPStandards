#Requires -Version 7.0

<#
.SYNOPSIS
    Checks a tenant's signature values and draws the finished signature.
.DESCRIPTION
    Run this before the values go into CIPP. It checks each value against the rules in
    EMAIL-SIGNATURE.md, fills both signature templates with them and writes one HTML
    page per template and sender to look at in a browser or send to the customer:
    a sender with every field filled, and one with no job title or mobile number.

    It works on this computer only. Nothing is sent to CIPP or to a tenant, and the
    values are not written into the repository. Keep the output folder outside it.
.EXAMPLE
    ./tools/New-SignaturePreview.ps1 -LogoUrl 'https://www.example.com/logo.png' -Colour '#1F4E79' `
        -Phone '01234 567890' -Website 'www.example.com' `
        -Footer 'Example Trading Ltd. Registered in England and Wales, company number 00000000.' `
        -OutputDirectory ~/signature-preview
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$LogoUrl,
    [Parameter(Mandatory)][string]$Colour,
    [Parameter(Mandatory)][string]$Phone,
    [Parameter(Mandatory)][string]$Website,
    [Parameter(Mandatory)][string]$Footer,
    [Parameter(Mandatory)][string]$OutputDirectory,
    [string]$SenderName = 'Alex Sample',
    [string]$SenderTitle = 'Operations Manager',
    [string]$SenderMobile = '07000 000000',
    [string]$RepositoryRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'
$errors = [System.Collections.Generic.List[string]]::new()
$templateRoot = Join-Path (Resolve-Path -LiteralPath $RepositoryRoot).Path 'TransportTemplate'

$values = [ordered]@{
    signaturelogourl = $LogoUrl
    signaturecolour  = $Colour
    signaturephone   = $Phone
    signaturewebsite = $Website
    signaturefooter  = $Footer
}

# The logo address, colour and website are written inside HTML attributes, so a quote
# or angle bracket in one would break the signature for every recipient. A percent
# sign is refused everywhere: CIPP reads %name% as a variable.
if ($LogoUrl -cnotmatch "^https://[A-Za-z0-9.-]+\.[A-Za-z]{2,}/[A-Za-z0-9._~/-]+\.(png|jpg|jpeg|gif)$") {
    $errors.Add("LogoUrl must be an https:// address ending in .png, .jpg, .jpeg or .gif, made of letters, digits and . _ ~ / - only. Rename the file if it has spaces or other characters.")
}
if ($Colour -cnotmatch '^#[0-9A-Fa-f]{6}$') { $errors.Add("Colour must be a six-digit hex colour such as #1F4E79.") }
if ($Phone -cnotmatch '^\+?[0-9][0-9 ()]{4,24}$') { $errors.Add('Phone must be a phone number: digits, spaces and brackets, with an optional leading +.') }
if ($Website -cnotmatch '^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$') { $errors.Add('Website must be the site name alone, such as www.example.com: no https://, no path.') }
if ($Footer -match '[<>%\r\n\t]') { $errors.Add('Footer must be one line of plain text without < > or % characters.') }
if ($Footer.Trim().Length -lt 10 -or $Footer.Length -gt 1500) { $errors.Add("Footer must be between 10 and 1,500 characters. It is $($Footer.Length).") }
foreach ($name in 'SenderName', 'SenderTitle', 'SenderMobile') {
    if ((Get-Variable -Name $name -ValueOnly) -match '[<>%]') { $errors.Add("$name must not contain < > or % characters.") }
}
foreach ($key in $values.Keys) {
    if ($values[$key] -cne $values[$key].Trim()) { $errors.Add("The value for $key has a space at the start or end.") }
}

$templates = @(Get-ChildItem -LiteralPath $templateRoot -Filter '*.json' -File | Sort-Object Name)
if ($templates.Count -eq 0) { $errors.Add("No templates found in $templateRoot.") }

$pages = [System.Collections.Generic.List[object]]::new()
if ($errors.Count -eq 0) {
    $senders = [ordered]@{
        'all-fields'   = @{ DisplayName = $SenderName; Title = $SenderTitle; MobilePhone = $SenderMobile }
        'empty-fields' = @{ DisplayName = $SenderName; Title = ''; MobilePhone = '' }
    }
    foreach ($template in $templates) {
        $rule = (Get-Content -LiteralPath $template.FullName -Raw | ConvertFrom-Json -Depth 30).JSON
        $html = "$($rule.ApplyHtmlDisclaimerText)"
        foreach ($key in $values.Keys) { $html = $html.Replace("%$key%", $values[$key]) }

        $withoutExchange = [regex]::Replace($html, '%%[A-Za-z]+%%', '')
        if ($withoutExchange.Contains('%')) { $errors.Add("$($template.Name): a variable is left unfilled. The template uses one this tool does not know.") }
        # Exchange counts what it stores: the tokens, not the names that replace them.
        if ($html.Length -gt 5000) { $errors.Add("$($template.Name): the finished signature is $($html.Length) characters. Exchange allows 5,000; shorten the footer.") }

        foreach ($senderKey in $senders.Keys) {
            $page = $html
            foreach ($token in $senders[$senderKey].Keys) {
                $page = $page.Replace("%%$token%%", [System.Net.WebUtility]::HtmlEncode($senders[$senderKey][$token]))
            }
            $pages.Add([pscustomobject]@{
                    File   = ('{0}-{1}.html' -f $template.BaseName, $senderKey)
                    Rule   = $rule.name
                    Length = $html.Length
                    Html   = "<!DOCTYPE html><html><head><meta charset='utf-8'><title>$([System.Net.WebUtility]::HtmlEncode($rule.name))</title></head><body style='font-family:Arial,Helvetica,sans-serif;font-size:11pt;margin:24px'><p>Hello,</p><p>This is a sample message.</p><p>Thanks,<br>$([System.Net.WebUtility]::HtmlEncode($SenderName.Split(' ')[0]))</p>$page</body></html>"
                })
        }
    }
}

if ($errors.Count -gt 0) {
    foreach ($message in $errors) { [Console]::Error.WriteLine("ERROR: $message") }
    [Console]::Error.WriteLine("FAIL: $($errors.Count) error(s). Nothing was written.")
    exit 1
}

# Worked out before the folder is made, so a refused folder is never created.
$target = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDirectory)
$repository = (Resolve-Path -LiteralPath $RepositoryRoot).Path
if ($target -eq $repository -or $target.StartsWith($repository + [IO.Path]::DirectorySeparatorChar)) {
    [Console]::Error.WriteLine('ERROR: OutputDirectory is inside the repository. Customer values must not be saved there. Choose a folder outside it.')
    exit 1
}
New-Item -ItemType Directory -Path $target -Force | Out-Null
foreach ($page in $pages) {
    $page.Html | Set-Content -LiteralPath (Join-Path $target $page.File) -Encoding utf8
    Write-Output ("{0}  ({1}, {2} of 5,000 characters)" -f (Join-Path $target $page.File), $page.Rule, $page.Length)
}
Write-Output "PASS: the values fit the rules. Open the pages above, then enter the same values as the tenant's CIPP variables."

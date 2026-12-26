#Requires -Version 7.0

<#
.SYNOPSIS
    Checks the JIT admin templates in JITAdminTemplate/ and the JIT role template in
    JITRoleTemplate/.
.DESCRIPTION
    Without parameters it checks the files alone, and that the generator still produces
    exactly these files. With -CippRepositoryPath it also checks them against CIPP's own
    role list and form options, and runs CIPP's own code on them offline: the function
    that lists JIT admin templates for a tenant, and the function that works out which
    roles a technician may grant. The table reads are replaced by stand-ins and no CIPP
    instance is contacted. With -ConditionalAccessRepositoryPath it checks the list of
    administrator roles below against the Conditional Access baseline's own policies.
#>
[CmdletBinding()]
param(
    [string]$RepositoryRoot = (Split-Path -Parent $PSScriptRoot),
    [string]$CippRepositoryPath,
    [string]$ConditionalAccessRepositoryPath
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $RepositoryRoot).Path
$adminRoot = Join-Path $root 'JITAdminTemplate'
$roleRoot = Join-Path $root 'JITRoleTemplate'
$errors = [System.Collections.Generic.List[string]]::new()

# Entra ID built-in roles and their fixed template IDs, from Microsoft's "Microsoft Entra
# built-in roles" reference (page dated 3 November 2026). Kept apart from the generator's
# own copy on purpose, so a slip in one shows up against the other.
$roleIds = [ordered]@{
    'Global Reader'                = 'f2ef992c-3afb-46b9-b7cf-a126ee74c451'
    'User Administrator'           = 'fe930be7-5e62-47db-91af-98c3a49a38b1'
    'Authentication Administrator' = 'c4e39bd9-1100-46d3-8c65-fb160da0071f'
    'Exchange Administrator'       = '29232cdf-9323-42fd-ade2-1d097af3e4de'
    'Teams Administrator'          = '69091246-20e8-4a56-aa4d-066075b2a7a8'
    'SharePoint Administrator'     = 'f28a1f50-f6e7-4571-818b-6a12f2af6b6c'
    'Intune Administrator'         = '3a2c62db-5318-420d-8d74-23affee5d9d5'
    'Security Administrator'       = '194ae4cb-b126-40b2-bd5b-6091b380977d'
    'Compliance Administrator'     = '17315797-102d-40b4-93e0-432062caca18'
    'Global Administrator'         = '62e90394-69f5-4237-9190-012177145e10'
}
$globalAdministrator = $roleIds['Global Administrator']

# Roles that can take a tenant over: they assign roles, reset any administrator's
# sign-in, add credentials to applications, or change how the tenant signs in. None may
# ever be on the list of roles a technician can grant without an administrator.
$neverForTechnicians = [ordered]@{
    'Global Administrator'                     = '62e90394-69f5-4237-9190-012177145e10'
    'Privileged Role Administrator'            = 'e8611ab8-c189-46e8-94e1-60213ab1f814'
    'Privileged Authentication Administrator'  = '7be44c8a-adaf-4e2a-84d6-ab2649e08a13'
    'Application Administrator'                = '9b895d92-2cd3-44c7-9d02-a6ac2d5ea5c3'
    'Cloud Application Administrator'          = '158c047a-c907-4556-b7ef-446551a6b5f7'
    'Hybrid Identity Administrator'            = '8ac3fc64-6eca-42ea-9e69-59f4c7b60eb2'
    'Domain Name Administrator'                = '8329153b-31d0-4727-b945-745eb3bc5f31'
    'External Identity Provider Administrator' = 'be2f45a1-457d-42af-a067-6ec1fa63bc45'
    'Partner Tier1 Support'                    = '4ba39ca4-527c-499a-b93d-d9b492c50246'
    'Partner Tier2 Support'                    = 'e00e864a-17c5-4a4b-9c06-f5b95a8d5bd8'
    'Directory Synchronization Accounts'       = 'd29b2b05-8046-44ba-8758-1e26182fcf32'
    'Directory Writers'                        = '9360feb5-f418-4baa-8175-e2a00bac4301'
}

# The 14 administrator roles the Conditional Access baseline's admin policies (CA100 to
# CA103) apply to. A JIT account holding one of them meets those policies where they
# are switched on, and JIT-ADMIN.md says so template by template.
$adminPolicyRoles = @(
    '158c047a-c907-4556-b7ef-446551a6b5f7' # Cloud Application Administrator
    '194ae4cb-b126-40b2-bd5b-6091b380977d' # Security Administrator
    '29232cdf-9323-42fd-ade2-1d097af3e4de' # Exchange Administrator
    '62e90394-69f5-4237-9190-012177145e10' # Global Administrator
    '729827e3-9c14-49f7-bb1b-9608f156bbb8' # Helpdesk Administrator
    '7be44c8a-adaf-4e2a-84d6-ab2649e08a13' # Privileged Authentication Administrator
    '966707d0-3269-4727-9be2-8c3a10f19b9d' # Password Administrator
    '9b895d92-2cd3-44c7-9d02-a6ac2d5ea5c3' # Application Administrator
    'b0f54661-2d74-4c50-afa3-1ec803f12efe' # Billing Administrator
    'b1be1c3e-b65d-4f19-8427-f6fa0d97feb9' # Conditional Access Administrator
    'c4e39bd9-1100-46d3-8c65-fb160da0071f' # Authentication Administrator
    'e8611ab8-c189-46e8-94e1-60213ab1f814' # Privileged Role Administrator
    'f28a1f50-f6e7-4571-818b-6a12f2af6b6c' # SharePoint Administrator
    'fe930be7-5e62-47db-91af-98c3a49a38b1' # User Administrator
)
$adminPolicyFiles = @('MSP-CA100-Admins-Require-PhishingResistantMFA.json', 'MSP-CA101-Admins-Session-Hardening.json',
    'MSP-CA102-Admins-Require-CompliantDevice.json', 'MSP-CA103-Admins-Block-Outside-TrustedLocations.json')

# File name -> the RowKey CIPP stores it under, the name, the roles and the length.
# A RowKey must never change once published: CIPP would keep the old template and add a
# second one beside it.
$expectedAdmin = [ordered]@{
    'Shoothill-Read-Only.json'            = @{ RowKey = '143048b6-d656-5ec0-9ddc-ee8a832d4631'; Name = 'Shoothill - Read only'; Roles = @('Global Reader'); Length = 'PT8H' }
    'Shoothill-Users-And-Sign-In.json'    = @{ RowKey = 'fa67d597-73f0-5531-a682-79820e1e37cf'; Name = 'Shoothill - Users and sign-in'; Roles = @('User Administrator', 'Authentication Administrator'); Length = 'PT4H' }
    'Shoothill-Exchange.json'             = @{ RowKey = 'f328a39e-e5c1-5990-9584-d0b6ce94ddf6'; Name = 'Shoothill - Exchange'; Roles = @('Exchange Administrator'); Length = 'PT4H' }
    'Shoothill-Teams-And-SharePoint.json' = @{ RowKey = 'dbc01e71-3785-53f9-af5f-f064b250bf17'; Name = 'Shoothill - Teams and SharePoint'; Roles = @('Teams Administrator', 'SharePoint Administrator'); Length = 'PT4H' }
    'Shoothill-Devices.json'              = @{ RowKey = 'eaffb9ea-a8cb-5033-afd5-81898bb39bcb'; Name = 'Shoothill - Devices'; Roles = @('Intune Administrator'); Length = 'PT4H' }
    'Shoothill-Security.json'             = @{ RowKey = '725a1d6a-88a8-56e4-a7ad-d461be8d7688'; Name = 'Shoothill - Security'; Roles = @('Security Administrator'); Length = 'PT4H' }
    'Shoothill-Compliance.json'           = @{ RowKey = '1c896bd8-b969-510c-a426-6070417f6968'; Name = 'Shoothill - Compliance'; Roles = @('Compliance Administrator'); Length = 'PT4H' }
    'Shoothill-Global-Admin.json'         = @{ RowKey = '56de5e29-7017-532e-9b3d-2d02b253c689'; Name = 'Shoothill - Global admin'; Roles = @('Global Administrator'); Length = 'PT1H' }
}
$roleTemplateFile = 'Shoothill-Technician-JIT-Roles.json'
$roleTemplateRowKey = '88987ed2-d086-55bd-bc28-21037d6b08f6'
$roleTemplateName = 'Shoothill - Technician JIT roles'

$durationLabels = @{ PT1H = '1 Hour'; PT4H = '4 Hours'; PT8H = '8 Hours' }
$longestAllowed = [timespan]::FromHours(8)

# Every key a JIT admin template carries, and the values that are the same in all of them.
$adminKeys = @('tenantFilter', 'templateName', 'defaultForTenant', 'defaultUseRoles', 'defaultRoles', 'defaultUseGroups',
    'defaultGroups', 'defaultDuration', 'defaultExpireAction', 'defaultNotificationActions', 'generateTAPByDefault',
    'reasonTemplate', 'defaultVacationMode', 'defaultVacationCAPolicy', 'defaultVacationExcludeAuditAlerts',
    'defaultUserAction', 'defaultFirstName', 'defaultLastName', 'defaultUserName', 'createdBy', 'createdDate')
$fixedValues = [ordered]@{
    # For every tenant. CIPP lists a template for a tenant only when this is the tenant's
    # own name or exactly 'AllTenants'.
    tenantFilter                      = 'AllTenants'
    defaultForTenant                  = $false
    defaultUseRoles                   = $true
    defaultUseGroups                  = $false
    generateTAPByDefault              = $true
    reasonTemplate                    = ''
    defaultVacationMode               = $false
    defaultVacationExcludeAuditAlerts = $false
    defaultUserAction                 = 'create'
    defaultFirstName                  = 'Shoothill'
    defaultLastName                   = 'JIT admin (%cipptechnician%)'
    defaultUserName                   = 'jit-%cipptechnician%'
    createdBy                         = 'CIPP-Standards repository'
}
$emptyLists = @('defaultGroups', 'defaultNotificationActions', 'defaultVacationCAPolicy')
# The one variable allowed. CIPP 11.6.0 and later fill in this and %cipptechnicianupn% on
# the JIT Admin form. The second holds an @ and a domain, which a username cannot.
$allowedVariables = @('cipptechnician')

function Read-TemplateRow {
    param([string]$Path, [string]$PartitionKey, [string]$RowKey)

    $name = Split-Path -Leaf $Path
    try {
        $row = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json -Depth 30
    }
    catch {
        $errors.Add("$name`: is not valid JSON: $($_.Exception.Message)")
        return $null
    }
    $columns = @($row.PSObject.Properties.Name)
    $extra = @($columns | Where-Object { $_ -notin @('PartitionKey', 'RowKey', 'GUID', 'JSON') })
    if ($extra.Count -gt 0) {
        # Package, SHA, Source and the like belong to CIPP. A file that carries them overrides CIPP.
        $errors.Add("$name`: carries column(s) CIPP sets itself: $($extra -join ', ').")
    }
    if ($row.PartitionKey -cne $PartitionKey) { $errors.Add("$name`: PartitionKey must be $PartitionKey.") }
    if ($row.RowKey -cne $RowKey -or $row.GUID -cne $RowKey) { $errors.Add("$name`: RowKey and GUID must both be $RowKey.") }
    if ($row.JSON -isnot [pscustomobject]) {
        $errors.Add("$name`: JSON must hold an object.")
        return $null
    }
    return $row.JSON
}

function Test-RoleList {
    param([string]$Name, $Roles, [string[]]$ExpectedNames)

    $actual = @($Roles)
    $labels = @($actual | ForEach-Object { "$($_.label)" })
    if (($labels -join '|') -cne ($ExpectedNames -join '|')) {
        $errors.Add("$Name`: roles must be exactly '$($ExpectedNames -join "', '")', in that order; found '$($labels -join "', '")'.")
        return
    }
    foreach ($entry in $actual) {
        $keys = @($entry.PSObject.Properties.Name | Sort-Object) -join ','
        if ($keys -cne 'label,value') { $errors.Add("$Name`: role '$($entry.label)' must hold a label and a value only.") }
        if ("$($entry.value)" -cne $roleIds["$($entry.label)"]) {
            $errors.Add("$Name`: role '$($entry.label)' must carry Microsoft's ID $($roleIds["$($entry.label)"]), not '$($entry.value)'.")
        }
    }
}

# ---- The files themselves ------------------------------------------------------------------
foreach ($folder in @(@{ Path = $adminRoot; Expected = @($expectedAdmin.Keys) }, @{ Path = $roleRoot; Expected = @($roleTemplateFile) })) {
    if (-not (Test-Path -LiteralPath $folder.Path)) {
        $errors.Add("Missing folder: $($folder.Path)")
        continue
    }
    $present = @(Get-ChildItem -LiteralPath $folder.Path -File | ForEach-Object Name)
    foreach ($missing in @($folder.Expected | Where-Object { $_ -notin $present })) { $errors.Add("Missing file: $(Split-Path -Leaf $folder.Path)/$missing") }
    foreach ($stray in @($present | Where-Object { $_ -notin $folder.Expected })) {
        $errors.Add("Unexpected file: $(Split-Path -Leaf $folder.Path)/$stray. CIPP imports every JSON file in the repository; list it here or remove it.")
    }
}

$adminTemplates = [ordered]@{}
foreach ($fileName in $expectedAdmin.Keys) {
    $path = Join-Path $adminRoot $fileName
    if (-not (Test-Path -LiteralPath $path)) { continue }
    $want = $expectedAdmin[$fileName]
    $template = Read-TemplateRow -Path $path -PartitionKey 'JITAdminTemplate' -RowKey $want.RowKey
    if ($null -eq $template) { continue }
    $adminTemplates[$fileName] = $template

    $keys = @($template.PSObject.Properties.Name)
    $missingKeys = @($adminKeys | Where-Object { $_ -notin $keys })
    $extraKeys = @($keys | Where-Object { $_ -notin $adminKeys })
    if ($missingKeys.Count -gt 0) { $errors.Add("$fileName`: missing $($missingKeys -join ', ').") }
    if ($extraKeys.Count -gt 0) {
        # A named user, group, domain or Conditional Access policy belongs to one tenant
        # and has no place in a template for all of them.
        $errors.Add("$fileName`: carries setting(s) a template for all tenants must not hold: $($extraKeys -join ', ').")
    }
    if ($template.templateName -cne $want.Name) { $errors.Add("$fileName`: templateName must be '$($want.Name)'.") }
    foreach ($key in $fixedValues.Keys) {
        $value = $template.$key
        $wanted = $fixedValues[$key]
        if ($null -eq $value -or $value.GetType() -ne $wanted.GetType() -or $value -cne $wanted) {
            $errors.Add("$fileName`: $key must be $($wanted | ConvertTo-Json -Compress), found $($value | ConvertTo-Json -Compress).")
        }
    }
    foreach ($key in $emptyLists) {
        if ($template.$key -isnot [array] -or @($template.$key).Count -ne 0) { $errors.Add("$fileName`: $key must be an empty list.") }
    }
    if ("$($template.createdDate)" -notmatch '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$' -and $template.createdDate -isnot [datetime]) {
        $errors.Add("$fileName`: createdDate must be a UTC time such as 2026-12-25T00:00:00Z.")
    }

    Test-RoleList -Name $fileName -Roles $template.defaultRoles -ExpectedNames $want.Roles

    $length = "$($template.defaultDuration.value)"
    if ($length -cne $want.Length -or "$($template.defaultDuration.label)" -cne $durationLabels[$want.Length]) {
        $errors.Add("$fileName`: defaultDuration must be '$($durationLabels[$want.Length])' ($($want.Length)).")
    }
    else {
        # CIPP reads the value with the same .NET call when it enforces its maximum.
        $span = [System.Xml.XmlConvert]::ToTimeSpan($length)
        if ($span -gt $longestAllowed) { $errors.Add("$fileName`: lasts longer than 8 hours.") }
        $isGlobal = @($template.defaultRoles | Where-Object { $_.value -eq $globalAdministrator }).Count -gt 0
        if ($isGlobal -and $span -gt [timespan]::FromHours(1)) { $errors.Add("$fileName`: a template with Global Administrator must not last longer than 1 hour.") }
        if ($isGlobal -and @($template.defaultRoles).Count -ne 1) { $errors.Add("$fileName`: Global Administrator must be on its own.") }
        if ($isGlobal -and $fileName -cne 'Shoothill-Global-Admin.json') { $errors.Add("$fileName`: only Shoothill-Global-Admin.json may hold Global Administrator.") }
    }

    $action = $template.defaultExpireAction
    if ("$($action.value)" -cne 'DeleteUser' -or "$($action.label)" -cne 'Delete User') {
        $errors.Add("$fileName`: defaultExpireAction must be 'Delete User' (DeleteUser), so no account is left in the tenant.")
    }

    $text = $template | ConvertTo-Json -Depth 20 -Compress
    $variables = @([regex]::Matches($text, '%([A-Za-z0-9_]+)%') | ForEach-Object { $_.Groups[1].Value.ToLowerInvariant() } | Sort-Object -Unique)
    foreach ($variable in @($variables | Where-Object { $_ -notin $allowedVariables })) {
        $errors.Add("$fileName`: uses %$variable%. Only %cipptechnician% is allowed: CIPP fills in nothing else from 11.6.0 on that can go in a username, and an unfilled variable is left in the account's name as typed.")
    }
    # With the technician's account name in place the username must be a valid sign-in name.
    $sample = "$($template.defaultUserName)" -replace '%cipptechnician%', 'first.last'
    if ($sample -notmatch '^[a-z0-9][a-z0-9.-]{2,48}$' -or $sample -notmatch 'first\.last') {
        $errors.Add("$fileName`: defaultUserName must be lower-case letters, digits, dots and hyphens around %cipptechnician%.")
    }
}

$names = @($adminTemplates.Values | ForEach-Object { "$($_.templateName)".ToLowerInvariant() })
foreach ($duplicate in @($names | Group-Object | Where-Object Count -GT 1)) { $errors.Add("Two JIT admin templates share the name '$($duplicate.Name)'.") }

$roleTemplate = $null
$rolePath = Join-Path $roleRoot $roleTemplateFile
if (Test-Path -LiteralPath $rolePath) {
    $roleTemplate = Read-TemplateRow -Path $rolePath -PartitionKey 'JITRoleTemplate' -RowKey $roleTemplateRowKey
}
if ($null -ne $roleTemplate) {
    $keys = @($roleTemplate.PSObject.Properties.Name | Sort-Object) -join ','
    if ($keys -cne 'createdBy,createdDate,roles,templateName') { $errors.Add("$roleTemplateFile`: must hold templateName, roles, createdBy and createdDate only.") }
    if ($roleTemplate.templateName -cne $roleTemplateName) { $errors.Add("$roleTemplateFile`: templateName must be '$roleTemplateName'.") }

    # Exactly the roles the templates use, less Global Administrator: no more, so the
    # list stays as narrow as the templates; no fewer, so every other template works for
    # a technician held to this list.
    $usedByTemplates = @($expectedAdmin.Values | ForEach-Object { $_.Roles } | Where-Object { $_ -ne 'Global Administrator' } | Select-Object -Unique)
    Test-RoleList -Name $roleTemplateFile -Roles $roleTemplate.roles -ExpectedNames $usedByTemplates
    foreach ($entry in @($roleTemplate.roles)) {
        $banned = @($neverForTechnicians.GetEnumerator() | Where-Object { $_.Value -eq "$($entry.value)" -or $_.Key -eq "$($entry.label)" })
        if ($banned.Count -gt 0) { $errors.Add("$roleTemplateFile`: '$($banned[0].Key)' can take a tenant over and must never be on the technicians' list.") }
    }
}

# ---- The guide says what the files say ----------------------------------------------------------
$guidePath = Join-Path $root 'JIT-ADMIN.md'
if (-not (Test-Path -LiteralPath $guidePath)) {
    $errors.Add('JIT-ADMIN.md is missing.')
}
else {
    $guide = (Get-Content -LiteralPath $guidePath -Raw) -replace '\s+', ' '
    $lengthWords = @{ PT1H = '1 hour'; PT4H = '4 hours'; PT8H = '8 hours' }
    foreach ($fileName in $expectedAdmin.Keys) {
        $want = $expectedAdmin[$fileName]
        $meetsAdminPolicies = @($want.Roles | Where-Object { $adminPolicyRoles -contains $roleIds[$_] }).Count -gt 0
        $tableRow = '| `{0}` | {1} | {2} | {3} |' -f $want.Name, ($want.Roles -join ', '), $lengthWords[$want.Length], $(if ($meetsAdminPolicies) { 'Yes' } else { 'No' })
        if (-not $guide.Contains($tableRow)) { $errors.Add("JIT-ADMIN.md must hold this table row: $tableRow") }
    }
    # The two sentences that name which roles the admin policies do and do not apply to.
    $inside = @($roleIds.Keys | Where-Object { $adminPolicyRoles -contains $roleIds[$_] -and $_ -ne 'Global Administrator' }) + 'Global Administrator'
    $outside = @($roleIds.Keys | Where-Object { $adminPolicyRoles -notcontains $roleIds[$_] })
    $insideText = 'The 14 roles include {0} and {1}.' -f ($inside[0..($inside.Count - 2)] -join ', '), $inside[-1]
    $outsideText = '{0} and {1} are not among the 14' -f ($outside[0..($outside.Count - 2)] -join ', '), $outside[-1]
    foreach ($sentence in @($insideText, $outsideText)) {
        if (-not $guide.Contains($sentence)) { $errors.Add("JIT-ADMIN.md must say: $sentence") }
    }
    # How far the compliant-device policies for every account reach. The check against the
    # Conditional Access repository holds the policies to the same statements.
    foreach ($sentence in @(
            '| CA302, CA303, compliant device on Windows and macOS | Every account | Desktop and mobile apps are blocked'
            'A browser is not covered by these two.'
            '| CA306, compliant device on Linux | Every account | Blocked on a Linux laptop'
            'in a browser too.'
        )) {
        if (-not $guide.Contains($sentence)) { $errors.Add("JIT-ADMIN.md must say: $sentence") }
    }
}

# ---- The generator still produces exactly these files ----------------------------------------
$scratch = Join-Path ([System.IO.Path]::GetTempPath()) ("jit-templates-" + [guid]::NewGuid().ToString('N'))
try {
    New-Item -ItemType Directory -Path $scratch | Out-Null
    & (Join-Path $PSScriptRoot 'New-ShoothillJitTemplates.ps1') -RepositoryRoot $scratch | Out-Null
    foreach ($pair in @(@{ Folder = 'JITAdminTemplate'; Files = @($expectedAdmin.Keys) }, @{ Folder = 'JITRoleTemplate'; Files = @($roleTemplateFile) })) {
        foreach ($fileName in $pair.Files) {
            $committed = Join-Path $root $pair.Folder $fileName
            $generated = Join-Path $scratch $pair.Folder $fileName
            if (-not (Test-Path -LiteralPath $generated)) { $errors.Add("The generator no longer writes $($pair.Folder)/$fileName."); continue }
            if (-not (Test-Path -LiteralPath $committed)) { continue }
            if ((Get-Content -LiteralPath $committed -Raw) -cne (Get-Content -LiteralPath $generated -Raw)) {
                $errors.Add("$($pair.Folder)/$fileName differs from what tools/New-ShoothillJitTemplates.ps1 writes. Change the generator and run it; do not edit the file.")
            }
        }
        $extraGenerated = @(Get-ChildItem -LiteralPath (Join-Path $scratch $pair.Folder) -File | ForEach-Object Name | Where-Object { $_ -notin $pair.Files })
        foreach ($fileName in $extraGenerated) { $errors.Add("The generator writes $($pair.Folder)/$fileName, which this check does not know.") }
    }
}
catch {
    $errors.Add("The generator could not be run: $($_.Exception.Message)")
}
finally {
    if (Test-Path -LiteralPath $scratch) { Remove-Item -LiteralPath $scratch -Recurse -Force }
}

# ---- Against CIPP's own source, offline --------------------------------------------------------
$cippChecked = $false
if ($CippRepositoryPath -and $errors.Count -eq 0) {
    $cipp = (Resolve-Path -LiteralPath $CippRepositoryPath).Path
    $need = [ordered]@{
        Roles     = Join-Path $cipp 'frontend/src/data/JitAdminRoles.json'
        Form      = Join-Path $cipp 'frontend/src/pages/identity/administration/jit-admin/templates/add.jsx'
        Variables = Join-Path $cipp 'frontend/src/utils/jit-template-variables.js'
        List      = Join-Path $cipp 'backend/Modules/CIPPHTTP/Public/Entrypoints/HTTP Functions/Identity/Administration/Users/Invoke-ListJITAdminTemplates.ps1'
        Allowed   = Join-Path $cipp 'backend/Modules/CIPPCore/Public/Get-CIPPJITAdminAllowedRoles.ps1'
        Filter    = Join-Path $cipp 'backend/Modules/CIPPCore/Public/ConvertTo-CIPPODataFilterValue.ps1'
    }
    $absent = @($need.GetEnumerator() | Where-Object { -not (Test-Path -LiteralPath $_.Value) })
    if ($absent.Count -gt 0) {
        $errors.Add("CIPP source not found at: $(@($absent.Value) -join '; ')")
    }
    else {
        try {
            # 1. Every role is in CIPP's own list under the same name, so its forms show it as selected.
            $cippRoles = @{}
            foreach ($entry in (Get-Content -LiteralPath $need.Roles -Raw | ConvertFrom-Json)) { $cippRoles[$entry.ObjectId] = $entry.Name }
            foreach ($roleName in $roleIds.Keys) {
                if ($cippRoles[$roleIds[$roleName]] -cne $roleName) {
                    $errors.Add("CIPP's role list has '$($cippRoles[$roleIds[$roleName]])' for $($roleIds[$roleName]), not '$roleName'.")
                }
            }
            # CIPP does not offer every role. One it does offer must go by the same name here.
            foreach ($roleName in $neverForTechnicians.Keys) {
                $cippName = $cippRoles[$neverForTechnicians[$roleName]]
                if ($cippName -and $cippName -cne $roleName) {
                    $errors.Add("CIPP's role list has '$cippName' for $($neverForTechnicians[$roleName]), not '$roleName'.")
                }
            }

            # 2. Every length and the expiry action are options CIPP's template form offers.
            $formSource = Get-Content -LiteralPath $need.Form -Raw
            $offered = @{}
            foreach ($match in [regex]::Matches($formSource, '\{\s*label:\s*"([^"]+)",\s*value:\s*"([^"]+)"')) { $offered[$match.Groups[2].Value] = $match.Groups[1].Value }
            foreach ($length in $durationLabels.Keys) {
                if ($offered[$length] -cne $durationLabels[$length]) { $errors.Add("CIPP's template form does not offer '$($durationLabels[$length])' as $length.") }
            }
            if ($offered['DeleteUser'] -cne 'Delete User') { $errors.Add("CIPP's template form does not offer 'Delete User' as DeleteUser.") }
            foreach ($field in @('defaultFirstName', 'defaultLastName', 'defaultUserName', 'defaultUserAction', 'generateTAPByDefault', 'reasonTemplate', 'defaultForTenant')) {
                if ($formSource -notmatch "name=`"$field`"") { $errors.Add("CIPP's template form has no field called $field.") }
            }

            # 3. CIPP fills in the variable the account name relies on.
            if ((Get-Content -LiteralPath $need.Variables -Raw) -notmatch "cipptechnician:\s") { $errors.Add('CIPP no longer fills in %cipptechnician% on the JIT Admin form.') }

            # 4. CIPP's own code. Types CIPP's module loads for itself are supplied here.
            if (-not ('HttpResponseContext' -as [type])) {
                Add-Type -TypeDefinition 'public class HttpResponseContext { public object StatusCode { get; set; } public object Body { get; set; } }'
            }
            $accelerators = [psobject].Assembly.GetType('System.Management.Automation.TypeAccelerators')
            if (-not $accelerators::Get.ContainsKey('HttpStatusCode')) { $accelerators::Add('HttpStatusCode', [System.Net.HttpStatusCode]) }

            # The templates table as the weekly import leaves it: each file's row with its
            # JSON re-compressed into a string.
            $script:tableRows = @(
                foreach ($fileName in $expectedAdmin.Keys) {
                    $row = Get-Content -LiteralPath (Join-Path $adminRoot $fileName) -Raw | ConvertFrom-Json -Depth 30
                    [pscustomobject]@{ PartitionKey = $row.PartitionKey; RowKey = $row.RowKey; GUID = $row.GUID; JSON = ($row.JSON | ConvertTo-Json -Depth 100 -Compress) }
                }
                $row = Get-Content -LiteralPath $rolePath -Raw | ConvertFrom-Json -Depth 30
                [pscustomobject]@{ PartitionKey = $row.PartitionKey; RowKey = $row.RowKey; GUID = $row.GUID; JSON = ($row.JSON | ConvertTo-Json -Depth 100 -Compress) }
                # A CIPP custom role for technicians with the role template chosen on it.
                [pscustomobject]@{ PartitionKey = 'CustomRoles'; RowKey = 'technician'; AllowedRolesTemplate = (@{ label = $roleTemplateName; value = $roleTemplateRowKey } | ConvertTo-Json -Compress) }
            )
            function Get-CippTable { param($tablename) @{ TableName = $tablename } }
            function Get-CIPPAzDataTableEntity {
                param($TableName, $Filter)
                $partition = if ($Filter -match "PartitionKey eq '([^']+)'") { $Matches[1] }
                $rowKey = if ($Filter -match "RowKey eq '([^']+)'") { $Matches[1] }
                @($script:tableRows | Where-Object { $_.PartitionKey -eq $partition -and (-not $rowKey -or $_.RowKey -eq $rowKey) })
            }
            function Write-LogMessage { }
            function Select-CippAllowedTenantData { param([Parameter(ValueFromPipeline)]$InputObject, $TenantProperty) process { $InputObject } }
            . $need.Filter
            . $need.List
            . $need.Allowed

            foreach ($tenant in @('customer.example', 'AllTenants')) {
                $response = Invoke-ListJITAdminTemplates -Request ([pscustomobject]@{ Params = @{ CIPPEndpoint = 'ListJITAdminTemplates' }; Headers = @{}; Query = [pscustomobject]@{ TenantFilter = $tenant }; Body = [pscustomobject]@{} })
                $listed = @($response.Body | ConvertFrom-Json -Depth 30)
                if ($listed.Count -ne $expectedAdmin.Count) {
                    $errors.Add("CIPP lists $($listed.Count) of the $($expectedAdmin.Count) JIT admin templates when the tenant is '$tenant'.")
                    continue
                }
                foreach ($fileName in $expectedAdmin.Keys) {
                    $want = $expectedAdmin[$fileName]
                    $entry = @($listed | Where-Object { $_.GUID -eq $want.RowKey })
                    if ($entry.Count -ne 1 -or $entry[0].templateName -cne $want.Name -or $entry[0].defaultDuration.value -cne $want.Length -or
                        (@($entry[0].defaultRoles.label) -join '|') -cne ($want.Roles -join '|') -or $entry[0].defaultUserName -cne 'jit-%cipptechnician%') {
                        $errors.Add("$fileName`: does not come back intact from CIPP's template list for '$tenant'.")
                    }
                }
            }

            # A technician held to the role template may grant every role the templates use
            # except Global Administrator. An administrator is not held to it.
            function New-Caller { param([string[]]$Roles) @{ 'x-ms-client-principal' = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes((@{ userDetails = 'tech@msp.example'; userRoles = $Roles } | ConvertTo-Json -Compress))) } }
            $technician = Get-CIPPJITAdminAllowedRoles -Headers (New-Caller -Roles @('authenticated', 'anonymous', 'editor', 'technician'))
            if (-not $technician.Restricted) { $errors.Add('CIPP does not hold a technician with the role template to its list.') }
            foreach ($fileName in $expectedAdmin.Keys) {
                $requested = @($adminTemplates[$fileName].defaultRoles.value)
                $refused = @($requested | Where-Object { $technician.AllowedRoleIds -notcontains $_ })
                $isGlobal = $fileName -ceq 'Shoothill-Global-Admin.json'
                if ($isGlobal -and $refused.Count -eq 0) { $errors.Add("CIPP would let a technician held to the role template use $fileName.") }
                if (-not $isGlobal -and $refused.Count -gt 0) { $errors.Add("CIPP would refuse a technician held to the role template the roles in $fileName.") }
            }
            if (@($technician.AllowedRoleIds | Where-Object { $neverForTechnicians.Values -contains $_ }).Count -gt 0) {
                $errors.Add('CIPP would let a technician held to the role template grant a role that can take a tenant over.')
            }
            if ((Get-CIPPJITAdminAllowedRoles -Headers (New-Caller -Roles @('authenticated', 'anonymous', 'admin'))).Restricted) {
                $errors.Add('CIPP holds an administrator to the role template; the Global admin template would then be unusable.')
            }
            # With the role template gone, the technician must be able to grant nothing.
            $script:tableRows = @($script:tableRows | Where-Object { $_.PartitionKey -ne 'JITRoleTemplate' })
            $orphaned = Get-CIPPJITAdminAllowedRoles -Headers (New-Caller -Roles @('authenticated', 'anonymous', 'editor', 'technician')) 3>$null
            if (-not $orphaned.Restricted -or @($orphaned.AllowedRoleIds).Count -ne 0) {
                $errors.Add('With the role template missing, CIPP no longer refuses every role to a technician who was held to it.')
            }
            $cippChecked = $true
        }
        catch {
            $errors.Add("CIPP's own code could not be run offline: $($_.Exception.Message)")
        }
    }
}

# ---- Against the Conditional Access baseline -----------------------------------------------------
$conditionalAccessChecked = $false
if ($ConditionalAccessRepositoryPath) {
    $policyRoot = Join-Path (Resolve-Path -LiteralPath $ConditionalAccessRepositoryPath).Path 'Config/ConditionalAccess'
    $wanted = @($adminPolicyRoles | Sort-Object) -join ','
    foreach ($policyFile in $adminPolicyFiles) {
        $policyPath = Join-Path $policyRoot $policyFile
        if (-not (Test-Path -LiteralPath $policyPath)) {
            $errors.Add("Conditional Access policy not found: $policyPath")
            continue
        }
        $users = (Get-Content -LiteralPath $policyPath -Raw | ConvertFrom-Json -Depth 30).conditions.users
        if ((@($users.includeRoles | Sort-Object) -join ',') -cne $wanted) {
            $errors.Add("$policyFile no longer applies to the 14 roles listed in this check. Update the list here and the Conditional Access section of JIT-ADMIN.md.")
        }
        # The guide says partner sign-ins are left out of these policies and JIT accounts are not.
        if ("$($users.excludeGuestsOrExternalUsers.guestOrExternalUserTypes)" -notmatch '(^|,)serviceProvider(,|$)') {
            $errors.Add("$policyFile no longer leaves partner sign-ins out. Update the Conditional Access section of JIT-ADMIN.md.")
        }
    }

    # The guide's rows for the policies that apply to every account, and how far each reaches.
    # A compliant-device policy for desktop and mobile apps does not cover a browser.
    $everyonePolicies = [ordered]@{
        'MSP-CA002-Global-Require-MFA.json'                    = @{ Clients = 'all'; Platforms = ''; Grant = '' }
        'MSP-CA011-Global-Block-Outside-AllowedCountries.json' = @{ Clients = 'all'; Platforms = ''; Grant = 'block' }
        'MSP-CA302-Windows-Require-CompliantDevice.json'       = @{ Clients = 'mobileAppsAndDesktopClients'; Platforms = 'windows'; Grant = 'compliantDevice' }
        'MSP-CA303-macOS-Require-CompliantDevice.json'         = @{ Clients = 'mobileAppsAndDesktopClients'; Platforms = 'macOS'; Grant = 'compliantDevice' }
        'MSP-CA306-Linux-Require-CompliantDevice.json'         = @{ Clients = 'all'; Platforms = 'linux'; Grant = 'compliantDevice' }
    }
    $adminReach = [ordered]@{
        'MSP-CA102-Admins-Require-CompliantDevice.json'          = @{ Clients = 'all'; Grant = 'compliantDevice' }
        'MSP-CA103-Admins-Block-Outside-TrustedLocations.json'   = @{ Clients = 'all'; Grant = 'block' }
        'MSP-CA100-Admins-Require-PhishingResistantMFA.json'     = @{ Clients = 'all'; Grant = '' }
    }
    foreach ($policyFile in @($everyonePolicies.Keys) + @($adminReach.Keys)) {
        $policyPath = Join-Path $policyRoot $policyFile
        if (-not (Test-Path -LiteralPath $policyPath)) { $errors.Add("Conditional Access policy not found: $policyPath"); continue }
        $policy = Get-Content -LiteralPath $policyPath -Raw | ConvertFrom-Json -Depth 30
        $everyone = $everyonePolicies.Contains($policyFile)
        $want = if ($everyone) { $everyonePolicies[$policyFile] } else { $adminReach[$policyFile] }
        $update = 'Update the Conditional Access table in JIT-ADMIN.md and this check.'
        if ($everyone -and @($policy.conditions.users.includeUsers) -notcontains 'All') { $errors.Add("$policyFile no longer applies to every account. $update") }
        if ((@($policy.conditions.clientAppTypes | Sort-Object) -join ',') -cne $want.Clients) { $errors.Add("$policyFile now applies to the client types '$(@($policy.conditions.clientAppTypes) -join ', ')', not '$($want.Clients)'. $update") }
        if ($everyone -and (@($policy.conditions.platforms.includePlatforms | Sort-Object) -join ',') -cne $want.Platforms) { $errors.Add("$policyFile now applies to the platforms '$(@($policy.conditions.platforms.includePlatforms) -join ', ')', not '$($want.Platforms)'. $update") }
        if ($want.Grant -and @($policy.grantControls.builtInControls) -notcontains $want.Grant) { $errors.Add("$policyFile no longer asks for '$($want.Grant)'. $update") }
        if ($everyone -and "$($policy.conditions.users.excludeGuestsOrExternalUsers.guestOrExternalUserTypes)" -notmatch '(^|,)serviceProvider(,|$)') { $errors.Add("$policyFile no longer leaves partner sign-ins out. $update") }
    }
    if ("$((Get-Content -LiteralPath (Join-Path $policyRoot 'MSP-CA100-Admins-Require-PhishingResistantMFA.json') -Raw | ConvertFrom-Json -Depth 30).grantControls.authenticationStrength.displayName)" -notlike 'Phishing-resistant*') {
        $errors.Add('MSP-CA100 no longer asks for phishing-resistant MFA. Update the Conditional Access table in JIT-ADMIN.md and this check.')
    }
    $conditionalAccessChecked = $true
}

if ($errors.Count -gt 0) {
    foreach ($message in $errors) { [Console]::Error.WriteLine("ERROR: $message") }
    [Console]::Error.WriteLine("FAIL: $($errors.Count) error(s).")
    exit 1
}
$cippMessage = if ($cippChecked) { " CIPP's own code lists all of them for a tenant, and holds a technician with the role template to its roles." } else { '' }
$conditionalAccessMessage = if ($conditionalAccessChecked) { " The Conditional Access baseline's policies reach the accounts, roles, platforms and apps the guide's table says." } else { '' }
Write-Output "PASS: $($adminTemplates.Count) JIT admin templates and 1 JIT role template with fixed IDs, names, roles and lengths; every account is deleted at the end and none lasts over 8 hours; the guide's table matches.$cippMessage$conditionalAccessMessage"

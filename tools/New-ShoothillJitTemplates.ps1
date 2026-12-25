#Requires -Version 7.0

<#
.SYNOPSIS
    Generates the JIT admin templates in JITAdminTemplate/ and the JIT role template in
    JITRoleTemplate/.
.DESCRIPTION
    Each file is a CIPP template row: CIPP writes it to its templates table under the
    file's own RowKey, so the RowKeys below must never change. A changed RowKey would
    leave the old template behind in CIPP next to the new one.

    A JIT admin template only fills in CIPP's JIT Admin form. Nothing reaches a tenant
    until a technician picks a tenant, picks the template and submits the form.
#>
[CmdletBinding()]
param(
    [string]$RepositoryRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'
$adminRoot = Join-Path $RepositoryRoot 'JITAdminTemplate'
$roleRoot = Join-Path $RepositoryRoot 'JITRoleTemplate'
New-Item -ItemType Directory -Path $adminRoot, $roleRoot -Force | Out-Null

# Entra ID built-in roles, by the fixed template ID Microsoft gives each one. The names
# are the ones CIPP's own role list uses, so CIPP's forms show them as selected.
$role = @{
    GlobalReader                = @{ label = 'Global Reader'; value = 'f2ef992c-3afb-46b9-b7cf-a126ee74c451' }
    UserAdministrator           = @{ label = 'User Administrator'; value = 'fe930be7-5e62-47db-91af-98c3a49a38b1' }
    AuthenticationAdministrator = @{ label = 'Authentication Administrator'; value = 'c4e39bd9-1100-46d3-8c65-fb160da0071f' }
    ExchangeAdministrator       = @{ label = 'Exchange Administrator'; value = '29232cdf-9323-42fd-ade2-1d097af3e4de' }
    TeamsAdministrator          = @{ label = 'Teams Administrator'; value = '69091246-20e8-4a56-aa4d-066075b2a7a8' }
    SharePointAdministrator     = @{ label = 'SharePoint Administrator'; value = 'f28a1f50-f6e7-4571-818b-6a12f2af6b6c' }
    IntuneAdministrator         = @{ label = 'Intune Administrator'; value = '3a2c62db-5318-420d-8d74-23affee5d9d5' }
    SecurityAdministrator       = @{ label = 'Security Administrator'; value = '194ae4cb-b126-40b2-bd5b-6091b380977d' }
    ComplianceAdministrator     = @{ label = 'Compliance Administrator'; value = '17315797-102d-40b4-93e0-432062caca18' }
    GlobalAdministrator         = @{ label = 'Global Administrator'; value = '62e90394-69f5-4237-9190-012177145e10' }
}
function Select-Role {
    param([Parameter(Mandatory)][string[]]$Name)
    @(foreach ($item in $Name) { [ordered]@{ label = $role[$item].label; value = $role[$item].value } })
}

# The durations CIPP's template form offers. A template keeps the label with the value,
# as the form does.
$duration = @{
    PT1H = '1 Hour'
    PT4H = '4 Hours'
    PT8H = '8 Hours'
}

# Stamped on every row so a template that came from here can be told from one made by hand.
$createdBy = 'CIPP-Standards repository'
$createdDate = '2026-12-25T00:00:00Z'

function Write-TemplateRow {
    param(
        [Parameter(Mandatory)][string]$Folder,
        [Parameter(Mandatory)][string]$PartitionKey,
        [Parameter(Mandatory)][string]$Guid,
        [Parameter(Mandatory)][string]$FileName,
        [Parameter(Mandatory)][System.Collections.IDictionary]$Body
    )
    # JSON is kept as an object, not a string, so a change shows up readably in a diff.
    # CIPP's importer accepts either form.
    $row = [ordered]@{
        PartitionKey = $PartitionKey
        RowKey       = $Guid
        GUID         = $Guid
        JSON         = $Body
    }
    $row | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath (Join-Path $Folder $FileName) -Encoding utf8
}

function Write-JitAdminTemplate {
    param(
        [Parameter(Mandatory)][string]$Guid,
        [Parameter(Mandatory)][string]$FileName,
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][string[]]$Roles,
        [Parameter(Mandatory)][ValidateSet('PT1H', 'PT4H', 'PT8H')][string]$Length
    )
    $body = [ordered]@{
        # Offered on every tenant. A template for all tenants can only create a new
        # account: it cannot name a user, a group or a domain, which belong to one tenant.
        tenantFilter                      = 'AllTenants'
        templateName                      = $Name
        # Never applied on its own. The technician picks the template for the job.
        defaultForTenant                  = $false
        defaultUseRoles                   = $true
        defaultRoles                      = @(Select-Role -Name $Roles)
        defaultUseGroups                  = $false
        defaultGroups                     = @()
        defaultDuration                   = [ordered]@{ label = $duration[$Length]; value = $Length }
        # The account is removed at the end, so nothing is left behind in the tenant.
        defaultExpireAction               = [ordered]@{ label = 'Delete User'; value = 'DeleteUser' }
        # Left empty on purpose: where these go depends on how CIPP's notifications are set up.
        defaultNotificationActions        = @()
        # A Temporary Access Pass signs the account in and counts as MFA, so there is no
        # password to pass on and nothing to register on an account that lasts hours.
        generateTAPByDefault              = $true
        # Left empty on purpose: CIPP will not submit the form until a reason is typed.
        reasonTemplate                    = ''
        defaultVacationMode               = $false
        defaultVacationCAPolicy           = @()
        defaultVacationExcludeAuditAlerts = $false
        defaultUserAction                 = 'create'
        # %cipptechnician% is the signed-in technician's account name before the @. It is
        # the only variable used: the name variables do not exist before CIPP 11.6.1.
        defaultFirstName                  = 'Shoothill'
        defaultLastName                   = 'JIT admin (%cipptechnician%)'
        defaultUserName                   = 'jit-%cipptechnician%'
        createdBy                         = $createdBy
        createdDate                       = $createdDate
    }
    Write-TemplateRow -Folder $adminRoot -PartitionKey 'JITAdminTemplate' -Guid $Guid -FileName $FileName -Body $body
}

# One job per template, with the narrowest roles that cover it. Global admin is the last
# resort and the only one-hour template.
$templates = @(
    @{ Guid = '143048b6-d656-5ec0-9ddc-ee8a832d4631'; FileName = 'Shoothill-Read-Only.json'; Name = 'Shoothill - Read only'; Roles = @('GlobalReader'); Length = 'PT8H' }
    @{ Guid = 'fa67d597-73f0-5531-a682-79820e1e37cf'; FileName = 'Shoothill-Users-And-Sign-In.json'; Name = 'Shoothill - Users and sign-in'; Roles = @('UserAdministrator', 'AuthenticationAdministrator'); Length = 'PT4H' }
    @{ Guid = 'f328a39e-e5c1-5990-9584-d0b6ce94ddf6'; FileName = 'Shoothill-Exchange.json'; Name = 'Shoothill - Exchange'; Roles = @('ExchangeAdministrator'); Length = 'PT4H' }
    @{ Guid = 'dbc01e71-3785-53f9-af5f-f064b250bf17'; FileName = 'Shoothill-Teams-And-SharePoint.json'; Name = 'Shoothill - Teams and SharePoint'; Roles = @('TeamsAdministrator', 'SharePointAdministrator'); Length = 'PT4H' }
    @{ Guid = 'eaffb9ea-a8cb-5033-afd5-81898bb39bcb'; FileName = 'Shoothill-Devices.json'; Name = 'Shoothill - Devices'; Roles = @('IntuneAdministrator'); Length = 'PT4H' }
    @{ Guid = '725a1d6a-88a8-56e4-a7ad-d461be8d7688'; FileName = 'Shoothill-Security.json'; Name = 'Shoothill - Security'; Roles = @('SecurityAdministrator'); Length = 'PT4H' }
    @{ Guid = '1c896bd8-b969-510c-a426-6070417f6968'; FileName = 'Shoothill-Compliance.json'; Name = 'Shoothill - Compliance'; Roles = @('ComplianceAdministrator'); Length = 'PT4H' }
    @{ Guid = '56de5e29-7017-532e-9b3d-2d02b253c689'; FileName = 'Shoothill-Global-Admin.json'; Name = 'Shoothill - Global admin'; Roles = @('GlobalAdministrator'); Length = 'PT1H' }
)
foreach ($template in $templates) { Write-JitAdminTemplate @template }

# The roles a technician may give out through JIT without an administrator: every role
# the templates above use, except Global Administrator. It does nothing until it is
# chosen on a CIPP custom role.
$technicianRoles = @($templates | Where-Object { $_.Roles -notcontains 'GlobalAdministrator' } | ForEach-Object { $_.Roles } | Select-Object -Unique)
Write-TemplateRow -Folder $roleRoot -PartitionKey 'JITRoleTemplate' -Guid '88987ed2-d086-55bd-bc28-21037d6b08f6' -FileName 'Shoothill-Technician-JIT-Roles.json' -Body ([ordered]@{
        templateName = 'Shoothill - Technician JIT roles'
        roles        = @(Select-Role -Name $technicianRoles)
        createdBy    = $createdBy
        createdDate  = $createdDate
    })

Write-Output "Generated $($templates.Count) JIT admin templates in $adminRoot and 1 JIT role template in $roleRoot."

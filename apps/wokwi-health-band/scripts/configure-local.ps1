[CmdletBinding()]
param(
    [string]$ApiBaseUrl = "https://api-doktorcha.encode.uz/api/v1",
    [string]$WokwiApiBaseUrl = "http://host.wokwi.internal:8080/api/v1"
)

$ErrorActionPreference = "Stop"

$localApi = [Uri]$ApiBaseUrl
if (-not $localApi.IsLoopback -or $localApi.Scheme -notin @("http", "https")) {
    throw "ApiBaseUrl must point to a local HTTP or HTTPS backend."
}

$wokwiApi = [Uri]$WokwiApiBaseUrl
if ($wokwiApi.Scheme -ne "http" -or $wokwiApi.Host -ne "host.wokwi.internal") {
    throw "WokwiApiBaseUrl must target the local Wokwi gateway at host.wokwi.internal over HTTP."
}

$email = (Read-Host "Local development account email").Trim()
if (-not $email) {
    throw "Email is required."
}

$securePassword = Read-Host "Local development account password" -AsSecureString
$passwordPointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($securePassword)
try {
    $password = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($passwordPointer)
    $loginBody = @{ email = $email; password = $password } | ConvertTo-Json
    try {
        $session = Invoke-RestMethod `
            -Method Post `
            -Uri "$($localApi.AbsoluteUri.TrimEnd('/'))/auth/login" `
            -ContentType "application/json" `
            -Body $loginBody `
            -TimeoutSec 20
    }
    catch {
        throw "Local login failed. Check the API URL, credentials, and dev backend status."
    }
}
finally {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($passwordPointer)
    $password = $null
    $loginBody = $null
    $securePassword.Dispose()
}

if (-not $session.accessToken) {
    throw "The local API did not return an access token."
}

$headers = @{ Authorization = "Bearer $($session.accessToken)" }
try {
    $members = Invoke-RestMethod `
        -Method Get `
        -Uri "$($localApi.AbsoluteUri.TrimEnd('/'))/family" `
        -Headers $headers `
        -TimeoutSec 20
}
catch {
    throw "Login succeeded, but the API could not load family profiles."
}

$familyProfiles = @($members | Where-Object { $_.id })
$self = @($familyProfiles | Where-Object { $_.relation -eq "SELF" } | Select-Object -First 1)
if ($self.Count -eq 0 -or -not $self[0].id) {
    throw "No SELF family profile was found. Sign in with a patient account."
}

$selectedProfile = $self[0]
$selfIndex = 1
for ($index = 0; $index -lt $familyProfiles.Count; $index++) {
    if ($familyProfiles[$index].id -eq $self[0].id) {
        $selfIndex = $index + 1
        break
    }
}

if ($familyProfiles.Count -gt 1) {
    Write-Host "Choose the family profile for the simulator (default is SELF):"
    for ($index = 0; $index -lt $familyProfiles.Count; $index++) {
        $profile = $familyProfiles[$index]
        $name = [string]$profile.fullName
        if (-not $name) {
            $name = "Family member"
        }
        Write-Host ("  {0}. {1} ({2})" -f ($index + 1), $name, $profile.relation)
    }

    [int]$selectedIndex = $selfIndex
    $selection = (Read-Host "Profile number [$selfIndex]").Trim()
    if ($selection -and -not [int]::TryParse($selection, [ref]$selectedIndex)) {
        throw "Enter one of the listed profile numbers."
    }
    if ($selectedIndex -lt 1 -or $selectedIndex -gt $familyProfiles.Count) {
        throw "Enter one of the listed profile numbers."
    }
    $selectedProfile = $familyProfiles[$selectedIndex - 1]
}

if ($session.accessToken -notmatch '^[A-Za-z0-9._-]+$') {
    throw "The returned access token has an unexpected format."
}
if ($selectedProfile.id -notmatch '^[0-9a-fA-F-]{36}$') {
    throw "The family profile ID has an unexpected format."
}

$projectRoot = Split-Path -Parent $PSScriptRoot
$includeDirectory = Join-Path $projectRoot "include"
New-Item -ItemType Directory -Force -Path $includeDirectory | Out-Null
$secretsPath = Join-Path $includeDirectory "secrets.h"
$header = @(
    "#pragma once",
    "",
    "// Generated for local Wokwi testing. This file is ignored by Git.",
    "#define SALOMAT_API_BASE `"$($wokwiApi.AbsoluteUri.TrimEnd('/'))`"",
    "#define SALOMAT_ACCESS_TOKEN `"$($session.accessToken)`"",
    "#define SALOMAT_FAMILY_MEMBER_ID `"$($selectedProfile.id)`"",
    "",
    "// Wokwi demo location: central Tashkent.",
    "#define SIMULATED_LATITUDE 41.3111",
    "#define SIMULATED_LONGITUDE 69.2797",
    ""
) -join "`r`n"

[System.IO.File]::WriteAllText(
    $secretsPath,
    $header,
    (New-Object System.Text.UTF8Encoding($false))
)

$session = $null
$headers = $null
$members = $null
$familyProfiles = $null
$selectedProfile = $null
$self = $null
$header = $null
Write-Host "Wrote local simulator credentials to include/secrets.h. Token value was not printed."

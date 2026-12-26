#Requires -Version 7.0
$ErrorActionPreference = 'Stop'
if (-not $IsWindows) { throw 'Run this bootstrap on Windows.' }

$source = (Get-Item "$PSScriptRoot/../config/windows/mise").FullName
$link = "$HOME\.config\mise"
if (Test-Path -LiteralPath $link) {
    $item = Get-Item -LiteralPath $link
    if ($item.LinkType -ne 'Junction' -or $item.Target -ne $source) {
        throw "Review existing mise configuration at $link first."
    }
} else {
    New-Item -ItemType Directory -Force "$HOME\.config" | Out-Null
    New-Item -ItemType Junction -Path $link -Target $source | Out-Null
}

if (-not (Get-Command mise.exe -ErrorAction SilentlyContinue)) {
    winget install --id jdx.mise --exact --source winget
    if ($LASTEXITCODE) { throw 'WinGet failed to install mise.' }
    $env:Path = "$env:LOCALAPPDATA\Microsoft\WinGet\Links;$env:Path"
}

# Ignore project-local tools in the caller's directory.
Push-Location $HOME
try {
    mise.exe install
    if ($LASTEXITCODE) { throw 'mise install failed.' }
    mise.exe reshim
    if ($LASTEXITCODE) { throw 'mise reshim failed.' }
} finally {
    Pop-Location
}

# Keep unexpanded variables and the original registry value type.
$shims = "$env:LOCALAPPDATA\mise\shims"
$key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
try {
    $path = $key.GetValue('Path', '', 'DoNotExpandEnvironmentNames')
    if ($shims -notin ($path -split ';')) {
        $kind = if ($path) { $key.GetValueKind('Path') } else { 'ExpandString' }
        $key.SetValue('Path', "$shims;$path", $kind)
    }
} finally {
    $key.Dispose()
}
$env:Path = (@($shims) + @($env:Path -split ';' | Where-Object { $_ -ne $shims })) -join ';'
# Load the tracked profile without replacing existing user settings.
$profileScript = (Get-Item "$PSScriptRoot/../config/windows/profile.ps1").FullName
$loader = ". '" + $profileScript.Replace("'", "''") + "'"
$profilePath = $PROFILE.CurrentUserAllHosts
New-Item -ItemType Directory -Force (Split-Path $profilePath) | Out-Null
if (!(Test-Path -LiteralPath $profilePath) -or
    $loader -notin (Get-Content -LiteralPath $profilePath)) {
    Add-Content -LiteralPath $profilePath -Value ([Environment]::NewLine + $loader)
}
Write-Host 'Sign out and back in to refresh PATH in all applications.'

# Machine PATH (including older Node managers) precedes the user PATH.
$miseExe = Get-Command mise.exe -CommandType Application -ErrorAction SilentlyContinue
if (!$miseExe -and (Test-Path "$env:LOCALAPPDATA\Microsoft\WinGet\Links\mise.exe")) {
    $env:Path = "$env:LOCALAPPDATA\Microsoft\WinGet\Links;$env:Path"
    $miseExe = Get-Command mise.exe -CommandType Application
}
if ($miseExe) {
    (& $miseExe.Source activate pwsh) | Out-String | Invoke-Expression
}

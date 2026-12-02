<#
.SYNOPSIS
    Batch-compile AutoLISP source files to FAS using AutoCAD accoreconsole.
.DESCRIPTION
    Scans -Source directory for .lsp files, compiles each with accoreconsole
    (which runs the Visual LISP compiler), and writes .fas files to -Out.
    Also copies .dcl files. When accoreconsole is unavailable, prints exact
    manual steps for Visual LISP IDE / VS Code extension instead of failing silently.
.PARAMETER Source
    Directory containing .lsp/.dcl source files.
.PARAMETER Out
    Output directory for compiled .fas and copied .dcl files.
.PARAMETER AcadExe
    Optional full path to accoreconsole.exe. Auto-detected from common install paths.
.EXAMPLE
    powershell -File build.ps1 -Source "D:\cad\plugin\src" -Out "D:\cad\plugin\dist"
#>
param(
    [Parameter(Mandatory=$true)][string]$Source,
    [Parameter(Mandatory=$true)][string]$Out,
    [string]$AcadExe = ""
)

$ErrorActionPreference = "Stop"

function Resolve-Accore($exe) {
    if ($exe -and (Test-Path $exe)) { return $exe }
    $candidates = @(
        "${env:ProgramFiles}\Autodesk\AutoCAD 2024\accoreconsole.exe",
        "${env:ProgramFiles}\Autodesk\AutoCAD 2023\accoreconsole.exe",
        "${env:ProgramFiles}\Autodesk\AutoCAD 2022\accoreconsole.exe",
        "${env:ProgramFiles}\Autodesk\AutoCAD 2021\accoreconsole.exe",
        "${env:ProgramFiles}\Autodesk\AutoCAD 2020\accoreconsole.exe",
        "${env:ProgramFiles}\Autodesk\AutoCAD 2018\accoreconsole.exe",
        "${env:ProgramFiles}\Autodesk\AutoCAD 2016\accoreconsole.exe",
        "${env:ProgramFiles}\Autodesk\AutoCAD 2014\accoreconsole.exe"
    )
    foreach ($c in $candidates) { if (Test-Path $c) { return $c } }
    return $null
}

if (-not (Test-Path $Source)) { throw "Source directory not found: $Source" }
if (-not (Test-Path $Out)) { New-Item -ItemType Directory -Path $Out -Force | Out-Null }

$accore = Resolve-Accore $AcadExe
Write-Host "Source : $Source"
Write-Host "Out    : $Out"
Write-Host "accore : $(if ($accore) { $accore } else { 'NOT FOUND' })"

$sc = Get-ChildItem -Path $Source -Filter *.lsp -File
Write-Host "Found $($sc.Count) .lsp file(s)."

if (-not $accore) {
    Write-Host "`n[MANUAL MODE] accoreconsole not found. Compile with one of:"
    Write-Host "  - Visual LISP IDE (2020-/LISPSYS=0): File > Build > Application"
    Write-Host "  - VS Code AutoLISP Extension (2021+): Build command"
    Write-Host "  - In AutoCAD: (vlisp-compile 'st `"$Source\file.lsp`" `"$Out\file.fas`")"
    foreach ($f in $sc) {
        Write-Host "    (vlisp-compile 'st `"$($f.FullName)`" `"$Out\$($f.BaseName).fas`")"
    }
} else {
    $scratch = Join-Path $Out "_build.scr"
    foreach ($f in $sc) {
        $fas = Join-Path $Out "$($f.BaseName).fas"
        $expr = "(vlisp-compile 'st `"$($f.FullName)`" `"$fas`")"
        Set-Content -Path $scratch -Value $expr -Encoding ASCII
        Write-Host "Compiling: $($f.Name) -> $fas"
        & $accore /s $scratch 2>&1 | Out-Null
        if (Test-Path $fas) { Write-Host "  OK" } else { Write-Host "  FAILED - see accoreconsole output" }
    }
    Remove-Item $scratch -Force -ErrorAction SilentlyContinue
}

Get-ChildItem -Path $Source -Filter *.dcl -File | ForEach-Object {
    Copy-Item $_.FullName -Destination (Join-Path $Out $_.Name) -Force
    Write-Host "Copied DCL: $($_.Name)"
}
Write-Host "`nDone. Output: $Out"

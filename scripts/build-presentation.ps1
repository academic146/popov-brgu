param(
    [Parameter(Position = 0, Mandatory = $true)]
    [string]$Plan,
    [Parameter(Position = 1)]
    [string]$Out
)

$ErrorActionPreference = 'Stop'
$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = Split-Path -Parent $scriptRoot
$builder = Join-Path $projectRoot 'skills\interactive-presentations\scripts\build.py'

function Fail {
    param([string]$Message, [int]$Code = 1)
    [Console]::Error.WriteLine($Message)
    exit $Code
}

function Resolve-UserPath {
    param([string]$Value)
    if ([System.IO.Path]::IsPathRooted($Value)) {
        return [System.IO.Path]::GetFullPath($Value)
    }
    return [System.IO.Path]::GetFullPath((Join-Path (Get-Location).Path $Value))
}

function Find-Python {
    $candidates = @(
        @{ Name = 'python'; Prefix = @() },
        @{ Name = 'python3'; Prefix = @() },
        @{ Name = 'py'; Prefix = @('-3') }
    )
    foreach ($candidate in $candidates) {
        $command = Get-Command $candidate.Name -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $command) { continue }
        $exe = $command.Source
        if (-not $exe) { $exe = $command.Path }
        if (-not $exe) { continue }
        $oldErrorAction = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        $versionOutput = $null
        try {
            $call = @()
            $call += $candidate.Prefix
            $call += '--version'
            $versionOutput = & $exe @call 2>$null
            $code = $LASTEXITCODE
        } catch {
            $code = 1
        } finally {
            $ErrorActionPreference = $oldErrorAction
        }
        if ($code -ne 0 -or -not $versionOutput) { continue }
        $text = ($versionOutput | Out-String).Trim()
        if ($text -match 'Python\s+(\d+)\.(\d+)') {
            $major = [int]$Matches[1]
            $minor = [int]$Matches[2]
            if ($major -gt 3 -or ($major -eq 3 -and $minor -ge 10)) {
                return @{ Exe = $exe; Prefix = $candidate.Prefix; Version = $text }
            }
        }
    }
    return $null
}

if (-not (Test-Path -LiteralPath $builder -PathType Leaf)) {
    Fail "Builder not found: $builder" 2
}

try {
    $planFull = Resolve-UserPath $Plan
    if (-not (Test-Path -LiteralPath $planFull -PathType Leaf)) {
        Fail "Plan file not found: $planFull" 2
    }
    if ($Out) {
        $outFull = Resolve-UserPath $Out
    } else {
        $outFull = [System.IO.Path]::ChangeExtension($planFull, '.html')
    }
    $outDir = Split-Path -Parent $outFull
    if ($outDir -and -not (Test-Path -LiteralPath $outDir)) {
        New-Item -ItemType Directory -Path $outDir -Force | Out-Null
    }
} catch {
    Fail $_.Exception.Message 2
}

$python = Find-Python
if (-not $python) {
    Fail "Python 3.10+ was not found (tried: python, python3, py -3). Install Python or use skills\interactive-presentations\references\direct-html.md." 3
}

Write-Host "Python : $($python.Exe) ($($python.Version))"
Write-Host "Plan   : $planFull"
Write-Host "Output : $outFull"

$callArgs = @()
$callArgs += $python.Prefix
$callArgs += @($builder, '--plan', $planFull, '--out', $outFull, '--force')

& $python.Exe @callArgs
$buildExit = $LASTEXITCODE
if ($buildExit -ne 0) {
    Fail "Presentation build failed (exit code $buildExit)." $buildExit
}
if (-not (Test-Path -LiteralPath $outFull -PathType Leaf)) {
    Fail "Build finished but output file was not created: $outFull" 4
}
Write-Host "OK: $outFull"
exit 0

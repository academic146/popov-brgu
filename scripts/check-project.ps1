$ErrorActionPreference = 'Stop'
$scriptRoot = $PSScriptRoot
$root = Split-Path -Parent $scriptRoot
$script:errors = New-Object System.Collections.Generic.List[string]
$script:passed = 0

function Add-Fail {
    param([string]$Message)
    $script:errors.Add($Message) | Out-Null
}

function Add-Ok {
    param([string]$Message)
    $script:passed++
    Write-Host ("[OK] " + $Message)
}

function Check-File {
    param([string]$RelativePath)
    $full = Join-Path $root $RelativePath
    if (Test-Path -LiteralPath $full -PathType Leaf) {
        return $true
    }
    Add-Fail ("Missing file: " + $RelativePath)
    return $false
}

function Read-Utf8 {
    param([string]$Path)
    return [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
}

Write-Host ("Project root: " + $root)

# 1. Required files
$required = @(
    'README.md',
    'opencode.json',
    '.gitignore',
    'instructions\README.md',
    'instructions\usage.md',
    'instructions\testing.md',
    'roles\README.md',
    'skills\README.md',
    'skills\lecture-builder\SKILL.md',
    'skills\interactive-presentations\SKILL.md',
    'skills\interactive-presentations\scripts\build.py',
    'skills\interactive-presentations\scripts\panels.py',
    'skills\interactive-presentations\references\plan.md',
    'skills\interactive-presentations\references\example.json',
    'skills\interactive-presentations\references\direct-html.md',
    'skills\interactive-presentations\assets\deck.css',
    'skills\interactive-presentations\assets\runtime.js',
    'skills\interactive-presentations\assets\icons.svg',
    'skills\interactive-presentations\assets\Inter.ttf',
    'skills\interactive-presentations\assets\Inter-OFL.txt',
    'skills\interactive-presentations\agents\openai.yaml',
    'scripts\check-project.ps1',
    'scripts\build.bat',
    'scripts\build-presentation.ps1',
    'scripts\export-pdf.ps1'
)
$missing = 0
foreach ($rel in $required) {
    if (-not (Check-File $rel)) { $missing++ }
}
if ($missing -eq 0) { Add-Ok ("Required files present: " + $required.Count) }

# 2. Discipline folders (any non-hidden dir except infrastructure dirs)
$infra = @('instructions', 'roles', 'skills', 'scripts')
$disciplines = @()
foreach ($dir in Get-ChildItem -LiteralPath $root -Directory -Force) {
    if ($dir.Name.StartsWith('.')) { continue }
    if ($infra -contains $dir.Name) { continue }
    $disciplines += $dir.FullName
}
if ($disciplines.Count -eq 0) {
    Add-Fail "No discipline folder found."
} else {
    Add-Ok ("Discipline folders: " + (($disciplines | ForEach-Object { Split-Path -Leaf $_ }) -join ', '))
}

$allDisciplineDocsOk = $true
foreach ($disc in $disciplines) {
    $discName = Split-Path -Leaf $disc
    $needed = @('README.md', 'plan.md', 'templates\lecture-template.md', 'templates\presentation-template.html', 'templates\style.md', 'sources\README.md', 'images\README.md', 'labs\README.md')
    foreach ($rel in $needed) {
        $full = Join-Path $disc $rel
        if (-not (Test-Path -LiteralPath $full -PathType Leaf)) {
            Add-Fail ("Missing file in discipline '" + $discName + "': " + $rel)
            $allDisciplineDocsOk = $false
        }
    }
    $outDir = Join-Path $disc 'output'
    if (-not (Test-Path -LiteralPath $outDir -PathType Container)) {
        Add-Fail ("Missing output folder in discipline '" + $discName + "'.")
        $allDisciplineDocsOk = $false
        continue
    }
    $outputs = @(Get-ChildItem -LiteralPath $outDir -File -Force)
    if ($outputs.Count -eq 0) {
        Add-Fail ("Empty output folder in discipline '" + $discName + "'.")
        $allDisciplineDocsOk = $false
    }
    $htmlFiles = @($outputs | Where-Object { $_.Extension -ieq '.html' })
    $mdFiles = @($outputs | Where-Object { $_.Extension -ieq '.md' })
    $pdfFiles = @($outputs | Where-Object { $_.Extension -ieq '.pdf' })
    if ($htmlFiles.Count -eq 0) { Add-Fail ("No HTML presentation in output of '" + $discName + "'."); $allDisciplineDocsOk = $false }
    if ($mdFiles.Count -eq 0) { Add-Fail ("No lecture markdown in output of '" + $discName + "'."); $allDisciplineDocsOk = $false }
    if ($pdfFiles.Count -eq 0) { Add-Fail ("No PDF presentation in output of '" + $discName + "'."); $allDisciplineDocsOk = $false }
    foreach ($pdf in $pdfFiles) {
        if ($pdf.Length -lt 1024) { Add-Fail ("PDF looks empty: " + $pdf.Name); $allDisciplineDocsOk = $false }
        if ($pdf.Length -gt 30MB) { Add-Fail ("PDF exceeds 30 MB: " + $pdf.Name); $allDisciplineDocsOk = $false }
    }
}
if ($allDisciplineDocsOk) { Add-Ok "Discipline structure and output artifacts" }

# 3. Empty folders and temp files
$emptyDirs = @()
foreach ($dir in Get-ChildItem -LiteralPath $root -Directory -Recurse -Force) {
    if ($dir.Name -eq '.git' -or $dir.FullName -match '\\\.git($|\\)') { continue }
    $first = Get-ChildItem -LiteralPath $dir.FullName -Force | Select-Object -First 1
    if (-not $first) { $emptyDirs += $dir.FullName }
}
if ($emptyDirs.Count -gt 0) {
    foreach ($dir in $emptyDirs) { Add-Fail ("Empty folder: " + $dir) }
} else { Add-Ok "No empty folders" }

$tempFiles = @(Get-ChildItem -LiteralPath $root -File -Recurse -Force | Where-Object { $_.Name.StartsWith('~$') })
if ($tempFiles.Count -gt 0) {
    foreach ($file in $tempFiles) { Add-Fail ("Temporary Office file: " + $file.FullName) }
} else { Add-Ok "No temporary Office files" }

# 4. JSON files
function Test-JsonFile {
    param([string]$Path)
    try {
        $text = Read-Utf8 $Path
        $obj = $text | ConvertFrom-Json
        return $obj
    } catch {
        Add-Fail ("Invalid JSON: " + $Path + " :: " + $_.Exception.Message)
        return $null
    }
}

$configPath = Join-Path $root 'opencode.json'
$config = Test-JsonFile $configPath
if ($config) {
    $configOk = $true
    if (-not $config.'$schema') { Add-Fail "opencode.json: missing `$schema"; $configOk = $false }
    if ($config.skills) {
        foreach ($entry in @($config.skills)) {
            $candidate = [string]$entry
            if ($candidate -match '^(https?://)') { continue }
            if ($candidate.StartsWith('~/') -or [System.IO.Path]::IsPathRooted($candidate)) { continue }
            $resolved = Join-Path $root ($candidate -replace '^\./', '' -replace '/', '\')
            if (-not (Test-Path -LiteralPath $resolved)) {
                Add-Fail ("opencode.json: skills path not found: " + $candidate)
                $configOk = $false
            }
        }
    } else {
        Add-Fail "opencode.json: 'skills' array is missing"; $configOk = $false
    }
    if ($config.instructions) {
        foreach ($entry in @($config.instructions)) {
            $candidate = [string]$entry
            if ($candidate -match '^(https?://)') { continue }
            $resolved = Join-Path $root ($candidate -replace '^\./', '' -replace '/', '\')
            if ($candidate -match '[?*]') {
                if (-not (Get-ChildItem -Path $resolved -ErrorAction SilentlyContinue | Select-Object -First 1)) {
                    Add-Fail ("opencode.json: instructions pattern matches nothing: " + $candidate); $configOk = $false
                }
            } elseif (-not (Test-Path -LiteralPath $resolved)) {
                Add-Fail ("opencode.json: instructions file not found: " + $candidate); $configOk = $false
            }
        }
    }
    if ($configOk) { Add-Ok "opencode.json is valid and paths resolve" }
}

$example = Test-JsonFile (Join-Path $root 'skills\interactive-presentations\references\example.json')
if ($example) {
    if (@($example.slides).Count -gt 0) { Add-Ok "example.json is valid" }
    else { Add-Fail "example.json has no slides" }
}

$allMetaOk = $true
foreach ($meta in @(Get-ChildItem -LiteralPath $root -Recurse -Force -File -Filter '*.meta.json')) {
    $obj = Test-JsonFile $meta.FullName
    if (-not $obj) { $allMetaOk = $false; continue }
    if ($obj.files) {
        foreach ($prop in $obj.files.PSObject.Properties) {
            $target = Join-Path $meta.DirectoryName ([string]$prop.Value)
            if (-not (Test-Path -LiteralPath $target -PathType Leaf)) {
                Add-Fail ("meta.json references missing file: " + $prop.Value + " (" + $meta.Name + ")")
                $allMetaOk = $false
            }
        }
    }
}
if ($allMetaOk) { Add-Ok "all *.meta.json files are valid and point to existing files" }

# 5. Markdown relative links
$mdLinkOk = $true
foreach ($md in @(Get-ChildItem -LiteralPath $root -Recurse -Force -File -Filter '*.md')) {
    $text = Read-Utf8 $md.FullName
    foreach ($match in [regex]::Matches($text, '\[[^\]]*\]\(([^)]+)\)')) {
        $target = $match.Groups[1].Value.Trim()
        if ($target -match '^(https?://|mailto:|#)') { continue }
        if ($target -match '\s+"[^"]*"$') { $target = ($target -replace '\s+"[^"]*"$', '') }
        $target = $target.Trim('<', '>')
        $target = ($target -split '#')[0]
        if (-not $target) { continue }
        try { $target = [Uri]::UnescapeDataString($target) } catch {}
        $resolved = Join-Path $md.DirectoryName ($target -replace '/', '\')
        if (-not (Test-Path -LiteralPath $resolved)) {
            Add-Fail ("Broken markdown link in " + $md.FullName + " -> " + $match.Groups[1].Value)
            $mdLinkOk = $false
        }
    }
}
if ($mdLinkOk) { Add-Ok "Markdown relative links resolve" }

# 6. HTML self-containment
$htmlOk = $true
foreach ($htmlFile in @(Get-ChildItem -LiteralPath $root -Recurse -Force -File -Filter '*.html' | Where-Object { $_.FullName -match '\\output\\' })) {
    $name = $htmlFile.Name
    $text = Read-Utf8 $htmlFile.FullName
    if ($text.Contains([char]0xFFFD)) {
        Add-Fail ("Broken UTF-8 characters in " + $name); $htmlOk = $false
    }
    $slideCount = [regex]::Matches($text, '<section\b[^>]*class="[^"]*\bslide\b').Count
    if ($slideCount -eq 0) { Add-Fail ("No slides found in " + $name); $htmlOk = $false }

    if ([regex]::IsMatch($text, '(?i)\b(?:src|href)\s*=\s*["'']\s*(?:https?:)?//')) {
        Add-Fail ("External src/href dependency in " + $name); $htmlOk = $false
    }
    if ([regex]::IsMatch($text, '(?i)<script\b[^>]*\bsrc\s*=')) {
        Add-Fail ("External script in " + $name); $htmlOk = $false
    }
    if ([regex]::IsMatch($text, '(?i)<link\b[^>]*\bhref\s*=')) {
        Add-Fail ("External stylesheet/link in " + $name); $htmlOk = $false
    }
    if ([regex]::IsMatch($text, '(?i)@import\s')) {
        Add-Fail ("CSS @import found in " + $name); $htmlOk = $false
    }
    if (-not [regex]::IsMatch($text, '(?i)<style\b') -or -not [regex]::IsMatch($text, '(?i)<script\b')) {
        Add-Fail ("Missing inline style or script in " + $name); $htmlOk = $false
    }

    $ids = @{}
    foreach ($m in [regex]::Matches($text, '\bid="([^"]+)"')) {
        $id = $m.Groups[1].Value
        if ($ids.ContainsKey($id)) { Add-Fail ("Duplicate id '$id' in " + $name); $htmlOk = $false }
        else { $ids[$id] = $true }
    }

    foreach ($m in [regex]::Matches($text, '(?i)\b(?:src|href)\s*=\s*["'']([^"'']+)["'']')) {
        $ref = $m.Groups[1].Value.Trim()
        if (-not $ref) { continue }
        if ($ref -match '^(https?:|data:|mailto:|javascript:|tel:|#)') {
            if ($ref -match '^#(.+)$') {
                $anchor = $Matches[1]
                if (-not $ids.ContainsKey($anchor)) {
                    Add-Fail ("Broken anchor '#$anchor' in " + $name); $htmlOk = $false
                }
            }
            continue
        }
        $local = ($ref -split '[?#]')[0]
        if (-not $local) { continue }
        try { $local = [Uri]::UnescapeDataString($local) } catch {}
        $resolved = Join-Path $htmlFile.DirectoryName ($local -replace '/', '\')
        if (-not (Test-Path -LiteralPath $resolved)) {
            Add-Fail ("Broken local resource '$ref' in " + $name); $htmlOk = $false
        }
    }
}
if ($htmlOk) { Add-Ok "Output HTML presentations are self-contained" }

# Summary
Write-Host ""
if ($script:errors.Count -eq 0) {
    Write-Host ("CHECK PASSED (" + $script:passed + " checks)")
    exit 0
}
Write-Host ("CHECK FAILED: " + $script:errors.Count + " error(s), " + $script:passed + " passed")
foreach ($err in $script:errors) { Write-Host ("  - " + $err) }
exit 1

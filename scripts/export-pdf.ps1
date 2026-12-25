param(
    [Parameter(Position = 0, Mandatory = $true)]
    [string]$Html,
    [Parameter(Position = 1)]
    [string]$Out
)

$ErrorActionPreference = 'Stop'

function Resolve-UserPath {
    param([string]$Value)
    if ([System.IO.Path]::IsPathRooted($Value)) {
        return [System.IO.Path]::GetFullPath($Value)
    }
    return [System.IO.Path]::GetFullPath((Join-Path (Get-Location).Path $Value))
}

$htmlPath = Resolve-UserPath $Html
if (-not (Test-Path -LiteralPath $htmlPath -PathType Leaf)) {
    Write-Error "HTML file not found: $htmlPath"
    exit 2
}
if ($Out) {
    $outPath = Resolve-UserPath $Out
} else {
    $outPath = [System.IO.Path]::ChangeExtension($htmlPath, '.pdf')
}
$outDir = Split-Path -Parent $outPath
if ($outDir -and -not (Test-Path -LiteralPath $outDir)) {
    New-Item -ItemType Directory -Path $outDir -Force | Out-Null
}

$browserCandidates = @(
    (Join-Path ${env:ProgramFiles(x86)} 'Microsoft\Edge\Application\msedge.exe'),
    (Join-Path $env:ProgramFiles 'Microsoft\Edge\Application\msedge.exe'),
    (Join-Path $env:ProgramFiles 'Google\Chrome\Application\chrome.exe'),
    (Join-Path ${env:ProgramFiles(x86)} 'Google\Chrome\Application\chrome.exe')
)
$browser = $null
foreach ($candidate in $browserCandidates) {
    if ($candidate -and (Test-Path -LiteralPath $candidate -PathType Leaf)) {
        $browser = $candidate
        break
    }
}
if (-not $browser) {
    Write-Error "Microsoft Edge or Google Chrome was not found. Install one of them to export PDF."
    exit 3
}

$htmlText = [System.IO.File]::ReadAllText($htmlPath, [System.Text.Encoding]::UTF8)

$printStyle = @'
<style id="pdf-export-style">
@page { size: 1280px 720px; margin: 0; }
html, body {
  display: block !important;
  width: auto !important;
  height: auto !important;
  min-height: 0 !important;
  overflow: visible !important;
  background: #fff !important;
  margin: 0 !important;
  padding: 0 !important;
}
#viewport {
  display: block !important;
  width: auto !important;
  height: auto !important;
  overflow: visible !important;
}
#print-root { display: block !important; }
.print-page {
  position: relative !important;
  width: 1280px !important;
  height: 720px !important;
  overflow: hidden !important;
  background: #fff !important;
  page-break-after: always;
  break-after: page;
  page-break-inside: avoid;
  break-inside: avoid;
}
.print-page:last-child {
  page-break-after: auto;
  break-after: auto;
}
.print-page > .print-slide {
  position: absolute !important;
  left: 0 !important;
  top: 0 !important;
  right: auto !important;
  bottom: auto !important;
  width: 1280px !important;
  height: 720px !important;
  margin: 0 !important;
  visibility: visible !important;
  opacity: 1 !important;
  pointer-events: auto !important;
  display: block !important;
  transform: none !important;
  zoom: 1 !important;
}
.print-page .slide-number { display: inline-block !important; }
.symbols, svg.symbols { display: none !important; }
.controls, .toolbar, #announce, .deck-live, #slide-dots { display: none !important; }
</style>
'@

$printScript = @'
<script id="pdf-export-script">
(() => {
  const deck = document.getElementById('deck');
  if (!deck) return;
  const slides = Array.from(deck.querySelectorAll(':scope > section.slide, :scope > .slide'));
  if (!slides.length) return;
  const printRoot = document.createElement('div');
  printRoot.id = 'print-root';
  for (const slide of slides) {
    let maxStep = Math.max(0, (Number(slide.dataset.stepCount) || 1) - 1);
    slide.querySelectorAll('[data-step]').forEach((el) => {
      const n = Number(el.dataset.step);
      if (Number.isFinite(n) && n > maxStep) maxStep = n;
    });
    for (let step = 0; step <= maxStep; step++) {
      const page = document.createElement('div');
      page.className = 'print-page';
      const clone = slide.cloneNode(true);
      clone.classList.add('print-slide', 'is-current');
      clone.removeAttribute('hidden');
      clone.removeAttribute('data-current-step');
      clone.querySelectorAll('[hidden]').forEach((el) => el.removeAttribute('hidden'));
      clone.querySelectorAll('[data-step]').forEach((el) => {
        const n = Number(el.dataset.step) || 0;
        const visible = n <= step;
        el.style.display = visible ? '' : 'none';
        el.classList.toggle('is-visible', visible);
      });
      const phaseCount = Math.max(1, Number(clone.dataset.stepCount) || 1);
      clone.querySelectorAll('[data-from], [data-until]').forEach((el) => {
        const from = Number(el.dataset.from) || 0;
        const until = el.dataset.until !== undefined ? Number(el.dataset.until) : (phaseCount - 1);
        const visible = from <= step && step <= until;
        el.classList.toggle('phase-off', !visible);
        el.style.visibility = visible ? 'visible' : 'hidden';
        el.style.opacity = visible ? '1' : '0';
        el.style.pointerEvents = visible ? 'auto' : 'none';
      });
      clone.querySelectorAll('button[data-go-step]').forEach((button) => {
        if (Number(button.dataset.goStep) <= step) button.setAttribute('aria-current', 'done');
        else button.removeAttribute('aria-current');
      });
      clone.querySelectorAll('details').forEach((details) => details.setAttribute('open', ''));
      page.appendChild(clone);
      printRoot.appendChild(page);
    }
  }
  const viewport = document.getElementById('viewport');
  if (viewport) {
    viewport.innerHTML = '';
    viewport.appendChild(printRoot);
  } else {
    document.body.appendChild(printRoot);
  }
  deck.style.display = 'none';
})();
</script>
'@

$injection = $printStyle + "`n" + $printScript
$bodyClose = $htmlText.LastIndexOf('</body>')
if ($bodyClose -ge 0) {
    $printHtml = $htmlText.Substring(0, $bodyClose) + $injection + "`n" + $htmlText.Substring($bodyClose)
} else {
    $printHtml = $htmlText + $injection
}

$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('opencode-pdf-' + [Guid]::NewGuid().ToString('N'))
$profileDir = Join-Path $tempRoot 'profile'
$tempHtml = Join-Path $tempRoot 'print.html'
New-Item -ItemType Directory -Path $tempRoot -Force | Out-Null
New-Item -ItemType Directory -Path $profileDir -Force | Out-Null
[System.IO.File]::WriteAllText($tempHtml, $printHtml, (New-Object System.Text.UTF8Encoding($false)))

if (Test-Path -LiteralPath $outPath) { Remove-Item -LiteralPath $outPath -Force }
$uri = ([System.Uri]$tempHtml).AbsoluteUri
$argLine = @(
    '--headless=new',
    '--disable-gpu',
    '--no-first-run',
    '--no-default-browser-check',
    '--disable-extensions',
    '--disable-background-networking',
    '--no-pdf-header-footer',
    '--run-all-compositor-stages-before-draw',
    '--virtual-time-budget=4000',
    ('--user-data-dir="' + $profileDir + '"'),
    ('--print-to-pdf="' + $outPath + '"'),
    ('"' + $uri + '"')
) -join ' '

Write-Host ("Browser: " + $browser)
Write-Host ("HTML   : " + $htmlPath)
Write-Host ("PDF    : " + $outPath)

try {
    $process = Start-Process -FilePath $browser -ArgumentList $argLine -Wait -PassThru -WindowStyle Hidden
    if ($process.ExitCode -ne 0) {
        Write-Error "Browser exited with code $($process.ExitCode)."
        exit 4
    }
    if (-not (Test-Path -LiteralPath $outPath -PathType Leaf)) {
        Write-Error "PDF was not created. Browser may not support headless print-to-pdf."
        exit 4
    }
    $size = (Get-Item -LiteralPath $outPath).Length
    if ($size -lt 1024) {
        Write-Error "Created PDF is too small ($size bytes)."
        exit 4
    }
    Write-Host ("OK: " + $outPath + " (" + $size + " bytes)")
    exit 0
} finally {
    if (Test-Path -LiteralPath $tempRoot) { Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue }
}

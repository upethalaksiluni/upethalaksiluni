[CmdletBinding()]
param(
    [string]$Root,
    [switch]$SkipGitChecks,
    [switch]$Release,
    [switch]$CheckPublicLinks
)
$ErrorActionPreference = 'Stop'

# Resolve the repository root after parameter binding.
if ([string]::IsNullOrWhiteSpace($Root)) {

    $scriptDirectory = $PSScriptRoot

    if ([string]::IsNullOrWhiteSpace($scriptDirectory)) {

        $scriptPath = $PSCommandPath

        if ([string]::IsNullOrWhiteSpace($scriptPath)) {
            $scriptPath = $MyInvocation.MyCommand.Path
        }

        if ([string]::IsNullOrWhiteSpace($scriptPath)) {
            throw 'Unable to resolve the script location. Supply -Root explicitly.'
        }

        $scriptDirectory = Split-Path -Parent $scriptPath
    }

    $Root = Split-Path -Parent $scriptDirectory
}

if (-not (Test-Path -LiteralPath $Root -PathType Container)) {
    throw "Repository directory not found: $Root"
}

$Root = [System.IO.Path]::GetFullPath($Root)
$Root = [IO.Path]::GetFullPath($Root)
$prefix = $Root.TrimEnd([IO.Path]::DirectorySeparatorChar,[IO.Path]::AltDirectorySeparatorChar) + [IO.Path]::DirectorySeparatorChar
$errorsFound = New-Object 'System.Collections.Generic.List[string]'
$links = New-Object 'System.Collections.Generic.List[string]'
$documents = @('README.md','docs/technical-skills.md','docs/projects.md','docs/research.md','docs/maintenance.md','certification/README.md','resume/README.md')
foreach ($rel in $documents) {
    $path = Join-Path $Root $rel
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { $errorsFound.Add("Missing document: $rel"); continue }
    $content = [IO.File]::ReadAllText($path)
    if ($content -match '(?im)\bCTO\b|count_private=true|readme-typing-svg|skillicons\.dev') { $errorsFound.Add("Disallowed profile content: $rel") }
    foreach ($img in [regex]::Matches($content,'(?is)<img\b[^>]*>')) {
        if ($img.Value -notmatch '\balt\s*=\s*"[^"]+"') { $errorsFound.Add("Image without alt: $rel") }
    }
    foreach ($m in [regex]::Matches($content,'\]\(([^)\s]+)\)|\b(?:src|srcset)="([^"]+)"')) {
        $target = if ($m.Groups[1].Success) { $m.Groups[1].Value } else { $m.Groups[2].Value }
        if ($target -match '^https://') {
            if (-not $m.Groups[1].Success) { $errorsFound.Add("External image: $rel") }
            $links.Add($target)
            continue
        }
        if ($target -match '^mailto:|^#') { continue }
        if ($target -match '^[a-zA-Z][a-zA-Z0-9+.-]*:') { $errorsFound.Add("Unsupported URL: $rel"); continue }
        $local = ($target -split '#',2)[0]
        $resolved = [IO.Path]::GetFullPath((Join-Path (Split-Path -Parent $path) $local))
        if (-not $resolved.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase) -or -not (Test-Path -LiteralPath $resolved -PathType Leaf)) {
            $errorsFound.Add("Missing or unsafe relative link: $rel -> $target")
        }
        if ($local -match '\.(pdf|docx|jpe?g)$') { $errorsFound.Add("Unapproved document link: $rel") }
    }
}
foreach ($rel in @('assets/branding/hero-light.svg','assets/branding/hero-dark.svg','github/snake.svg','github/snake-dark.svg')) {
    $path = Join-Path $Root $rel
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { $errorsFound.Add("Missing asset: $rel"); continue }
    try {
        if ((Get-Item -LiteralPath $path).Length -gt 500000) { throw 'Asset exceeds 500 KB' }
        $settings = New-Object System.Xml.XmlReaderSettings
        $settings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
        $settings.XmlResolver = $null
        $doc = New-Object System.Xml.XmlDocument
        $doc.XmlResolver = $null
        $reader = [System.Xml.XmlReader]::Create($path,$settings)
        try { $doc.Load($reader) } finally { $reader.Dispose() }
        if ($doc.DocumentElement.LocalName -ne 'svg') { throw 'Not SVG' }
        foreach ($node in $doc.SelectNodes('//*')) {
            if ($node.LocalName -in @('script','foreignObject','iframe','image','a')) { throw 'Unsupported embedded or active element' }
            foreach ($attr in $node.Attributes) {
                if ($attr.LocalName -match '^on' -or ($attr.LocalName -eq 'href' -and $attr.Value -notmatch '^#')) { throw 'Active or external SVG reference' }
            }
        }
        if ($doc.OuterXml -match '(?i)@import|url\(\s*["'']?(?:https?:|//|data:)') { throw 'External stylesheet or resource' }
        if ($rel.StartsWith('github/') -and $doc.OuterXml -notmatch 'prefers-reduced-motion') { throw 'Missing reduced-motion rule' }
    } catch { $errorsFound.Add("SVG validation: $rel : $($_.Exception.Message)") }
}
foreach ($rel in @('.github/workflows/snake.yml','.github/workflows/profile-validation.yml','.github/dependabot.yml')) {
    $path = Join-Path $Root $rel
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { $errorsFound.Add("Missing configuration: $rel"); continue }
    $content = [IO.File]::ReadAllText($path)
    foreach ($m in [regex]::Matches($content,'(?m)^\s*(?:-\s*)?uses:\s*([^\s#]+)')) {
        if ($m.Groups[1].Value -notmatch '@[a-f0-9]{40}$') { $errorsFound.Add("Unpinned action: $rel") }
    }
    if ($rel -match 'snake\.yml$' -and ($content -notmatch 'workflow_dispatch:' -or $content -notmatch 'schedule:' -or $content -match '(?m)^\s+push:')) { $errorsFound.Add('Unexpected snake trigger configuration') }
}
foreach ($rel in @('snake.yml','snake.svg','snake-dark.svg')) {
    if (Test-Path -LiteralPath (Join-Path $Root $rel)) { $errorsFound.Add("Legacy duplicate still present: $rel") }
}
if (-not $SkipGitChecks) {
    & git -C $Root diff --check
    if ($LASTEXITCODE -ne 0) { $errorsFound.Add('Git whitespace check failed') }
    & git -C $Root diff --cached --check
    if ($LASTEXITCODE -ne 0) { $errorsFound.Add('Staged Git whitespace check failed') }
    $tracked = @(& git -C $Root ls-files)
    if ($LASTEXITCODE -ne 0) { $errorsFound.Add('Unable to inspect tracked paths') }
    # Explicit public credential approval, 22 December 2026.
    # Approval applies only to this exact file and SHA256 hash.
    $approvedCredentials = @{
        'certification/UpethaLaksiluni.png' = '85943589330240CDCAD589224AE06B4D57296B02AE2E8198F3EF7EB43EB20D72'
        'certification/credentials-carousel.gif' = '05647D3C8AE86CFF71B38A603FE1679B92FB25637B683101696AE766AD31645F'
    }

    $sensitive = @(
        $tracked | Where-Object {
            $_ -match '(?i)^(resume|certification)/.*\.(pdf|doc|docx|png|jpg|jpeg|webp|tiff|gif)$'
        }
    )

    $unapproved = @()

    foreach ($relativePath in $sensitive) {

        if ($approvedCredentials.ContainsKey($relativePath)) {

            $assetPath = Join-Path $Root $relativePath

            if (Test-Path -LiteralPath $assetPath -PathType Leaf) {

                $assetHash = (
                    Get-FileHash -LiteralPath $assetPath -Algorithm SHA256
                ).Hash

                $indexHash = @(
                    & git -C $Root rev-parse --verify ":$relativePath"
                )

                $indexExit = $LASTEXITCODE

                $workingHash = @(
                    & git -C $Root hash-object -- $relativePath
                )

                $workingExit = $LASTEXITCODE

                if (
                    $assetHash -eq $approvedCredentials[$relativePath] -and
                    $indexExit -eq 0 -and
                    $workingExit -eq 0 -and
                    ($indexHash -join '') -eq ($workingHash -join '')
                ) {

                    Write-Host "Approved public credential: $relativePath"
                    continue
                }
            }
        }

        $unapproved += $relativePath
    }

    if ($unapproved.Count -gt 0) {

        Write-Warning 'Unapproved tracked credential/CV assets require review.'

        foreach ($relativePath in $unapproved) {
            Write-Host "Review tracked asset: $relativePath"
        }

        if ($Release) {
            $errorsFound.Add('Publication blocked: unapproved tracked credential/CV assets remain.')
        }
    }
    foreach ($rel in @('resume/Upetha_Laksiluni_Master_CV.pdf','certification/aws-academy-cloud-foundations.jpg','certification/generative-ai-llm-learning.jpg','certification/higher-diploma.jpg','certification/linux-beginners-learning.jpg','certification/sqlite-node-learning.jpg')) {
        & git -C $Root check-ignore --no-index --quiet -- $rel
        if ($LASTEXITCODE -ne 0) { $errorsFound.Add("Missing private-file ignore rule: $rel") }
    }
}
if ($CheckPublicLinks) {
    foreach ($uri in ($links | Sort-Object -Unique)) {
        try {
            $r = Invoke-WebRequest -UseBasicParsing -Uri $uri -Method Get -TimeoutSec 20 -Headers @{'User-Agent'='ProfileLinkReview'}
            Write-Host ("Link {0}: {1}" -f [int]$r.StatusCode,$uri)
        } catch { Write-Warning "Link needs manual review: $uri" }
    }
}
if ($errorsFound.Count -gt 0) {
    $errorsFound | ForEach-Object { Write-Host $_ -ForegroundColor Red }
    throw "Profile validation failed: $($errorsFound.Count) issue(s)."
}
Write-Host 'Structural profile validation passed. Publication and visual acceptance are separate.' -ForegroundColor Green

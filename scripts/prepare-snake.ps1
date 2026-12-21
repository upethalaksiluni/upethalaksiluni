[CmdletBinding()]
param([string]$Root)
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
foreach ($rel in @('github/snake.svg','github/snake-dark.svg')) {
    $path = Join-Path $Root $rel
    $settings = New-Object System.Xml.XmlReaderSettings
    $settings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
    $settings.XmlResolver = $null
    $doc = New-Object System.Xml.XmlDocument
    $doc.PreserveWhitespace = $true
    $doc.XmlResolver = $null
    $reader = [System.Xml.XmlReader]::Create($path,$settings)
    try { $doc.Load($reader) } finally { $reader.Dispose() }
    if ($doc.DocumentElement.LocalName -ne 'svg') { throw "Not SVG: $rel" }
    $style = $doc.SelectSingleNode("//*[local-name()='style' and @id='profile-reduced-motion']")
    if ($null -eq $style) {
        $style = $doc.CreateElement('style','http://www.w3.org/2000/svg')
        $style.SetAttribute('id','profile-reduced-motion')
        [void]$doc.DocumentElement.AppendChild($style)
    }
    $style.InnerText = '@media (prefers-reduced-motion: reduce) { * { animation: none !important; transition: none !important; } }'
    [IO.File]::WriteAllText(
        $path,
        ($doc.OuterXml -replace '\r\n?', "`n").TrimEnd([char]10) + "`n",
        (New-Object Text.UTF8Encoding($false))
    )
}

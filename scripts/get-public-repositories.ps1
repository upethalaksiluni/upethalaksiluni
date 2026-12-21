[CmdletBinding()]
param([string]$Username = 'upethalaksiluni')
$ErrorActionPreference = 'Stop'
if ($Username -notmatch '^[a-zA-Z0-9-]{1,39}$') { throw 'Invalid GitHub username.' }
$headers = @{'Accept'='application/vnd.github+json';'User-Agent'='ProfileRepositoryAudit'}
$results = New-Object 'System.Collections.Generic.List[object]'
$page = 1
do {
    $uri = "https://api.github.com/users/$($Username)/repos?type=owner&per_page=100&page=$page&sort=updated"
    $response = Invoke-WebRequest -UseBasicParsing -Uri $uri -Headers $headers -TimeoutSec 30
    $parsed = ConvertFrom-Json -InputObject $response.Content
    $items = @()
    if ($null -ne $parsed) { $items = @($parsed | ForEach-Object { $_ }) }
    foreach ($item in $items) {
        if ($null -eq $item -or [string]::IsNullOrWhiteSpace($item.name)) { throw 'Unexpected GitHub API response; count not reliable.' }
        if ($item.private -eq $false) {
            $results.Add(($item | Select-Object name,html_url,description,language,fork,archived,size,default_branch,updated_at))
        }
    }
    $page++
} while ($items.Count -eq 100)
Write-Host "Public repositories: $($results.Count)"
ConvertTo-Json -InputObject @($results.ToArray()) -Depth 5

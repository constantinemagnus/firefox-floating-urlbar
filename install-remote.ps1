# One-command installer for Windows (no Git checkout needed).
# Paste this in PowerShell; it downloads the latest release, checks it against
# SHA256SUMS, runs install.ps1, and cleans up:
#
#   powershell -NoProfile -ExecutionPolicy Bypass -Command "& ([scriptblock]::Create((irm -ErrorAction Stop https://raw.githubusercontent.com/constantinemagnus/firefox-floating-urlbar/main/install-remote.ps1)))"
#
# -Main installs the unreleased main branch instead; other arguments pass through.
# Override the archive with $env:FIREFOX_FLOATING_URLBAR_URL (mostly useful for tests).

# Keep this a simple parameter block: [CmdletBinding()] or [Parameter()] would
# reject the installer's own arguments instead of leaving them in $args.
param([switch]$Main)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$temp = Join-Path ([IO.Path]::GetTempPath()) "floating-urlbar-remote-$([Guid]::NewGuid().ToString('N'))"
[IO.Directory]::CreateDirectory($temp) | Out-Null
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    # Each source is one archive, so every file comes from the same commit.
    $archive = Join-Path $temp 'repo.zip'
    if ($env:FIREFOX_FLOATING_URLBAR_URL) {
        Write-Host 'Downloading installer files...'
        Invoke-WebRequest -UseBasicParsing -TimeoutSec 180 -Uri $env:FIREFOX_FLOATING_URLBAR_URL -OutFile $archive
    } elseif ($Main) {
        Write-Host 'Downloading installer files (main branch)...'
        Invoke-WebRequest -UseBasicParsing -TimeoutSec 180 -Uri 'https://codeload.github.com/constantinemagnus/firefox-floating-urlbar/zip/refs/heads/main' -OutFile $archive
    } else {
        $repository = 'https://github.com/constantinemagnus/firefox-floating-urlbar'
        $asset = 'firefox-floating-urlbar.zip'
        # Follow the website's redirect, which has no GitHub API rate limit. Without
        # any release it leads to /releases, which does not match.
        $response = (Invoke-WebRequest -UseBasicParsing -TimeoutSec 180 -Method Head -Uri "$repository/releases/latest").BaseResponse
        # Windows PowerShell 5.1 has ResponseUri; PowerShell 7 has RequestMessage.
        $latest = if ($response.PSObject.Properties['ResponseUri']) { $response.ResponseUri.AbsoluteUri }
                  else { $response.RequestMessage.RequestUri.AbsoluteUri }
        if ($latest -cnotmatch '^https://github\.com/[^/]+/[^/]+/releases/tag/([A-Za-z0-9._-]+)/?([?#].*)?$') {
            throw 'Could not find the latest release. Try again, or pass -Main to use the main branch.'
        }
        $tag = $Matches[1]
        Write-Host "Downloading installer files ($tag)..."
        Invoke-WebRequest -UseBasicParsing -TimeoutSec 180 -Uri "$repository/releases/download/$tag/$asset" -OutFile $archive

        # Only a missing SHA256SUMS (404) may skip verification; any other failure stops.
        $sums = Join-Path $temp 'SHA256SUMS'
        $verify = $true
        try {
            Invoke-WebRequest -UseBasicParsing -TimeoutSec 180 -Uri "$repository/releases/download/$tag/SHA256SUMS" -OutFile $sums
        } catch {
            # Connection errors carry no response.
            $failed = $_.Exception.PSObject.Properties['Response']
            if (-not $failed -or -not $failed.Value -or [int]$failed.Value.StatusCode -ne 404) { throw }
            Write-Warning "Release $tag has no SHA256SUMS; continuing without checksum verification."
            $verify = $false
        }
        if ($verify) {
            $entries = @(Get-Content -LiteralPath $sums | Where-Object { $_ -match "\s\*?$([regex]::Escape($asset))$" })
            if ($entries.Count -ne 1 -or $entries[0] -notmatch '^([0-9a-f]{64})\s') { throw "SHA256SUMS for $tag has no valid entry for $asset." }
            if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash -ne $Matches[1]) { throw "Checksum mismatch for $asset from $tag." }
        }
    }
    Expand-Archive -LiteralPath $archive -DestinationPath $temp
    $root = Get-ChildItem -LiteralPath $temp -Directory |
        Where-Object { $_.Name -like 'firefox-floating-urlbar*' -and (Test-Path -LiteralPath (Join-Path $_.FullName 'install.ps1') -PathType Leaf) } |
        Select-Object -First 1
    if (-not $root) { throw 'Unexpected repository archive layout.' }
    $directory = $root.FullName
    $global:LASTEXITCODE = 0
    & (Join-Path $directory 'install.ps1') @args
    exit $global:LASTEXITCODE
} finally { Remove-Item -LiteralPath $temp -Recurse -Force }

# Build Flutter web and copy static legal/deep-link assets into build/web.
$ErrorActionPreference = "Stop"
Set-Location (Split-Path $PSScriptRoot -Parent)

Write-Host "Building Flutter web (release)..."
flutter build web --release --no-wasm-dry-run
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$dest = Join-Path (Get-Location) "build\web"
$public = Join-Path (Get-Location) "public"

Copy-Item -Force (Join-Path $public "privacy.html") (Join-Path $dest "privacy.html")
Copy-Item -Force (Join-Path $public "terms.html") (Join-Path $dest "terms.html")

$wellKnown = Join-Path $dest ".well-known"
New-Item -ItemType Directory -Force -Path $wellKnown | Out-Null
Copy-Item -Force (Join-Path $public ".well-known\assetlinks.json") (Join-Path $wellKnown "assetlinks.json")

Write-Host "Staged build/web with privacy, terms, and assetlinks."
Write-Host "Deploy: firebase deploy --only hosting"

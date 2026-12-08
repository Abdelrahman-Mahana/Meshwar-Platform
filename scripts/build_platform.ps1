param(
  [string]$AppEnv = "production",
  [string]$GoogleMapsApiKey = "",
  [switch]$SkipAnalyze,
  [switch]$SkipTests
)

$ErrorActionPreference = "Stop"

Write-Host "=== MASHWAR Platform DevOps Build (APP_ENV=$AppEnv, USE_FIREBASE=true) ===" -ForegroundColor Cyan

if (-not $SkipAnalyze) {
  Write-Host "[1/4] Running flutter analyze..." -ForegroundColor Yellow
  flutter analyze
  if ($LASTEXITCODE -ne 0) { throw "flutter analyze failed with exit code $LASTEXITCODE" }
}

if (-not $SkipTests) {
  Write-Host "[2/4] Running flutter test..." -ForegroundColor Yellow
  flutter test
  if ($LASTEXITCODE -ne 0) { throw "flutter test failed with exit code $LASTEXITCODE" }
}

$dartDefines = @(
  "--dart-define=APP_ENV=$AppEnv",
  "--dart-define=USE_FIREBASE=true"
)
if (-not [string]::IsNullOrWhiteSpace($GoogleMapsApiKey)) {
  $dartDefines += "--dart-define=GOOGLE_MAPS_API_KEY=$GoogleMapsApiKey"
  Write-Host "Google Maps API key provided via -GoogleMapsApiKey." -ForegroundColor DarkGray
}

Write-Host "[3/4] Building Consumer Web App -> build/web ..." -ForegroundColor Yellow
$consumerArgs = @("build", "web", "--release", "--base-href", "/") + $dartDefines
& flutter @consumerArgs
if ($LASTEXITCODE -ne 0) { throw "Consumer web build failed with exit code $LASTEXITCODE" }

Write-Host "[4/4] Building Enterprise Admin & DevOps Portal -> build/web/admin ..." -ForegroundColor Yellow
$adminArgs = @("build", "web", "--release", "-t", "lib/admin_main.dart", "--base-href", "/admin/", "-o", "build/web/admin") + $dartDefines
& flutter @adminArgs
if ($LASTEXITCODE -ne 0) { throw "Admin web build failed with exit code $LASTEXITCODE" }

Write-Host "[5/5] Copying Unified Landing Page -> build/web/landing ..." -ForegroundColor Yellow
if (Test-Path "build/web/landing") { Remove-Item -Path "build/web/landing" -Recurse -Force }
Copy-Item -Path "landing_page" -Destination "build/web/landing" -Recurse -Force

$landingIndexPath = Join-Path (Resolve-Path "build/web/landing").Path "index.html"
$landingHtml = [System.IO.File]::ReadAllText($landingIndexPath, [System.Text.Encoding]::UTF8)
if ($landingHtml -notmatch '<base\s+href=') {
  if ($landingHtml -notmatch '<head>') {
    throw "Could not find <head> in $landingIndexPath for <base href=`"/landing/`"> injection."
  }
  $landingHtml = $landingHtml -replace '<head>', "<head>`r`n  <base href=`"/landing/`" />"
  [System.IO.File]::WriteAllText($landingIndexPath, $landingHtml, (New-Object System.Text.UTF8Encoding $false))
  Write-Host "Injected <base href=`"/landing/`" /> into build/web/landing/index.html" -ForegroundColor DarkGray
}

Copy-Item -Path "web/health.json" -Destination "build/web/health.json" -Force

# Stage sanitized vercel.json for direct `npx vercel build/web --prod` deploys
# (strip root-only buildCommand/outputDirectory/installCommand so prebuilt uploads work seamlessly)
$rootVercelJson = Get-Content -Path "vercel.json" -Raw -Encoding UTF8 | ConvertFrom-Json
$rootVercelJson.PSObject.Properties.Remove("buildCommand") | Out-Null
$rootVercelJson.PSObject.Properties.Remove("outputDirectory") | Out-Null
$rootVercelJson.PSObject.Properties.Remove("installCommand") | Out-Null
$prebuiltVercelPath = Join-Path (Resolve-Path "build/web").Path "vercel.json"
$prebuiltVercelJson = ($rootVercelJson | ConvertTo-Json -Depth 10) + "`n"
[System.IO.File]::WriteAllText($prebuiltVercelPath, $prebuiltVercelJson, (New-Object System.Text.UTF8Encoding $false))
Write-Host "Staged prebuilt vercel.json -> build/web/vercel.json (stripped buildCommand/outputDirectory/installCommand)" -ForegroundColor DarkGray

if (-not (Test-Path "web/track/index.html")) {
  throw "Missing source guest tracking page: web/track/index.html"
}
if (-not (Test-Path "build/web/track")) {
  New-Item -ItemType Directory -Path "build/web/track" -Force | Out-Null
}
Copy-Item -Path "web/track/index.html" -Destination "build/web/track/index.html" -Force
if (-not (Test-Path "build/web/track/index.html")) {
  throw "Failed to stage guest tracking page at build/web/track/index.html"
}

Write-Host "Stripping *.symbols debug files from build/web..." -ForegroundColor DarkGray
$symbolFiles = Get-ChildItem -Path "build/web" -Filter "*.symbols" -Recurse -File -ErrorAction SilentlyContinue
if ($symbolFiles) {
  $symbolFiles | Remove-Item -Force
  Write-Host "Removed $($symbolFiles.Count) *.symbols file(s) from build/web." -ForegroundColor DarkGray
}

Write-Host "=== Build Complete: Consumer (/) + Admin (/admin/) + Landing (/landing/) + Track (/track/) + Health (/health.json) ===" -ForegroundColor Green

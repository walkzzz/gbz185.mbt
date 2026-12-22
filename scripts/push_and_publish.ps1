# gbz185.mbt 0.15.1: pull -> gates -> push main/tag -> clean working tree -> moon publish
# Usage (PowerShell, run in repo root):
#   .\scripts\push_and_publish.ps1
#   .\scripts\push_and_publish.ps1 -Repo D:\forMoonbit\gbz185.mbt
# Optional environment variables:
#   $env:SKIP_TESTS = "1"    skip check/test
#   $env:RUN_FMT = "1"       run moon fmt before check (off by default on Windows)
#   $env:RUN_MUTATION = "1"  run full mutation matrix (slow)
#   $env:SKIP_PUSH = "1"     do not push, only verify and publish
#   $env:MOVE_TAG = "0"      do not move/force-push tag v0.15.1
param(
  [string]$Repo = ""
)

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($Repo)) {
  $Repo = (Get-Location).Path
}
Set-Location $Repo
if (-not (Test-Path "moon.mod")) {
  throw "moon.mod not found in $Repo; run from the repository root or pass -Repo"
}
Write-Host "==> repo: $(Get-Location)"

$versionLine = Select-String -Path "moon.mod" -Pattern '^version\s*=\s*"([^"]+)"' | Select-Object -First 1
if (-not $versionLine) { throw "version not found in moon.mod" }
$version = $versionLine.Matches[0].Groups[1].Value
$expected = "0.15.1"
if ($version -ne $expected) { throw "moon.mod version=$version, expected $expected" }

$dirty = @(git status --porcelain --untracked-files=no)
if ($dirty.Count -gt 0) {
  $dirty | ForEach-Object { Write-Host $_ }
  throw "working tree has uncommitted changes; commit or stash first"
}

Write-Host "==> sync origin/main"
git fetch --tags origin main
if ($LASTEXITCODE -ne 0) { throw "git fetch failed" }
git checkout main
if ($LASTEXITCODE -ne 0) { throw "git checkout main failed" }
git merge-base --is-ancestor HEAD origin/main
$headIsAncestor = ($LASTEXITCODE -eq 0)
if ($headIsAncestor) {
  git merge --ff-only origin/main
  if ($LASTEXITCODE -ne 0) { throw "fast-forward merge failed" }
} else {
  git merge-base --is-ancestor origin/main HEAD
  if ($LASTEXITCODE -ne 0) { throw "local main and origin/main diverged; rebase/merge manually" }
}
Write-Host ("==> HEAD: " + (git log --oneline -1))

Write-Host "==> docs / pages / licensing gates"
if (Get-Command node -ErrorAction SilentlyContinue) {
  node scripts/check_docs.mjs
  if ($LASTEXITCODE -ne 0) { throw "check_docs failed" }
  node scripts/check_pages.mjs
  if ($LASTEXITCODE -ne 0) { throw "check_pages failed" }
  git checkout -- docs/playground.js
  node scripts/check_licensing.mjs
  if ($LASTEXITCODE -ne 0) { throw "check_licensing failed" }
  node scripts/license_banner.mjs --check docs/playground.js
  if ($LASTEXITCODE -ne 0) { throw "license_banner failed" }
} else {
  Write-Warning "node not found; skipping node gates (CI still checks them)"
}

if ($env:SKIP_TESTS -ne "1") {
  if ($env:RUN_FMT -eq "1") {
    Write-Host "==> moon fmt"
    moon fmt
    if ($LASTEXITCODE -ne 0) { throw "moon fmt failed" }
    $changed = @(git diff --name-only -- "*.mbt")
    if ($changed.Count -gt 0) {
      Write-Warning ("moon fmt changed tracked MoonBit files on this toolchain; restoring committed formatting: " + ($changed -join ", "))
      git checkout -- .
      if ($LASTEXITCODE -ne 0) { throw "git checkout after moon fmt failed" }
    }
  }
  Write-Host "==> moon check"
  moon check --target all --warn-list +73 --deny-warn
  if ($LASTEXITCODE -ne 0) { throw "moon check failed" }
  Write-Host "==> moon test (native / js / wasm / wasm-gc)"
  moon test --target native
  if ($LASTEXITCODE -ne 0) { throw "native tests failed" }
  moon test --target js
  if ($LASTEXITCODE -ne 0) { throw "js tests failed" }
  moon test --target wasm
  if ($LASTEXITCODE -ne 0) { throw "wasm tests failed" }
  moon test --target wasm-gc
  if ($LASTEXITCODE -ne 0) { throw "wasm-gc tests failed" }
}

if ($env:RUN_MUTATION -eq "1") {
  Write-Host "==> mutation matrix"
  moon run scripts/mutation_test.mbtx
  if ($LASTEXITCODE -ne 0) { throw "mutation matrix failed" }
}

if ($env:SKIP_PUSH -ne "1") {
  Write-Host "==> push main"
  git push origin main
  if ($LASTEXITCODE -ne 0) { throw "git push main failed" }
  if ($env:MOVE_TAG -ne "0") {
    $sha = (git rev-parse HEAD).Trim()
    $old = ""
    $tagRef = 'v' + $expected + '^{commit}'
    $oldLines = @(git rev-parse -q --verify $tagRef 2>$null)
    if ($LASTEXITCODE -eq 0 -and $oldLines.Count -gt 0) { $old = $oldLines[0].Trim() }
    if ($old -ne $sha) {
      Write-Host "==> move v$expected : '$old' -> $sha"
      git tag -f ("v" + $expected) $sha
      if ($LASTEXITCODE -ne 0) { throw "git tag failed" }
      git push --force origin ("refs/tags/v" + $expected)
      if ($LASTEXITCODE -ne 0) { throw "git push tag failed" }
    }
  }
}

Write-Host "==> publish hygiene"
if (Test-Path "_coverage") { Remove-Item -Recurse -Force "_coverage" }
foreach ($d in @("standard", ".scratch")) {
  if (Test-Path $d) {
    throw "$d directory exists; moon publish packs the working tree ignoring .gitignore, move it out of the repo first"
  }
}
$left = @(Get-ChildItem -File -Force | Where-Object {
  $_.Name -match '^_.*\.(json|txt|log|cjs|py)$' -or $_.Name -match '^c_.*\.txt$'
})
if ($left.Count -gt 0) {
  $left | ForEach-Object { Write-Host $_.Name }
  throw "temporary files at repo root; remove or move them first"
}

Write-Host "==> moon publish --dry-run"
moon publish --dry-run
if ($LASTEXITCODE -ne 0) { throw "moon publish --dry-run failed" }
Write-Host "==> moon publish $expected"
moon publish
if ($LASTEXITCODE -ne 0) { throw "moon publish failed" }
Write-Host "==> done. Verify: curl.exe -s https://mooncakes.io/api/v0/modules/walkzzz/gbz185.mbt"

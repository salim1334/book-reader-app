param([switch]$BuildAndroid)
$ErrorActionPreference = 'Stop'
Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    & flutter analyze --no-pub --no-fatal-infos
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    & flutter test --no-pub
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    if ($BuildAndroid) {
        & flutter build apk --debug --no-pub
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    }
} finally {
    Pop-Location
}

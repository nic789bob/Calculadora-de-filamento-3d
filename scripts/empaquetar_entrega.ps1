
$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$OutputZip = Join-Path (Split-Path -Parent $ProjectRoot) "Distrito3D_Movil_Entrega.zip"
$StagingDir = Join-Path ([System.IO.Path]::GetTempPath()) ("distrito3d_movil_entrega_" + [Guid]::NewGuid().ToString("N"))

$ExcludedDirs = @(
    "node_modules",
    "build",
    ".dart_tool",
    ".gradle",
    "Pods",
    ".symlinks",
    "ephemeral",
    "data",
    ".git",
    ".idea",
    ".vscode"
)

$ExcludedFiles = @(
    ".env",
    "local.properties",
    ".flutter-plugins",
    ".flutter-plugins-dependencies"
)

Write-Host "Preparando entrega limpia en: $StagingDir" -ForegroundColor Cyan
New-Item -ItemType Directory -Path $StagingDir | Out-Null

try {
    $TargetSub = Join-Path $StagingDir "distrito3d_movil"
    New-Item -ItemType Directory -Path $TargetSub | Out-Null

    $AllItems = Get-ChildItem -Path $ProjectRoot -Recurse -Force
    foreach ($item in $AllItems) {
        $rel = $item.FullName.Substring($ProjectRoot.Length).TrimStart('\', '/')
        $segments = $rel -split '[\\/]'

        $skip = $false
        foreach ($seg in $segments) {
            if ($ExcludedDirs -contains $seg) {
                $skip = $true
                break
            }
        }
        if (-not $skip -and -not $item.PSIsContainer) {
            if ($ExcludedFiles -contains $item.Name -or $item.Extension -in @(".apk", ".aab", ".zip", ".db", ".db-shm", ".db-wal")) {
                $skip = $true
            }
        }
        if ($skip) { continue }

        $dest = Join-Path $TargetSub $rel
        if ($item.PSIsContainer) {
            New-Item -ItemType Directory -Path $dest -Force | Out-Null
        }
        else {
            $parent = Split-Path -Parent $dest
            if (-not (Test-Path $parent)) {
                New-Item -ItemType Directory -Path $parent -Force | Out-Null
            }
            Copy-Item -Path $item.FullName -Destination $dest -Force
        }
    }

    if (Test-Path $OutputZip) {
        Remove-Item -Path $OutputZip -Force
    }
    Compress-Archive -Path $TargetSub -DestinationPath $OutputZip -CompressionLevel Optimal
    $sizeMb = [Math]::Round((Get-Item $OutputZip).Length / 1MB, 2)
    Write-Host "Entrega limpia generada con éxito: $OutputZip ($sizeMb MB)" -ForegroundColor Green
}
finally {
    if (Test-Path $StagingDir) {
        Remove-Item -Path $StagingDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

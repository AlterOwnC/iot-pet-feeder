<#
.SYNOPSIS
    在统一仓库的 rk2206/ 与本地 OpenHarmony SDK (rk2206_sdk/) 之间同步源码与构建覆盖文件。

.DESCRIPTION
    默认方向（推入 SDK 编译）：
      将 rk2206/v1_pet_feeder/（含本地存在的 pet_secrets_local.h）和 rk2206/sdk_overlay/
      同步到 ..\rk2206_sdk 对应目录，便于直接通过 Docker 执行 python build.py。

    反向拉回（-Pull）：
      如果你直接在 rk2206_sdk 内改了代码，可用 -Pull 把源码和两个 overlay 文件拉回 rk2206/ 以便 Git 提交。

.EXAMPLE
    .\sync_to_sdk.ps1
    .\sync_to_sdk.ps1 -Pull
#>
param(
    [switch]$Pull,
    [string]$SdkPath = ""
)

$ErrorActionPreference = "Stop"

$RkDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Split-Path -Parent $RkDir
if ([string]::IsNullOrWhiteSpace($SdkPath)) {
    $SdkPath = Join-Path $RepoRoot "rk2206_sdk"
}

if (-not (Test-Path -LiteralPath $SdkPath)) {
    throw "未找到本地 OpenHarmony SDK 目录：$SdkPath`n请先将 OpenHarmony 3.0 LTS SDK 放置于该路径，或通过 -SdkPath 指定路径。"
}

$RepoAppDir = Join-Path $RkDir "v1_pet_feeder"
$SdkAppDir  = Join-Path $SdkPath "vendor\isoftstone\rk2206\samples\v1_pet_feeder"

$OverlayFiles = @(
    "device\rockchip\rk2206\sdk_liteos\Makefile",
    "vendor\isoftstone\rk2206\samples\BUILD.gn"
)

if (-not $Pull) {
    Write-Host "[sync] rk2206 -> rk2206_sdk ($SdkPath)" -ForegroundColor Cyan

    if (-not (Test-Path -LiteralPath $SdkAppDir)) {
        New-Item -ItemType Directory -Path $SdkAppDir -Force | Out-Null
    }

    # 同步应用源码目录（包含本地 pet_secrets_local.h 以便直接编译烧录）
    robocopy $RepoAppDir $SdkAppDir /MIR /NFL /NDL /NJH /NJS /NC /NS | Out-Null
    if ($LASTEXITCODE -ge 8) {
        throw "robocopy 同步 v1_pet_feeder 失败，退出码：$LASTEXITCODE"
    }

    # 覆盖 SDK 必需的 Makefile 和 samples/BUILD.gn
    foreach ($rel in $OverlayFiles) {
        $src = Join-Path (Join-Path $RkDir "sdk_overlay") $rel
        $dst = Join-Path $SdkPath $rel
        $dstDir = Split-Path -Parent $dst
        if (-not (Test-Path -LiteralPath $dstDir)) {
            New-Item -ItemType Directory -Path $dstDir -Force | Out-Null
        }
        Copy-Item -LiteralPath $src -Destination $dst -Force
        Write-Host "  overlay -> $rel"
    }

    $localSecret = Join-Path $SdkAppDir "include\pet_secrets_local.h"
    if (Test-Path -LiteralPath $localSecret) {
        Write-Host "[sync] 已同步本地凭据 pet_secrets_local.h（已被 .gitignore 忽略，不会进 Git）" -ForegroundColor Green
    } else {
        Write-Host "[sync] 提示：未检测到 pet_secrets_local.h，将使用占位符编译。" -ForegroundColor Yellow
    }
    Write-Host "[sync] 同步完成。" -ForegroundColor Green
} else {
    Write-Host "[sync] rk2206_sdk -> rk2206 (Pull 模式)" -ForegroundColor Cyan

    if (-not (Test-Path -LiteralPath $SdkAppDir)) {
        throw "SDK 内未找到应用目录：$SdkAppDir"
    }

    # 拉回源码但排除本地私密文件，防止误覆盖
    robocopy $SdkAppDir $RepoAppDir /E /XF "pet_secrets_local.h" /NFL /NDL /NJH /NJS /NC /NS | Out-Null
    if ($LASTEXITCODE -ge 8) {
        throw "robocopy 拉回 v1_pet_feeder 失败，退出码：$LASTEXITCODE"
    }

    foreach ($rel in $OverlayFiles) {
        $src = Join-Path $SdkPath $rel
        $dst = Join-Path (Join-Path $RkDir "sdk_overlay") $rel
        if (Test-Path -LiteralPath $src) {
            Copy-Item -LiteralPath $src -Destination $dst -Force
            Write-Host "  pull overlay <- $rel"
        }
    }

    Write-Host "[sync] 拉回完成，请执行 git diff 核对改动并确保 pet_secrets.h 不含真实密钥。" -ForegroundColor Green
}

<#
.SYNOPSIS
    一键同步 rk2206 源码到本机 rk2206_sdk 并通过 Docker 编译 OpenHarmony 固件。

.DESCRIPTION
    默认先调用 sync_to_sdk.ps1，再启动华为云 OpenHarmony Docker 容器执行 python build.py。
    传入 -Shell 时仅启动交互式容器终端，便于手动调试或清理构建缓存。

.EXAMPLE
    .\build_docker.ps1
    .\build_docker.ps1 -Shell
#>
param(
    [switch]$Shell,
    [switch]$Full,
    [string]$SdkPath = "",
    [string]$Image = ""
)

$ErrorActionPreference = "Stop"

$RkDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Split-Path -Parent $RkDir
if ([string]::IsNullOrWhiteSpace($SdkPath)) {
    $SdkPath = Join-Path $RepoRoot "rk2206_sdk"
}

if ([string]::IsNullOrWhiteSpace($Image)) {
    # 优先使用已预装 OpenHarmony 3.0 hb 工具链的本地镜像，否则回退到官方镜像
    $hasLocal = docker image inspect "pet-feeder-rk2206:3.0" 2>$null
    if ($LASTEXITCODE -eq 0) {
        $Image = "pet-feeder-rk2206:3.0"
    } else {
        $Image = "swr.cn-south-1.myhuaweicloud.com/openharmony-docker/docker_oh_mini:3.2"
    }
}

$SyncScript = Join-Path $RkDir "sync_to_sdk.ps1"
& $SyncScript -SdkPath $SdkPath

$mountSpec = "${SdkPath}:/home/openharmony"
Write-Host "[build] Docker 镜像：$Image" -ForegroundColor Cyan
Write-Host "[build] Docker 挂载：$mountSpec" -ForegroundColor Cyan

if ($Shell) {
    docker run --rm -it -v $mountSpec $Image
} else {
    # 删除旧链接产物，避免 sdk_liteos Makefile 跳过重链导致 Firmware.img 仍是旧固件
    $outDir = Join-Path $SdkPath "out\rk2206\isoftstone-rk2206"
    $staleFiles = @(
        (Join-Path $outDir "liteos.elf"),
        (Join-Path $outDir "liteos.hex"),
        (Join-Path $outDir "liteos.bin"),
        (Join-Path $outDir "images\Firmware.img")
    )
    foreach ($sf in $staleFiles) {
        if (Test-Path -LiteralPath $sf) {
            Remove-Item -LiteralPath $sf -Force
        }
    }

    $hbArgs = if ($Full) { "build -f" } else { "build" }
    $cmd = "cd /home/openharmony && if command -v hb >/dev/null 2>&1; then hb $hbArgs; else echo '[error] 容器内未安装 OpenHarmony 3.0 hb，请先执行 pip3 install build/lite 或使用 pet-feeder-rk2206:3.0 镜像'; exit 1; fi"
    docker run --rm -v $mountSpec $Image bash -lc $cmd
    if ($LASTEXITCODE -eq 0) {
        $imgPath = Join-Path $SdkPath "out\rk2206\isoftstone-rk2206\images\Firmware.img"
        if (-not (Test-Path -LiteralPath $imgPath)) {
            throw "编译返回 0 但未生成固件：$imgPath"
        }
        $imgInfo = Get-Item -LiteralPath $imgPath
        Write-Host "[build] 编译完成，固件位于：$imgPath（$($imgInfo.Length) 字节，$($imgInfo.LastWriteTime)）" -ForegroundColor Green
    } else {
        exit $LASTEXITCODE
    }
}

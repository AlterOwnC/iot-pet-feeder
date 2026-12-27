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
    [string]$SdkPath = "",
    [string]$Image = "swr.cn-south-1.myhuaweicloud.com/openharmony-docker/docker_oh_mini:3.2"
)

$ErrorActionPreference = "Stop"

$RkDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Split-Path -Parent $RkDir
if ([string]::IsNullOrWhiteSpace($SdkPath)) {
    $SdkPath = Join-Path $RepoRoot "rk2206_sdk"
}

$SyncScript = Join-Path $RkDir "sync_to_sdk.ps1"
& $SyncScript -SdkPath $SdkPath

$mountSpec = "${SdkPath}:/home/openharmony"
Write-Host "[build] Docker 挂载：$mountSpec" -ForegroundColor Cyan

if ($Shell) {
    docker run --rm -it -v $mountSpec $Image
} else {
    docker run --rm -it -v $mountSpec $Image bash -c "cd /home/openharmony && python build.py"
    if ($LASTEXITCODE -eq 0) {
        $imgPath = Join-Path $SdkPath "out\rk2206\isoftstone-rk2206\images\Firmware.img"
        Write-Host "[build] 编译完成，固件位于：$imgPath" -ForegroundColor Green
    } else {
        exit $LASTEXITCODE
    }
}

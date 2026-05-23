<#
.SYNOPSIS
    Starts the native Llama.cpp inference server using the Vulkan backend.
.DESCRIPTION
    This script launches the llama-server.exe natively on Windows.
    It bypasses WSL2 virtualization overhead and binds directly to your AMD GPU.
    It exposes the OpenAI-compatible API on port 10813, which the Dockerized ML Router
    will access via host.containers.internal:10813.
#>

$ErrorActionPreference = "Stop"

$LlamaDir = "C:\Users\Omar Aly\Downloads\DPro\llama-b8108-bin-win-vulkan-x64"
$ModelName = "qwen2.5-coder-3b-instruct-q4_k_m.gguf"
$Executable = "llama-server.exe"

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "🚀 STARTING NATIVE LLAMA.CPP SERVER (VULKAN BACKEND)" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

if (-not (Test-Path -Path $LlamaDir)) {
    Write-Host "[ERROR] Llama directory not found: $LlamaDir" -ForegroundColor Red
    exit 1
}

Set-Location -Path $LlamaDir

if (-not (Test-Path -Path ".\$Executable")) {
    Write-Host "[ERROR] Executable not found: $Executable" -ForegroundColor Red
    exit 1
}

if (-not (Test-Path -Path ".\$ModelName")) {
    Write-Host "[ERROR] Model not found: $ModelName" -ForegroundColor Red
    exit 1
}

Write-Host "[INFO] Directory verified: $LlamaDir" -ForegroundColor Green
Write-Host "[INFO] Executable verified: $Executable" -ForegroundColor Green
Write-Host "[INFO] Model verified: $ModelName" -ForegroundColor Green
Write-Host ""
Write-Host "[INFO] Launching server on http://0.0.0.0:10813..." -ForegroundColor Yellow
Write-Host "[INFO] Offloading 99 layers to AMD Radeon GPU (-ngl 99)..." -ForegroundColor Yellow
Write-Host "[INFO] Wait for 'HTTP server listening' message before sending requests." -ForegroundColor Magenta
Write-Host "==========================================================" -ForegroundColor Cyan

# Launch the server natively
# -m: Model path
# --port: API port
# --host: Bind to all interfaces so Docker containers can reach it via host.containers.internal
# -c: Context size (e.g. 4096)
# -ngl: Number of GPU layers to offload
& .\$Executable -m .\$ModelName --port 10813 --host 0.0.0.0 -c 4096 -ngl 99

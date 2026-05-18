# backup_active_log.ps1
# Copies the active conversation log to the memory bank.
#
# Rule Compliance:
# - ASCII-Only: NO emojis, NO Unicode checkmarks/arrows.
# - String Interpolation: Uses subexpression syntax ($(...) ) for all double-quoted strings.

$SourcePath = "C:\Users\Omar Aly\.gemini\antigravity\brain\b54445dd-7a65-4875-aa29-624698f77857\.system_generated\logs\overview.txt"
$DestDir = "c:\Users\Omar Aly\Downloads\DPro\memory_bank\full_conversation_logs"
$DestPath = "$($DestDir)\b54445dd-7a65-4875-aa29-624698f77857_full_log.txt"

Write-Host "Checking target folder: $($DestDir)"
if (-not (Test-Path $DestDir)) {
    New-Item -ItemType Directory -Force -Path $DestDir | Out-Null
}

if (Test-Path $SourcePath) {
    Write-Host "Backing up raw conversation log..."
    Copy-Item -Path $SourcePath -Destination $DestPath -Force
    Write-Host "Backup completed successfully!"
    Write-Host "Saved to: $($DestPath)"
} else {
    Write-Warning "Active conversation log not found at: $($SourcePath)"
}

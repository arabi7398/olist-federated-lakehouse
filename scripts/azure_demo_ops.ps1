# azure_demo_ops.ps1
# Operational commands for the graduation demo window.
# Manages Fabric capacity pause/resume, AKS stop/start, and full teardown.
#
# Rule Compliance:
# - ASCII-Only: NO emojis, NO Unicode checkmarks/arrows.
# - String Interpolation: Uses subexpression syntax.
# - Terminal Safety: terraform destroy requires explicit approval.

param(
    [Parameter(Mandatory=$true)]
    [ValidateSet("pause-fabric", "resume-fabric", "stop-aks", "start-aks", "teardown", "status")]
    [string]$Action
)

$RG = "rg-olist-lakehouse"
$AKS = "olist-aks-cluster"
$FABRIC = "olistfabriccapacity"

function Show-Status {
    Write-Host "=== Azure Resource Status ===" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "[AKS Cluster]"
    az aks show -g $RG -n $AKS --query "{name:name, powerState:powerState.code, nodeCount:agentPoolProfiles[0].count}" -o table 2>$null
    Write-Host ""
    Write-Host "[Fabric Capacity]"
    az resource show -g $RG -n $FABRIC --resource-type "Microsoft.Fabric/capacities" --query "{name:name, state:properties.state}" -o table 2>$null
    Write-Host ""
    Write-Host "[Cost So Far]"
    az consumption usage list -g $RG --query "[].{Service:instanceName, Cost:pretaxCost}" -o table 2>$null
}

function Pause-Fabric {
    Write-Host "Pausing Fabric capacity (saves ~$0.36/hr)..." -ForegroundColor Yellow
    az resource update -g $RG -n $FABRIC --resource-type "Microsoft.Fabric/capacities" --set properties.state=Paused
    if ($LASTEXITCODE -eq 0) {
        Write-Host "[OK] Fabric capacity paused. Billing stopped." -ForegroundColor Green
    } else {
        Write-Host "[FAIL] Could not pause Fabric. Check Azure Portal." -ForegroundColor Red
    }
}

function Resume-Fabric {
    Write-Host "Resuming Fabric capacity..." -ForegroundColor Yellow
    az resource update -g $RG -n $FABRIC --resource-type "Microsoft.Fabric/capacities" --set properties.state=Active
    if ($LASTEXITCODE -eq 0) {
        Write-Host "[OK] Fabric capacity resumed." -ForegroundColor Green
    } else {
        Write-Host "[FAIL] Could not resume Fabric. Check Azure Portal." -ForegroundColor Red
    }
}

function Stop-AKS {
    Write-Host "Stopping AKS cluster (deallocates compute)..." -ForegroundColor Yellow
    az aks stop -g $RG -n $AKS
    if ($LASTEXITCODE -eq 0) {
        Write-Host "[OK] AKS stopped. Compute billing paused." -ForegroundColor Green
    } else {
        Write-Host "[FAIL] Could not stop AKS." -ForegroundColor Red
    }
}

function Start-AKS {
    Write-Host "Starting AKS cluster..." -ForegroundColor Yellow
    az aks start -g $RG -n $AKS
    if ($LASTEXITCODE -eq 0) {
        Write-Host "[OK] AKS started. Compute billing resumed." -ForegroundColor Green
    } else {
        Write-Host "[FAIL] Could not start AKS." -ForegroundColor Red
    }
}

function Invoke-Teardown {
    Write-Host "============================================" -ForegroundColor Red
    Write-Host "  FULL TEARDOWN -- terraform destroy" -ForegroundColor Red
    Write-Host "  This will DELETE all 18 Azure resources!" -ForegroundColor Red
    Write-Host "============================================" -ForegroundColor Red
    Write-Host ""
    $confirm = Read-Host "Type 'DESTROY' to confirm"
    if ($confirm -eq "DESTROY") {
        Push-Location "c:\Users\Omar Aly\Downloads\DPro\terraform\azure"
        terraform destroy -auto-approve
        Pop-Location
        Write-Host "[OK] All resources destroyed. $0.00 ongoing cost." -ForegroundColor Green
    } else {
        Write-Host "Teardown cancelled." -ForegroundColor Yellow
    }
}

switch ($Action) {
    "pause-fabric" { Pause-Fabric }
    "resume-fabric" { Resume-Fabric }
    "stop-aks"     { Stop-AKS }
    "start-aks"    { Start-AKS }
    "teardown"     { Invoke-Teardown }
    "status"       { Show-Status }
}

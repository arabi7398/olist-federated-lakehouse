# find_available_region.ps1
# Attempts to find an allowed Azure region for a storage account under Student Policy limits.

$CandidateRegions = @("centralus", "westus2", "southcentralus", "northeurope", "uksouth", "westus3", "canadacentral")
$StorageName = "olisttfstate2026"

Write-Host "Starting region sweep to find an allowed location for the remote state backend..." -ForegroundColor Cyan

foreach ($region in $CandidateRegions) {
    $rgName = "rg-olist-tfstate-$($region)"
    Write-Host "`nTesting Region: $($region)" -ForegroundColor Yellow
    
    # 1. Create Resource Group
    Write-Host "  -> Creating Resource Group: $($rgName)"
    az group create -n $rgName -l $region --output none
    
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "  -> Failed to create Resource Group in $($region). Skipping."
        continue
    }

    # 2. Try to create Storage Account
    Write-Host "  -> Attempting to create Storage Account..."
    $createOutput = az storage account create -n $StorageName -g $rgName -l $region --sku Standard_LRS 2>&1

    if ($LASTEXITCODE -eq 0) {
        Write-Host "  -> [SUCCESS] Azure Policy allowed deployment in: $($region)!" -ForegroundColor Green
        
        # 3. Create Container
        Write-Host "  -> Creating 'tfstate' container..."
        az storage container create -n tfstate --account-name $StorageName --output none
        
        Write-Host "`n=========================================================" -ForegroundColor Green
        Write-Host "WINNING REGION FOUND: $($region)" -ForegroundColor Green
        Write-Host "Resource Group: $($rgName)" -ForegroundColor Green
        Write-Host "=========================================================" -ForegroundColor Green
        break
    } else {
        Write-Host "  -> [BLOCKED] Policy blocked $($region). Cleaning up Resource Group..." -ForegroundColor DarkGray
        az group delete -n $rgName --yes --no-wait
    }
}

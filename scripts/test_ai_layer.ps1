Write-Host "🚀 Starting Automated AI Layer Verification..." -ForegroundColor Cyan

# 1. Check Container Status
$Containers = "olist-mlflow", "olist-jupyter", "olist-prediction-api"
foreach ($c in $Containers) {
    $State = docker inspect --format='{{.State.Status}}' $c 2>$null
    if ($State -eq "running") {
        Write-Host "✅ $c is RUNNING" -ForegroundColor Green
    } else {
        Write-Host "❌ $c is $State" -ForegroundColor Red
    }
}

# 2. Test Prediction API
Write-Host "`n📡 Testing Prediction API (FastAPI)..." -ForegroundColor Gray
try {
    $Demand = Invoke-RestMethod -Uri "http://localhost:8000/predict/demand?category_id=telephony" -TimeoutSec 10
    Write-Host "✅ Demand API: Predicted $($Demand.predicted_order_volume) for $($Demand.category_id)" -ForegroundColor Green
    
    $Sentiment = Invoke-RestMethod -Uri "http://localhost:8000/predict/sentiment?review_text=Great project!" -TimeoutSec 10
    Write-Host "✅ Sentiment API: Result is $($Sentiment.sentiment)" -ForegroundColor Green
} catch {
    Write-Host "❌ Prediction API unreachable or timed out." -ForegroundColor Red
}

# 3. Test MLflow Connectivity
Write-Host "`n📉 Testing MLflow Connectivity..." -ForegroundColor Gray
try {
    $Response = Invoke-WebRequest -Uri "http://localhost:5000" -Method Head -TimeoutSec 10
    Write-Host "✅ MLflow UI is ONLINE (Status: $($Response.StatusCode))" -ForegroundColor Green
} catch {
    Write-Host "❌ MLflow unreachable" -ForegroundColor Red
}

# 4. Test JupyterLab Connectivity
Write-Host "`n📓 Testing JupyterLab Connectivity..." -ForegroundColor Gray
try {
    $Response = Invoke-WebRequest -Uri "http://localhost:8888" -Method Head -TimeoutSec 10
    Write-Host "✅ JupyterLab is ONLINE (Status: $($Response.StatusCode))" -ForegroundColor Green
} catch {
    Write-Host "❌ JupyterLab unreachable" -ForegroundColor Red
}

Write-Host "`n====================================================" -ForegroundColor Cyan
Write-Host "🏁 AI Verification Complete" -ForegroundColor Cyan

# =============================================================================
# verify_phase2_phase3.ps1 -- Automated verification for Phase 2 & Phase 3
# Checks: fact_orders, MinIO Parquet, dim tables, dbt models, Kafka topics
# =============================================================================

Write-Host ""
Write-Host "=" * 70
Write-Host "  OLIST PIPELINE -- Phase 2 & Phase 3 Verification"
Write-Host "  $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
Write-Host "=" * 70
Write-Host ""

$pass = 0
$fail = 0
$warn = 0

function Check-Pass($msg) {
    $script:pass++
    Write-Host "  [PASS] $msg" -ForegroundColor Green
}
function Check-Fail($msg) {
    $script:fail++
    Write-Host "  [FAIL] $msg" -ForegroundColor Red
}
function Check-Warn($msg) {
    $script:warn++
    Write-Host "  [WARN] $msg" -ForegroundColor Yellow
}

# -- 1. Container Health -------------------------------------------------------
Write-Host "--- 1. Container Health ---"
$containers = @("olist-kafka", "olist-postgres", "olist-spark", "olist-minio", "olist-sqlserver", "olist-mongodb", "olist-schema-registry")
foreach ($c in $containers) {
    $status = podman inspect --format "{{.State.Status}}" $c 2>$null
    if ($status -eq "running") { Check-Pass "$c is running" }
    else { Check-Fail "$c is NOT running (status: $($status))" }
}
Write-Host ""

# -- 2. Kafka Topics ----------------------------------------------------------
Write-Host "--- 2. Kafka Topics ---"
$topics = podman exec olist-kafka kafka-topics --bootstrap-server localhost:9092 --list 2>$null
if ($topics -match "olist.orders") { Check-Pass "Topic olist.orders exists" }
else { Check-Fail "Topic olist.orders missing" }
if ($topics -match "olist.orders.dlq") { Check-Pass "Topic olist.orders.dlq exists" }
else { Check-Fail "Topic olist.orders.dlq missing" }
Write-Host ""

# -- 3. Source Data (SQL Server + MongoDB) -------------------------------------
Write-Host "--- 3. Source Data ---"
$sqlResult = podman exec olist-sqlserver /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P "YourStrong!Passw0rd" -C -Q "SET NOCOUNT ON; USE olist; SELECT COUNT(*) FROM customers;" -h -1 2>$null
$custCount = ($sqlResult | Where-Object { $_ -match '^\s*\d+\s*$' } | Select-Object -First 1).Trim()
if ([int]$custCount -gt 0) { Check-Pass "SQL Server customers: $custCount rows" }
else { Check-Fail "SQL Server customers: 0 rows" }

$mongoResult = podman exec olist-mongodb mongosh --quiet -u root -p mongopw --eval "db = db.getSiblingDB('olist'); print(db.products.countDocuments())" 2>$null
$prodCount = ($mongoResult | Select-Object -Last 1).Trim()
if ([int]$prodCount -gt 0) { Check-Pass "MongoDB products: $prodCount docs" }
else { Check-Fail "MongoDB products: 0 docs" }
Write-Host ""

# -- 4. PostgreSQL Star Schema -------------------------------------------------
Write-Host "--- 4. PostgreSQL Star Schema ---"
$tables = @(
    @{name="dim_date"; min=5000},
    @{name="dim_customers"; min=0},
    @{name="dim_products"; min=0},
    @{name="dim_sellers"; min=0},
    @{name="fact_orders"; min=1}
)
foreach ($t in $tables) {
    $result = podman exec olist-postgres psql -U olist_user -d olist -t -c "SELECT COUNT(*) FROM $($t.name);" 2>$null
    $count = ($result).Trim()
    if ([int]$count -ge $t.min) {
        if ([int]$count -eq 0) { Check-Warn "$($t.name): $count rows (empty but table exists)" }
        else { Check-Pass "$($t.name): $count rows" }
    } else { Check-Fail "$($t.name): $count rows (expected >= $($t.min))" }
}

# Check FK constraints are gone
$fkCount = podman exec olist-postgres psql -U olist_user -d olist -t -c "SELECT COUNT(*) FROM information_schema.table_constraints WHERE table_name = 'fact_orders' AND constraint_type = 'FOREIGN KEY';" 2>$null
$fkCount = ($fkCount).Trim()
if ([int]$fkCount -eq 0) { Check-Pass "fact_orders FK constraints: removed (Redshift-style)" }
else { Check-Warn "fact_orders still has $fkCount FK constraints" }

# Check staging tables cleaned up
$stagingCount = podman exec olist-postgres psql -U olist_user -d olist -t -c "SELECT COUNT(*) FROM pg_tables WHERE schemaname = 'staging';" 2>$null
$stagingCount = ($stagingCount).Trim()
if ([int]$stagingCount -le 5) { Check-Pass "Staging tables: $stagingCount (clean)" }
else { Check-Warn "Staging tables: $stagingCount (consider cleanup)" }
Write-Host ""

# -- 5. MinIO Parquet Files ----------------------------------------------------
Write-Host "--- 5. MinIO Raw Storage ---"
$minioResult = podman exec olist-minio mc ls local/olist-raw/ --recursive --summarize 2>$null
$objectLine = $minioResult | Where-Object { $_ -match "Total Objects:" }
if ($objectLine -match "Total Objects:\s*(\d+)") {
    $objCount = [int]$Matches[1]
    if ($objCount -gt 0) { Check-Pass "MinIO olist-raw: $objCount objects" }
    else { Check-Fail "MinIO olist-raw: 0 objects (Parquet write failing)" }
} else { Check-Fail "Could not query MinIO" }
Write-Host ""

# -- 6. dbt Models -------------------------------------------------------------
Write-Host "--- 6. dbt Models ---"
$views = podman exec olist-postgres psql -U olist_user -d olist -t -c "SELECT COUNT(*) FROM pg_views WHERE schemaname = 'public';" 2>$null
$viewCount = ($views).Trim()
$dbtTables = podman exec olist-postgres psql -U olist_user -d olist -t -c "SELECT COUNT(*) FROM pg_tables WHERE schemaname = 'public' AND tablename = 'fct_daily_sales';" 2>$null
$dbtTableCount = ($dbtTables).Trim()

$dbtModels = @("stg_customers", "stg_orders")
foreach ($m in $dbtModels) {
    $exists = podman exec olist-postgres psql -U olist_user -d olist -t -c "SELECT COUNT(*) FROM pg_views WHERE viewname = '$m';" 2>$null
    $exists = ($exists).Trim()
    if ([int]$exists -gt 0) { Check-Pass "dbt view $m exists" }
    else { Check-Fail "dbt view $m missing (run dbt run)" }
}
$fdsExists = podman exec olist-postgres psql -U olist_user -d olist -t -c "SELECT CASE WHEN EXISTS (SELECT 1 FROM pg_class WHERE relname='fct_daily_sales') THEN 1 ELSE 0 END;" 2>$null
$fdsExists = ($fdsExists).Trim()
if ([int]$fdsExists -gt 0) { Check-Pass "dbt table fct_daily_sales exists" }
else { Check-Fail "dbt table fct_daily_sales missing (run dbt run)" }
Write-Host ""

# -- 7. Spark Processing Status ------------------------------------------------
Write-Host "--- 7. Spark Streaming ---"
$sparkStatus = podman inspect --format "{{.State.Status}}" olist-spark 2>$null
if ($sparkStatus -eq "running") { Check-Pass "Spark container running" }
else { Check-Fail "Spark container not running (status: $sparkStatus)" }
Write-Host ""

# -- Summary -------------------------------------------------------------------
Write-Host ""
Write-Host "=" * 70
$total = $pass + $fail + $warn
Write-Host "  RESULTS: $pass passed, $fail failed, $warn warnings (out of $total checks)"
if ($fail -eq 0) {
    Write-Host "  STATUS: ALL CHECKS PASSED" -ForegroundColor Green
} else {
    Write-Host "  STATUS: $fail CHECKS FAILED -- see above" -ForegroundColor Red
}
Write-Host "=" * 70
Write-Host ""

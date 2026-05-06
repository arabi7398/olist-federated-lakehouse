$jars = @(
    "https://repo1.maven.org/maven2/org/apache/spark/spark-sql-kafka-0-10_2.12/3.4.1/spark-sql-kafka-0-10_2.12-3.4.1.jar",
    "https://repo1.maven.org/maven2/org/apache/kafka/kafka-clients/3.4.1/kafka-clients-3.4.1.jar",
    "https://repo1.maven.org/maven2/org/apache/spark/spark-token-provider-kafka-0-10_2.12/3.4.1/spark-token-provider-kafka-0-10_2.12-3.4.1.jar",
    "https://repo1.maven.org/maven2/org/apache/commons/commons-pool2/2.11.1/commons-pool2-2.11.1.jar",
    "https://jdbc.postgresql.org/download/postgresql-42.7.1.jar",
    "https://repo1.maven.org/maven2/com/microsoft/sqlserver/mssql-jdbc/12.4.2.jre11/mssql-jdbc-12.4.2.jre11.jar",
    "https://repo1.maven.org/maven2/org/apache/hadoop/hadoop-aws/3.3.4/hadoop-aws-3.3.4.jar",
    "https://repo1.maven.org/maven2/com/amazonaws/aws-java-sdk-bundle/1.12.262/aws-java-sdk-bundle-1.12.262.jar",
    "https://repo1.maven.org/maven2/io/github/spark-redshift-community/spark-redshift_2.12/6.2.0-spark_3.4/spark-redshift_2.12-6.2.0-spark_3.4.jar",
    "https://s3.amazonaws.com/redshift-downloads/drivers/jdbc/2.1.0.9/redshift-jdbc42-2.1.0.9.jar"
)

$outDir = "docker\spark\jars"
if (!(Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir }

foreach ($url in $jars) {
    $filename = Split-Path $url -Leaf
    $outFile = Join-Path $outDir $filename
    if (!(Test-Path $outFile)) {
        Write-Host "Downloading $filename..."
        Invoke-WebRequest -Uri $url -OutFile $outFile
    } else {
        Write-Host "Already exists: $filename"
    }
}
Write-Host "All JARs downloaded."
